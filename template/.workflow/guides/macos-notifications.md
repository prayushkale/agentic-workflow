# Make Claude's Sounds and Notifications Work on Your Mac

**What:** The kit plays a chime and shows a macOS banner when Claude needs you or finishes, and can optionally push to your phone. macOS blocks banners from the helper app that shows them (**Script Editor**) until you allow it.
**Why the project needs it:** Story Sessions and autopilot run for a long time. If notifications are blocked, banners fail **silently** (no error anywhere), and you won't know when Claude is waiting for an answer.
**Time:** ~5 minutes · **Cost:** free

## Steps
1. Open Terminal and send a test banner:
   ```bash
   osascript -e 'display notification "test" with title "Claude"'
   ```
   The banner is sent by **Script Editor**, so this first run makes Script Editor appear in your notification settings. If macOS asks whether "Script Editor" may send notifications, click **Allow** (label may differ slightly).
2. Choose **Apple menu  → System Settings**, then click **Notifications** in the sidebar (you may need to scroll down).
3. Under **Application Notifications**, click **Script Editor** and set:
   - **Allow notifications**: on.
   - **Alert Style**: tick **Desktop** (so it shows on screen). Pick **Persistent** if you want banners to stay until you click them, or **Temporary** if they should fade.
   - **Play sound for notification**: on.
4. Go back to **Notifications**, click **your terminal app** (Terminal, iTerm2, Ghostty, Warp, WezTerm… whichever you run Claude in), and turn on the same options. Claude Code and herdr can notify through the terminal too.
5. **Focus check:** if a Focus (like Do Not Disturb or Work) is on, banners are hidden. Open **System Settings → Focus**, click each Focus you use, click **Allowed Apps**, open the **Notifications** pop-up menu and choose **Allow Some Apps**, then click the **Add** (+) button, select **Script Editor** and your terminal app, and click **Add** (label may differ slightly between macOS versions). Or just turn the Focus off from Control Center while Claude works.
6. Test the sound:
   ```bash
   afplay /System/Library/Sounds/Sosumi.aiff
   ```
   No sound? Turn the Mac's volume up (volume keys or Control Center → **Sound**) and check the right output device (speakers / headphones) is selected there.
7. (Optional) Change how the kit sounds by adding lines like these to `~/.zshrc` (open it with `nano ~/.zshrc`, save with Ctrl+O, Enter, Ctrl+X, then open a new Terminal window):
   ```bash
   export WORKFLOW_SOUND_ATTENTION=Sosumi  # sound when Claude needs you
   export WORKFLOW_SOUND_DONE=Glass        # sound when Claude finishes
   export WORKFLOW_SOUND_VOLUME=2          # loudness multiplier (1 = normal)
   export WORKFLOW_SPEECH=0                # keep chimes, skip the spoken summary
   export WORKFLOW_AUDIO=0                 # no sounds and no speech at all
   ```
   See the available sound names with `ls /System/Library/Sounds`.
8. (Optional) **Phone push** with ntfy, useful when you're away from the Mac or running overnight autopilot:
   1. Make up a hard-to-guess topic name. Topic names are public, so anyone who knows yours can read the messages. Run `echo "claude-$(openssl rand -hex 6)"` and use what it prints.
   2. Install the **ntfy** app on your phone (App Store or Google Play), open it, tap **+** (subscribe), type your topic name, and tap **Subscribe** (label may differ slightly).
   3. Add `export WORKFLOW_NTFY_TOPIC="claude-xxxxxxxxxxxx"` (your topic) to `~/.zshrc` the same way as step 7, then open a new Terminal window.

## Check it worked
- `osascript -e 'display notification "test" with title "Claude"'` shows a banner at the top right of the screen.
- `afplay /System/Library/Sounds/Sosumi.aiff` plays a sound.
- Phone push (if set up): `curl -d "test from my Mac" "ntfy.sh/$WORKFLOW_NTFY_TOPIC"` makes your phone buzz. `.workflow/scripts/check-env.sh WORKFLOW_NTFY_TOPIC` prints `set`.

## Send back to Claude
- Reply exactly: `done: banner and sound work` (add `+ ntfy` if your phone got the test).
- Don't paste your ntfy topic name into chat or commit it. Keep it in `~/.zshrc` (or `~/.env.vm` on a VM).

## If something goes wrong
- **The `osascript` command runs but no banner appears:** Script Editor isn't allowed (step 3), **Desktop** isn't ticked, or a Focus is on (step 5). Also check that the banner isn't just sitting in Notification Center (click the clock in the menu bar).
- **Script Editor isn't in the Notifications list:** run the test command from step 1 once more, then close and reopen System Settings.
- **Sound plays in Terminal but not from Claude:** you set `WORKFLOW_AUDIO=0` earlier. Remove that line from `~/.zshrc` and open a new Terminal window.
- **Phone gets nothing:** the topic in the app doesn't exactly match `WORKFLOW_NTFY_TOPIC` (check for typos), or the phone's notifications for ntfy are off in the phone's Settings.

Sources: https://support.apple.com/guide/mac-help/change-notifications-settings-mh40583/mac · https://support.apple.com/guide/mac-help/set-up-a-focus-to-stay-on-task-mchl613dc43f/mac · https://docs.ntfy.sh/ · https://docs.ntfy.sh/subscribe/phone/ · `.claude/hooks/notify.sh` (kit env vars)
