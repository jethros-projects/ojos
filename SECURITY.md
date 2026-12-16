# Security

Ojos is a local macOS utility. It stores display setups in a user-owned JSON file
and uses the system login item service.

## Reporting

Please report security issues privately by opening a GitHub security advisory on
the repository, or by contacting the maintainers through the Jethros Projects
GitHub organization.

Do not publish proof-of-concept details for an unresolved issue in a public
issue.

## Trust Boundary

Ojos does not:

- run as root
- install a privileged helper
- upload configuration
- collect analytics
- manage other Macs

Ojos does:

- enumerate active displays with CoreGraphics
- set display modes with CoreGraphics
- write `~/.config/ojos/setups.json`, which includes hardware identifiers,
  available resolutions and any imported version 1 settings
- read, but never change, old `automations.json` files under `~/.config/ojos`
  or `~/.config/display-automations`
- move the old `~/Library/LaunchAgents/com.jethrosprojects.ojos.plist` into
  `~/.config/ojos` as a backup when it matches Ojos’s old login job
- register the main app at first launch using `SMAppService` and let you
  disable it in Settings

The local build is ad-hoc signed, not notarized. Build from source you trust.
Don’t share setup files publicly: they can identify your monitors.

Security-sensitive changes should keep that boundary intact.
