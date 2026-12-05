#!/usr/bin/env python3
"""Modal GPU & Batch Sandbox offload runner.

Runs ephemeral GPU or CPU tasks on Modal Sandboxes, handles bidirectional file
transfer (upload inputs -> run on GPU/CPU -> download artifacts), and ALWAYS
terminates the sandbox in a try/finally block so GPUs never stay running.

Can be executed zero-install on any machine with `uv`:
  uv run --with modal .workflow/scripts/modal-run.py --smoke-test

Auth (either works):
  1. Local interactive:  modal setup   (creates ~/.modal.toml)
  2. Headless / CI / VM: export MODAL_TOKEN_ID="ak-..." MODAL_TOKEN_SECRET="as-..."
     (or place them in ~/.env.vm and pass --env-file ~/.env.vm)

Examples:
  # Check credentials without launching compute
  uv run --with modal .workflow/scripts/modal-run.py --check

  # Run end-to-end GPU smoke test (T4 -> upload -> nvidia-smi + compute -> download -> terminate)
  uv run --with modal .workflow/scripts/modal-run.py --smoke-test

  # Run a Blender Cycles GPU render on an L40S and pull back the PNG
  uv run --with modal .workflow/scripts/modal-run.py --gpu L40S \\
    --apt xorg,libxkbcommon0 --pip bpy==4.5.0 \\
    --upload scene.blend:/tmp/scene.blend \\
    --cmd "python3 /tmp/render.py" \\
    --download /tmp/render.png:docs/research/assets/render.png
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import tempfile
import time
from pathlib import Path
from typing import Any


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


def import_modal():
    try:
        import modal  # type: ignore
        return modal
    except ImportError as exc:
        raise SystemExit(
            "ERROR: Python package 'modal' is not installed in this interpreter.\n"
            "Run via uv without installing globally:\n"
            "  uv run --with modal .workflow/scripts/modal-run.py ...\n"
            "Or install globally:\n"
            "  uv tool install modal   (or: pip install modal)"
        ) from exc


def has_modal_credentials() -> bool:
    if os.environ.get("MODAL_TOKEN_ID") and os.environ.get("MODAL_TOKEN_SECRET"):
        return True
    modal_toml = Path("~/.modal.toml").expanduser()
    return modal_toml.is_file() and modal_toml.stat().st_size > 0


def parse_mapping(spec: str) -> tuple[str, str]:
    if ":" not in spec:
        raise argparse.ArgumentTypeError(f"Expected SRC:DST format, got: {spec}")
    src, dst = spec.split(":", 1)
    return src, dst


def upload_file(sb: Any, local_path: Path, remote_path: str) -> None:
    fs = getattr(sb, "filesystem", None)
    if fs is not None and hasattr(fs, "copy_from_local"):
        fs.copy_from_local(str(local_path), remote_path)
        return
    with sb.open(remote_path, "wb") as rf:
        rf.write(local_path.read_bytes())


def download_file(sb: Any, remote_path: str, local_path: Path) -> None:
    local_path.parent.mkdir(parents=True, exist_ok=True)
    fs = getattr(sb, "filesystem", None)
    if fs is not None and hasattr(fs, "copy_to_local"):
        fs.copy_to_local(remote_path, str(local_path))
        return
    with sb.open(remote_path, "rb") as rf:
        local_path.write_bytes(rf.read())


def build_image(modal: Any, base_image: str | None, python_version: str, apt_pkgs: list[str], pip_pkgs: list[str]) -> Any:
    if base_image:
        img = modal.Image.from_registry(base_image)
    else:
        img = modal.Image.debian_slim(python_version=python_version)
    if apt_pkgs:
        img = img.apt_install(*apt_pkgs)
    if pip_pkgs:
        img = img.pip_install(*pip_pkgs)
    return img


def run_smoke_test(modal: Any, args: argparse.Namespace) -> int:
    gpu_spec = None if args.gpu.lower() == "none" else args.gpu
    print(f"[modal] Starting end-to-end smoke test (gpu={gpu_spec or 'CPU'})...")
    t0 = time.monotonic()

    app = modal.App(args.app)
    image = modal.Image.debian_slim(python_version=args.python_version)

    with app.run():
        sb = modal.Sandbox.create(app=app, image=image, gpu=gpu_spec, timeout=args.timeout)
        print(f"[modal] Created sandbox: {sb.object_id} (ephemeral app={app.app_id})")

        try:
            with tempfile.TemporaryDirectory() as tmpdir:
                local_in = Path(tmpdir) / "input.json"
                local_out = Path(tmpdir) / "output.json"
                payload = {"source": "agentic-workflow-modal-smoke-test", "values": [2, 3, 6]}
                local_in.write_text(json.dumps(payload), encoding="utf-8")

                upload_file(sb, local_in, "/tmp/smoke_in.json")
                cmd = (
                    "python3 -c '"
                    "import json, os, platform, subprocess; "
                    "d=json.load(open(\"/tmp/smoke_in.json\")); "
                    "gpu=\"none\"; "
                    "r=subprocess.run([\"nvidia-smi\", \"--query-gpu=name,memory.total\", \"--format=csv,noheader\"], capture_output=True, text=True); "
                    "gpu=r.stdout.strip() if r.returncode==0 else \"none\"; "
                    "out={\"ok\": True, \"host\": platform.node(), \"cpus\": os.cpu_count(), \"gpu\": gpu, \"sum_squares\": sum(x*x for x in d[\"values\"])}; "
                    "json.dump(out, open(\"/tmp/smoke_out.json\", \"w\")); "
                    "print(json.dumps(out))'"
                )
                proc = sb.exec("bash", "-lc", cmd, timeout=180)
                stdout = proc.stdout.read()
                stderr = proc.stderr.read()
                rc = proc.wait()
                if rc != 0:
                    print(f"[modal] Smoke command FAILED (rc={rc}):\n{stderr}", file=sys.stderr)
                    return 1

                download_file(sb, "/tmp/smoke_out.json", local_out)
                returned = json.loads(local_out.read_text(encoding="utf-8"))
                assert returned["ok"] is True and returned["sum_squares"] == 49, f"Unexpected result: {returned}"
                if gpu_spec and returned.get("gpu") in ("", "none"):
                    print(f"[modal] WARNING: Requested gpu={gpu_spec} but nvidia-smi reported none", file=sys.stderr)
                elapsed = round(time.monotonic() - t0, 2)
                print(f"[modal] Returned artifact verified ({elapsed}s): {json.dumps(returned)}")
                return 0
        finally:
            print(f"[modal] Terminating sandbox {sb.object_id}...")
            sb.terminate()
            sb.wait(raise_on_termination=False)
            print(f"[modal] Sandbox {sb.object_id} terminated & ephemeral app closed cleanly (0 live apps, billing stopped).")


def main() -> int:
    parser = argparse.ArgumentParser(description="Offload GPU/batch tasks to Modal Sandboxes safely with guaranteed cleanup.")
    parser.add_argument("--env-file", default=os.environ.get("WORKFLOW_ENV_FILE", ""), help="Optional .env file (default: auto-loads .env.vm, .env, ~/.env.vm)")
    parser.add_argument("--check", action="store_true", help="Verify Modal credentials without launching a sandbox")
    parser.add_argument("--smoke-test", action="store_true", help="Create GPU/CPU sandbox -> upload -> exec -> download -> terminate")
    parser.add_argument("--app", default="agentic-workflow-offload", help="Modal App name for grouping sandboxes")
    parser.add_argument("--gpu", default="T4", help="GPU spec (none, T4, L4, A10, L40S, A100, H100, H200, B200, or e.g. L40S:2)")
    parser.add_argument("--cpu", type=float, help="CPU cores (optional)")
    parser.add_argument("--memory", type=int, help="Memory in MiB (optional)")
    parser.add_argument("--timeout", type=int, default=900, help="Sandbox max lifetime in seconds (default: 900)")
    parser.add_argument("--image", help="Optional Docker registry image (e.g. nvidia/cuda:12.4.1-runtime-ubuntu22.04)")
    parser.add_argument("--python-version", default="3.11", help="Python version for debian_slim image (default: 3.11)")
    parser.add_argument("--apt", default="", help="Comma-separated apt packages (e.g. xorg,libxkbcommon0,ffmpeg)")
    parser.add_argument("--pip", default="", help="Comma-separated pip packages (e.g. bpy==4.5.0,torch)")
    parser.add_argument("--volume", action="append", default=[], help="Mount persistent Modal Volume (VOLUME_NAME:/mount/path)")
    parser.add_argument("--cmd", help="Shell command to execute inside the Modal Sandbox")
    parser.add_argument("--upload", action="append", default=[], help="Upload local file before exec (LOCAL_PATH:REMOTE_PATH)")
    parser.add_argument("--download", action="append", default=[], help="Download remote file after exec (REMOTE_PATH:LOCAL_PATH)")
    parser.add_argument("--json", action="store_true", help="Print machine-readable JSON summary")
    args = parser.parse_args()

    load_env_file(args.env_file)
    if not has_modal_credentials():
        raise SystemExit(
            "ERROR: Modal credentials not found (~/.modal.toml or MODAL_TOKEN_ID + MODAL_TOKEN_SECRET).\n"
            "Configure local auth with:\n"
            "  uvx modal setup\n"
            "Or on a headless VM / CI, export MODAL_TOKEN_ID and MODAL_TOKEN_SECRET (from https://modal.com/settings/tokens)."
        )

    modal = import_modal()

    if args.check:
        # Verify credentials cleanly without creating a persistent deployed App!
        client = modal.Client.from_env()
        client.hello()
        out = {"ok": True, "auth": "verified", "persistent_app_created": False}
        if args.json:
            print(json.dumps(out, indent=2))
        else:
            print("[modal] Auth OK (verified cleanly; no deployed app created).")
        return 0

    if args.smoke_test:
        return run_smoke_test(modal, args)

    if not args.cmd:
        parser.error("Provide --cmd, --smoke-test, or --check")

    apt_pkgs = [p.strip() for p in args.apt.split(",") if p.strip()]
    pip_pkgs = [p.strip() for p in args.pip.split(",") if p.strip()]
    gpu_spec = None if args.gpu.lower() == "none" else args.gpu

    volumes: dict[str, Any] = {}
    for vol_spec in args.volume:
        vol_name, mount_path = parse_mapping(vol_spec)
        volumes[mount_path] = modal.Volume.from_name(vol_name, create_if_missing=True)

    app = modal.App(args.app)
    image = build_image(modal, args.image, args.python_version, apt_pkgs, pip_pkgs)

    exit_code = 0
    summary: dict[str, Any] = {"gpu": gpu_spec or "CPU"}

    with app.run():
        create_kwargs: dict[str, Any] = {
            "app": app,
            "image": image,
            "timeout": args.timeout,
        }
        if gpu_spec:
            create_kwargs["gpu"] = gpu_spec
        if args.cpu:
            create_kwargs["cpu"] = args.cpu
        if args.memory:
            create_kwargs["memory"] = args.memory
        if volumes:
            create_kwargs["volumes"] = volumes

        sb = modal.Sandbox.create(**create_kwargs)
        summary["sandbox_id"] = sb.object_id
        summary["app_id"] = app.app_id
        if not args.json:
            print(f"[modal] Created sandbox {sb.object_id} (gpu={gpu_spec or 'CPU'}, ephemeral app={app.app_id})")

        try:
            for mapping in args.upload:
                src, dst = parse_mapping(mapping)
                upload_file(sb, Path(src), dst)

            proc = sb.exec("bash", "-lc", args.cmd, timeout=args.timeout)
            stdout = proc.stdout.read()
            stderr = proc.stderr.read()
            exit_code = int(proc.wait())
            summary["exec"] = {"exit_code": exit_code, "stdout": stdout, "stderr": stderr}

            if not args.json:
                if stdout:
                    sys.stdout.write(stdout)
                if stderr:
                    sys.stderr.write(stderr)

            for mapping in args.download:
                src, dst = parse_mapping(mapping)
                download_file(sb, src, Path(dst))
                summary.setdefault("downloaded", []).append(dst)

        finally:
            sb.terminate()
            sb.wait(raise_on_termination=False)
            if not args.json:
                print(f"[modal] Terminated sandbox {sb.object_id} & closed ephemeral app (0 live apps, billing stopped).")

    if args.json:
        print(json.dumps(summary, indent=2))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
