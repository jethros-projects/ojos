# Security

Ojos is a local macOS utility. It stores display rules in a user-owned JSON file
and can optionally install a per-user LaunchAgent.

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
- write `~/.config/ojos/automations.json`
- optionally write `~/Library/LaunchAgents/com.jethrosprojects.ojos.plist`

Security-sensitive changes should keep that boundary intact.
