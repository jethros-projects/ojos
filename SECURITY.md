# Security

Ojos is a macOS menu bar app. It stores display setups locally and can
open at login using a per-user LaunchAgent.

## Reporting

Report vulnerabilities privately. If you don’t have a private contact, open
an [issue](https://github.com/jethros-projects/ojos/issues) asking for one.
Don’t post vulnerability details or setup files there.

## Trust boundary

Ojos does not:

- run as root
- install a privileged helper
- upload configuration
- collect analytics
- manage other Macs

Ojos does:

- enumerate active displays with CoreGraphics
- set display modes and the order of extended displays with CoreGraphics
- write `~/.config/ojos/setups.json`, which includes hardware identifiers,
  available resolutions and any imported version 1 settings
- read, but never change, old `automations.json` files under `~/.config/ojos`
  or `~/.config/display-automations`
- move the old `~/Library/LaunchAgents/com.jethrosprojects.ojos.plist` into
  `~/.config/ojos` as a backup when it matches Ojos’s old login job
- create `~/Library/LaunchAgents/com.jethrosprojects.ojos.login.plist`
  on first launch. This runs `/usr/bin/open -g` with the absolute path
  to the app once per graphical login, without a shell or elevated privileges
- update that path if you move the app and open it again, and remove the
  recognized agent when you turn off **Launch at login** in Settings.
  Unrecognized or unreadable jobs are left alone
- attempt to unregister the earlier Ojos 2 `SMAppService` login item on
  upgrade. A previous build's signing identity may prevent its removal

The local build is ad-hoc signed, not notarized. Build from source you trust.
Don’t share setup files publicly: they can identify your monitors.

Security-sensitive changes should keep that boundary intact.
