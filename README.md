<h1 align="center">Ojos</h1>
<p align="center"><strong>Every desk, exactly how you left it.</strong></p>
<p align="center">A tiny Mac menu bar app that puts every screen back how you like it when you plug in.</p>
<p align="center">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-314f40?style=flat-square"></a>
  <a href="#build-from-source"><img alt="macOS 15 or later" src="https://img.shields.io/badge/macOS-15%2B-314f40?style=flat-square"></a>
  <a href="Package.swift"><img alt="Swift 6 language mode" src="https://img.shields.io/badge/Swift-6-314f40?style=flat-square"></a>
</p>
<p align="center">
  <a href="#build-from-source">Build from source</a> ·
  <a href="#save-your-first-setup">First setup</a> ·
  <a href="#upgrading-from-version-1">Upgrading</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

![Ojos showing an LG UltraFine at 2304 × 1296 and a MacBook Pro at 1496 × 967, with automatic restore on](docs/assets/ojos-window.png)
<p align="center"><sub>Back at the desk. Both screens match their saved resolutions. Ojos 2 on macOS 27.</sub></p>

Unplug your MacBook and the text is tiny. Make it bigger, plug back in, and
now your editor barely fits. Save one setup with the monitor and one without.
Ojos makes the switch for you. Everything stays on your Mac.

### Build from source

The built app runs on Apple silicon Macs with **macOS 15 or later**.
Building from source requires **macOS 26.6 or later** on Apple silicon and the
**Xcode 27 Command Line Tools** (Swift 6.4 and the macOS 27 SDK). You don’t
need the Xcode app.

```sh
git clone https://github.com/jethros-projects/ojos.git
cd ojos
./script/build_and_run.sh build
```

The script builds and ad-hoc signs `dist/Ojos.app` without opening it.
Quit any older copy and [back up version 1](#upgrading-from-version-1) if
you’re upgrading. Open **Ojos.app** in Finder and look for the displays icon
in the menu bar.

If you keep version 1 as a backup, make sure your Dock shortcut points to
the new **Ojos.app**. Both copies have the same name. If the Dock still
shows the old white frame, remove the old shortcut and drag the new app
to the Dock from Finder.

On first launch, Ojos sets up a per-user LaunchAgent to open the app in
the background at your next login. **Settings → Launch at login** adds
or removes `~/Library/LaunchAgents/com.jethrosprojects.ojos.login.plist`.
The switch reflects that file. Rebuilding in place keeps it working. If
you move the app, open it once from its new location to update the path.
Turning it off sticks across updates.

If macOS blocks background activity, use **Open Login Items** to review
it. You don't need to add Ojos to **Open at Login**. If you added it
manually, remove that entry to avoid opening it twice. When upgrading
from an earlier Ojos 2 build, check the switch if macOS could no longer
read your previous login setting.

### Save your first setup

1. Choose **Open Ojos** from the menu bar. **Connected now** shows the
   displays you’re using together. That’s one setup.
2. Choose **Save This Setup** to keep the current resolutions. Or pick a
   resolution in the window to apply it and save the setup at once.
3. Connect or disconnect a monitor and save the new combination. Close the
   window when you’re done. Ojos stays in the menu bar.

Ojos restores saved resolutions and any saved display order and alignment at
launch, on wake and when those displays reconnect. After rearranging in
System Settings, choose **Save Current** to keep the new positions. You can
turn off **Restore automatically** for each setup.
With the window closed, brief notices offer **Save** for a new setup or
**Undo** after a restore.

### Change a setup

- In **Right now**, drag a display past another to reorder them. To adjust
  its alignment, drag a non-main display up or down in a row, or sideways
  in a stack. Release to apply and save. Ojos snaps near the edges and center
  of the adjacent display toward the main screen and keeps the screens touching.
  Right-click or use VoiceOver actions to align or nudge by 25 points.
  The main display stays fixed.
  A one-point difference in alignment counts as a match.
  Mirrored displays and mixed layouts can’t be reordered here.
- Older setups keep managing resolutions only until you move a display or
  choose **Save Current**. New setups also remember the order when you
  choose **Save This Setup**.
- If macOS changes a resolution while you’re connected, choose **Restore Saved**
  to switch back or **Save Current** to keep the change.
- Select a disconnected setup to edit it using the last known choices. If a
  display no longer offers a saved resolution, Ojos flags it instead of guessing.
- To rename a setup, right-click it and choose **Rename**, or select it and
  press Return; clear the name to go back to the automatic label.
- Right-click a setup and choose **Delete Setup** to forget it without
  changing your screens. To undo, press **⌘Z** in the Ojos window or choose
  **Edit → Undo Last Change**.

The picker shows a short list of sizes, including your saved and current
resolutions. Ojos keeps the current refresh rate when the new size supports
it, otherwise it uses the highest available rate for that scale. Saved
setups keep their exact refresh rates.

Ojos uses the active displays reported by CoreGraphics. It matches external
displays by vendor, model and serial number, not by name or port. If two
active displays report the same identity, Ojos pauses rather than changing
the wrong one. Mirrored displays may appear as one.

### Upgrading from version 1

Before opening Ojos 2, back up `~/.config/ojos/` and, if present,
`~/Library/LaunchAgents/com.jethrosprojects.ojos.plist`. If Ojos recognizes
the old login job, it moves it to a `.plist.bak` file in `~/.config/ojos/`.

Ojos 2 saves setups in `~/.config/ojos/setups.json`. Choose **Settings → Show
in Finder** to find it. If Ojos can’t read a file, it won’t replace it.
Correct it or restore a backup, then reopen Ojos.

<details>
<summary>How Ojos imports your old resolutions</summary>

If there’s no `setups.json`, Ojos reads `~/.config/ojos/automations.json`.
Only if that file is absent does it try `~/.config/display-automations/automations.json`.
Both originals stay untouched. The new file keeps the old settings for
displays you haven’t connected yet.

For each new combination, Ojos applies enabled matches in file order to the
attached, built-in or main display. The last available resolution for each
display wins. If none are available, Ojos flags the first requested resolution.
Other displays keep their current resolutions. Deleting a setup prevents
reimport for that combination.

</details>

**To roll back**, turn off **Launch at login**, quit Ojos and build
[v1.0.0](https://github.com/jethros-projects/ojos/tree/v1.0.0). Version 1
uses its original file and recreates its LaunchAgent. Changes made in Ojos 2
don’t sync back. When you return to Ojos 2, turn **Settings → Launch at login**
back on if you want Ojos to start automatically.
