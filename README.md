# Ojos

Ojos remembers the resolution you want on each display, for each desk. Your
MacBook on its own, with a monitor, and with two monitors are three different
setups. Everything stays on your Mac.

## Build and open

Ojos runs on macOS 15 or newer. Build with the Xcode 27 Command Line Tools
(Swift 6.4 and the macOS 27 SDK). You don’t need the Xcode app.

```sh
git clone https://github.com/jethros-projects/ojos.git
cd ojos
./script/build_and_run.sh build
open dist/Ojos.app
```

Quit any older copy first. The build step packages and ad-hoc signs the app
without opening it. It passes the actual SDK version to the linker to avoid
[Swift Build reporting the deployment target as the SDK](https://github.com/swiftlang/swift-build/issues/1887).
Use the bundle rather than `swift run` for the current macOS appearance and
login item support. To rebuild and restart in one step, run
`./script/build_and_run.sh`.

## Use Ojos

Choose **Open Ojos…** from the displays icon in the menu bar. Closing the
window leaves Ojos running there.

- Connect a monitor. The setup appears under **Connected now**. Pick a
  resolution in the window or the menu bar to apply and save it, or choose
  **Save This Setup** to remember the current resolutions.
- Ojos restores saved resolutions at launch, on wake and when that set of
  displays reconnects. Switch **Restore automatically** off for any setup.
- If a resolution changes while you’re connected, choose **Restore Saved**
  to switch back, or **Save Current** to keep the change.
- Select another saved setup to edit its last known choices for next time.
  If a mode is no longer offered, Ojos flags it instead of guessing.
- Right-click a saved setup and choose **Delete Setup…**. Deleting never
  changes the screens. **Undo Last Change** is also in the menu bar.

Ojos uses CoreGraphics active displays and matches external displays by vendor,
model and serial number, not by name or port. If two active displays report
the same identity, Ojos pauses rather than risking a change to the wrong one.
Mirrored displays may appear as one.

## Upgrading and login

Before upgrading, back up `~/.config/ojos/` and, if present,
`~/Library/LaunchAgents/com.jethrosprojects.ojos.plist`. **Settings…** shows
the **Launch at login** switch and a shortcut to `~/.config/ojos/setups.json`.
On first launch Ojos moves its old one-shot login plist out of LaunchAgents
to a `.plist.bak` file in `~/.config/ojos/` and requests login startup through
`SMAppService.mainApp`. Check **System Settings → General → Login Items**
if macOS asks for approval. Ojos doesn’t turn it back on each launch.

When there’s no `setups.json`, Ojos reads `~/.config/ojos/automations.json`,
falling back to `~/.config/display-automations/automations.json` only if the
first file is absent. The originals stay untouched. On first save or import
the new file retains the old settings so monitors that aren’t connected yet
can migrate later.

For each new display combination, enabled matches supply the attached,
built-in or main display resolutions in file order (last assignment wins).
Untargeted displays keep their current resolutions. Disabled entries don’t
activate. Deleting a setup prevents reimport for that combination. Ojos won’t
replace an unreadable file: correct it or restore a backup, then reopen Ojos.

To roll back, turn off **Launch at login**, quit Ojos, and build the
`v1.0.0` tag. Version 1 uses its original file and recreates its LaunchAgent.
Changes made in Ojos 2 don’t sync back.

## Tests

```sh
swift test --scratch-path "$HOME/Library/Caches/com.jethrosprojects.ojos/build"
```

Tests use simulated displays and login services, synthetic version 1 data
and temporary directories. For isolated builds, set `OJOS_SCRATCH_PATH` and
`OJOS_DIST_DIR` before running the build script.

MIT. See [LICENSE](LICENSE).
