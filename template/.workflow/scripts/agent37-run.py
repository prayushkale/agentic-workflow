#!/usr/bin/env python3
"""Zero-dependency Agent 37 compute offload runner (Python stdlib only).

Creates an Agent 37 sandbox or full Linux VM, optionally uploads files,
runs a shell command via sandbox.agent37.app/v1/instances/{id}/exec,
optionally downloads output files, and guarantees cleanup via try/finally.

Auth:
  export AGENT37_API_KEY="sk_live_..."
  (or pass --env-file ~/.env.vm)

Examples:
  # Check credentials & list existing instances (no compute billed)
  ./agent37-run.py --check

  # Run end-to-end smoke test (create -> upload -> exec -> download -> delete)
  ./agent37-run.py --smoke-test

  # Run a heavy Docker build on a full Linux VM (auto-deleted after completion)
  ./agent37-run.py --type vm --template agent37-ubuntu --cpu 4 --memory 8 \\
    --cmd "docker --version && nproc && free -h"

  # Run a persistent auto-sleeping VM for iterative work
  ./agent37-run.py --type vm --template agent37-ubuntu --keep --auto-sleep 900 \\
    --cmd "uname -a"
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import shlex
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

API_BASE = "https://api.agent37.com/v1"
SANDBOX_BASE = "https://sandbox.agent37.app/v1"
UPLOAD_CHUNK_BYTES = 180_000  # ~240 KB base64, safely under 1 MB exec body cap
DOWNLOAD_CHUNK_BYTES = 240_000  # ~320 KB base64, safely under 512 KB stdout cap


def load_env_file(path: str | None) -> None:
    candidates = [path] if path else [".env.vm", ".env", "~/.env.vm"]
    for cand in candidates:
        if not cand:
            continue
        p = Path(cand).expanduser()
        if not p.is_file():
            continue
        for raw_line in p.read_text(encoding="utf-8").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            if line.startswith("export "):
                line = line[len("export "):].strip()
            key, val = line.split("=", 1)
            key = key.strip()
            val = val.strip().strip('"').strip("'")
            if key and key not in os.environ and val:
                os.environ[key] = val


def get_api_key() -> str:
    key = os.environ.get("AGENT37_API_KEY", "").strip()
    if not key:
        raise SystemExit(
            "ERROR: AGENT37_API_KEY is not set.\n"
            "Get a key at https://www.agent37.com/dashboard/cloud/api-keys and run:\n"
            '  export AGENT37_API_KEY="sk_live_..."\n'
            "(or put it in ~/.env.vm and pass --env-file ~/.env.vm)"
        )
    return key


def api_request(
    method: str,
    url: str,
    headers: dict[str, str],
    body: dict[str, Any] | None = None,
    timeout: int = 120,
    retries: int = 4,
) -> dict[str, Any]:
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req_headers = dict(headers)
    if data is not None:
        req_headers.setdefault("Content-Type", "application/json")

    last_err: Exception | None = None
    for attempt in range(retries):
        req = urllib.request.Request(url, data=data, headers=req_headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                raw = resp.read().decode("utf-8", errors="replace").strip()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            err_body = e.read().decode("utf-8", errors="replace")
            if e.code in (409, 502, 503, 504) and attempt < retries - 1:
                time.sleep(2.0 * (attempt + 1))
                last_err = RuntimeError(f"HTTP {e.code} {url}: {err_body}")
                continue
            raise RuntimeError(f"HTTP {e.code} {method} {url}: {err_body}") from e
        except urllib.error.URLError as e:
            if attempt < retries - 1:
                time.sleep(2.0 * (attempt + 1))
                last_err = e
                continue
            raise RuntimeError(f"Network error {method} {url}: {e}") from e
    raise RuntimeError(f"Request failed after {retries} attempts: {last_err}")


class Agent37Client:
    def __init__(self, api_key: str) -> None:
        self.api_key = api_key
        self._api_headers = {"Authorization": f"Bearer {api_key}"}
        self._sandbox_headers = {"X-Agent37-Key": api_key}

    def list_instances(self) -> list[dict[str, Any]]:
        res = api_request("GET", f"{API_BASE}/instances", self._api_headers)
        return res.get("data", [])

    def create_instance(self, params: dict[str, Any]) -> dict[str, Any]:
        return api_request(
            "POST",
            f"{API_BASE}/instances",
            self._api_headers,
            body=params if params else {},
            timeout=180,
        )

    def delete_instance(self, instance_id: str) -> dict[str, Any]:
        return api_request(
            "DELETE",
            f"{API_BASE}/instances/{instance_id}",
            self._api_headers,
            timeout=120,
        )

    def mint_signed_url(self, instance_id: str, port: int, ttl_seconds: int = 600) -> dict[str, Any]:
        return api_request(
            "POST",
            f"{API_BASE}/instances/{instance_id}/signed-url",
            self._api_headers,
            body={"port": port, "ttl_seconds": ttl_seconds},
        )

    def exec_cmd(
        self,
        instance_id: str,
        command: str,
        user: str | None = None,
        background: bool = False,
        timeout: int = 900,
    ) -> dict[str, Any]:
        body: dict[str, Any] = {"command": command}
        if user:
            body["user"] = user
        if background:
            body["background"] = True
        return api_request(
            "POST",
            f"{SANDBOX_BASE}/instances/{instance_id}/exec",
            self._sandbox_headers,
            body=body,
            timeout=timeout,
        )

    def upload_file(self, instance_id: str, local_path: Path, remote_path: str, user: str | None = None) -> None:
        raw = local_path.read_bytes()
        remote_dir = os.path.dirname(remote_path) or "."
        r_dir_q = shlex.quote(remote_dir)
        r_path_q = shlex.quote(remote_path)
        init_res = self.exec_cmd(instance_id, f"mkdir -p {r_dir_q} && : > {r_path_q}", user=user)
        if init_res.get("exit_code", 1) != 0:
            raise RuntimeError(f"Failed initializing remote file {remote_path}: {init_res}")

        for offset in range(0, len(raw), UPLOAD_CHUNK_BYTES):
            chunk = raw[offset : offset + UPLOAD_CHUNK_BYTES]
            b64 = base64.b64encode(chunk).decode("ascii")
            res = self.exec_cmd(
                instance_id,
                f"printf '%s' {shlex.quote(b64)} | base64 -d >> {r_path_q}",
                user=user,
            )
            if res.get("exit_code", 1) != 0:
                raise RuntimeError(f"Failed uploading chunk to {remote_path}: {res}")

    def download_file(self, instance_id: str, remote_path: str, local_path: Path, user: str | None = None) -> None:
        r_path_q = shlex.quote(remote_path)
        size_res = self.exec_cmd(instance_id, f"wc -c < {r_path_q}", user=user)
        if size_res.get("exit_code", 1) != 0:
            raise RuntimeError(f"Failed reading remote file size for {remote_path}: {size_res}")
        total_bytes = int(size_res["stdout"].strip())

        local_path.parent.mkdir(parents=True, exist_ok=True)
        out_chunks: list[bytes] = []
        offset = 0
        while offset < total_bytes:
            cmd = (
                f"python3 -c 'import base64, sys; f=open(sys.argv[1], \"rb\"); "
                f"f.seek({offset}); sys.stdout.write(base64.b64encode(f.read({DOWNLOAD_CHUNK_BYTES})).decode())' "
                f"{r_path_q}"
            )
            res = self.exec_cmd(instance_id, cmd, user=user)
            if res.get("exit_code", 1) != 0 or res.get("truncated"):
                raise RuntimeError(f"Failed downloading chunk at offset {offset} from {remote_path}: {res}")
            chunk = base64.b64decode(res["stdout"].strip())
            if not chunk:
                break
            out_chunks.append(chunk)
            offset += len(chunk)

        local_path.write_bytes(b"".join(out_chunks))


def parse_mapping(spec: str) -> tuple[str, str]:
    if ":" not in spec:
        raise argparse.ArgumentTypeError(f"Expected SRC:DST format, got: {spec}")
    src, dst = spec.split(":", 1)
    return src, dst


def run_smoke_test(client: Agent37Client, args: argparse.Namespace) -> int:
    print("[agent37] Starting end-to-end smoke test...")
    create_body: dict[str, Any] = {}
    if args.type and args.type != "default":
        create_body["type"] = args.type
    if args.template:
        create_body["template"] = args.template
    if args.region:
        create_body["region"] = args.region

    t0 = time.monotonic()
    inst = client.create_instance(create_body)
    inst_id = inst["id"]
    print(f"[agent37] Created instance: {inst_id} (status={inst.get('status')}, resources={inst.get('resources')})")

    try:
        with tempfile.TemporaryDirectory() as tmpdir:
            local_in = Path(tmpdir) / "input.json"
            local_out = Path(tmpdir) / "output.json"
            payload = {"source": "agentic-workflow-smoke-test", "numbers": [3, 4, 5]}
            local_in.write_text(json.dumps(payload), encoding="utf-8")

            client.upload_file(inst_id, local_in, "/tmp/smoke_in.json")
            cmd = (
                "python3 -c 'import json, os, platform; "
                "d=json.load(open(\"/tmp/smoke_in.json\")); "
                "out={\"ok\": True, \"host\": platform.node(), \"os\": platform.platform(), "
                "\"cpus\": os.cpu_count(), \"sum_squares\": sum(x*x for x in d[\"numbers\"])}; "
                "json.dump(out, open(\"/tmp/smoke_out.json\", \"w\")); print(json.dumps(out))'"
            )
            res = client.exec_cmd(inst_id, cmd)
            if res.get("exit_code", 1) != 0:
                print(f"[agent37] Smoke command FAILED: {res}", file=sys.stderr)
                return 1

            client.download_file(inst_id, "/tmp/smoke_out.json", local_out)
            returned = json.loads(local_out.read_text(encoding="utf-8"))
            assert returned["ok"] is True and returned["sum_squares"] == 50, f"Unexpected result: {returned}"
            elapsed = round(time.monotonic() - t0, 2)
            print(f"[agent37] Returned artifact verified ({elapsed}s): {json.dumps(returned)}")
            return 0
    finally:
        print(f"[agent37] Deleting ephemeral instance {inst_id}...")
        client.delete_instance(inst_id)
        print(f"[agent37] Deleted instance {inst_id} cleanly (billing stopped).")


def main() -> int:
    parser = argparse.ArgumentParser(description="Offload CPU/VM tasks to Agent 37 safely with automatic cleanup.")
    parser.add_argument("--env-file", default=os.environ.get("WORKFLOW_ENV_FILE", ""), help="Optional .env file (default: auto-loads .env.vm, .env, ~/.env.vm)")
    parser.add_argument("--check", action="store_true", help="Verify API key and list active instances without creating compute")
    parser.add_argument("--smoke-test", action="store_true", help="Create -> upload -> exec -> download -> delete smoke test")
    parser.add_argument("--instance-id", help="Reuse an existing Agent 37 instance ID instead of creating a new one")
    parser.add_argument("--type", choices=["default", "vm", "performance"], default="default", help="Agent 37 instance type")
    parser.add_argument("--template", help="Template name (e.g. agent37-base, agent37-ubuntu, agent37-android)")
    parser.add_argument("--region", choices=["us", "eu", "ap-south"], help="Optional region (eu/ap-south require --type vm)")
    parser.add_argument("--cpu", type=int, help="vCPU count (2, 4, or 8 for vm/performance)")
    parser.add_argument("--memory", type=int, help="RAM in GB (4, 8, 16, 32, or 64 for vm/performance)")
    parser.add_argument("--disk", type=int, help="Disk size in GB")
    parser.add_argument("--cmd", help="Shell command to execute inside the instance")
    parser.add_argument("--user", help="User to run exec as (e.g. 'root')")
    parser.add_argument("--upload", action="append", default=[], help="Upload local file before exec (LOCAL_PATH:REMOTE_PATH)")
    parser.add_argument("--download", action="append", default=[], help="Download remote file after exec (REMOTE_PATH:LOCAL_PATH)")
    parser.add_argument("--signed-port", type=int, help="Mint a clickable browser signed URL for this port (e.g. 6080 or 6901)")
    parser.add_argument("--keep", action="store_true", help="Keep instance running/sleeping after exec instead of deleting")
    parser.add_argument("--auto-sleep", type=int, default=900, help="Idle timeout seconds when --keep is used (default: 900)")
    parser.add_argument("--auto-delete", type=int, default=86400, help="Auto-delete seconds after sleep when --keep is used (default: 86400)")
    parser.add_argument("--json", action="store_true", help="Print machine-readable JSON summary")
    args = parser.parse_args()

    load_env_file(args.env_file)
    api_key = get_api_key()
    client = Agent37Client(api_key)

    if args.check:
        instances = client.list_instances()
        if args.json:
            print(json.dumps({"ok": True, "instance_count": len(instances), "instances": instances}, indent=2))
        else:
            print(f"[agent37] Auth OK. Existing instances: {len(instances)}")
            for inst in instances:
                print(f"  - {inst.get('id')} | status={inst.get('status')} | type={inst.get('type')} | template={inst.get('template')}")
        return 0

    if args.smoke_test:
        return run_smoke_test(client, args)

    if not args.cmd and not args.signed_port:
        parser.error("Provide --cmd, --smoke-test, --check, or --signed-port")

    created_new = False
    instance_id = args.instance_id

    if not instance_id:
        create_body: dict[str, Any] = {}
        if args.type != "default":
            create_body["type"] = args.type
        if args.template:
            create_body["template"] = args.template
        if args.region:
            create_body["region"] = args.region
        resources: dict[str, int] = {}
        if args.cpu:
            resources["cpu"] = args.cpu
        if args.memory:
            resources["memory"] = args.memory
        if args.disk:
            resources["disk"] = args.disk
        if resources:
            create_body["resources"] = resources
        if args.keep:
            create_body["auto_sleep"] = True
            create_body["idle_timeout_seconds"] = args.auto_sleep
            create_body["auto_delete_seconds"] = args.auto_delete

        inst = client.create_instance(create_body)
        instance_id = inst["id"]
        created_new = True
        if not args.json:
            print(f"[agent37] Created instance {instance_id} (type={args.type}, template={inst.get('template')}, resources={inst.get('resources')})")

    exit_code = 0
    result_summary: dict[str, Any] = {"instance_id": instance_id, "kept": bool(args.keep or not created_new)}

    try:
        for mapping in args.upload:
            src, dst = parse_mapping(mapping)
            client.upload_file(instance_id, Path(src), dst, user=args.user)

        if args.cmd:
            res = client.exec_cmd(instance_id, args.cmd, user=args.user)
            result_summary["exec"] = res
            exit_code = int(res.get("exit_code", 0))
            if not args.json:
                if res.get("stdout"):
                    sys.stdout.write(res["stdout"])
                if res.get("stderr"):
                    sys.stderr.write(res["stderr"])

        if args.signed_port:
            signed = client.mint_signed_url(instance_id, args.signed_port)
            result_summary["signed_url"] = signed
            if not args.json:
                print(f"[agent37] Live signed URL (port {args.signed_port}): {signed.get('url')}")

        for mapping in args.download:
            src, dst = parse_mapping(mapping)
            client.download_file(instance_id, src, Path(dst), user=args.user)
            result_summary.setdefault("downloaded", []).append(dst)

    finally:
        if created_new and not args.keep:
            client.delete_instance(instance_id)
            if not args.json:
                print(f"[agent37] Deleted ephemeral instance {instance_id} (billing stopped).")

    if args.json:
        print(json.dumps(result_summary, indent=2))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
