# Ojos

> Display rules for Macs that move between desks.

**In one sentence:** Ojos watches for specific external monitors and applies the
display resolutions you want, for both the attached monitor and the MacBook
screen.

macOS remembers display settings most of the time, until it does not: a dock
changes, a monitor wakes in the wrong order, the laptop panel becomes tiny, or
the external display lands in the wrong scaled mode. Ojos is the small local
primitive for that problem. It listens for display changes, matches monitors by
hardware identity, and applies saved CoreGraphics display modes.

It is intentionally plain:

- SwiftUI Mac app
- no cloud service
- no private server
- JSON config on disk
- automatic LaunchAgent for login startup
- public CoreGraphics display APIs

## Quick Start

```sh
git clone https://github.com/jethros-projects/ojos.git
cd ojos
./script/build_and_run.sh
```

The script builds with SwiftPM, stages `dist/Ojos.app`, and opens Ojos as a
menu bar utility. The main window stays hidden until you choose **Open Ojos**
from the menu bar item.

## What It Does

Ojos models each rule as:

```text
When this monitor is attached
Then set these displays to these resolutions
```

For example:

- when an LG UltraFine with a specific vendor/model/serial is connected
- set the LG to `2560 x 1440 @ 60Hz`
- set the MacBook display to `1496 x 967 @ 120Hz`

The match is hardware-specific, so a rule for one monitor should not fire for a
different random screen.

## Requirements

- macOS 15 or newer
- Xcode Command Line Tools
- Swift 5.10-compatible toolchain

Install the command-line tools if needed:

```sh
xcode-select --install
```

## Build And Run

```sh
./script/build_and_run.sh          # build and open Ojos in the menu bar
./script/build_and_run.sh --verify # build, open, and confirm process exists
./script/build_and_run.sh --logs   # open and stream app logs
```

You can also build directly:

```sh
swift build
```

For a GUI app, prefer the script. It creates a real `.app` bundle with bundle
metadata before launching, which behaves better than running the SwiftPM binary
directly.

## Data Location

Ojos stores rules locally:

```text
~/.config/ojos/automations.json
```

Older development builds used:

```text
~/.config/display-automations/automations.json
```

Ojos imports that file automatically on first launch when the new config does
not exist.

## Login Startup

Ojos installs a per-user LaunchAgent automatically when it starts:

```text
~/Library/LaunchAgents/com.jethrosprojects.ojos.plist
```

That agent opens `Ojos.app` at login as a menu bar utility. There is no
privileged helper.

## Trust Boundary

Ojos is local-first utility software. It can change display modes through
CoreGraphics, write a JSON config file, and install a user LaunchAgent. It does
not upload data, run a daemon as root, or claim to manage enterprise fleets.

## Project Layout

```text
Sources/Ojos/App/       SwiftUI app entrypoint
Sources/Ojos/Views/     main window, sidebar, settings, menu bar extra
Sources/Ojos/Models/    display and automation value models
Sources/Ojos/Services/  CoreGraphics, display watcher, login item support
Sources/Ojos/Stores/    persistence and app state
Resources/              app icon and bundle resources
script/                 build/run helper
```

## Why The Name

Ojos means "eyes". It keeps an eye on the screens you attach and puts them back
where your eyes expect them to be.

## License

MIT. See [LICENSE](LICENSE).
