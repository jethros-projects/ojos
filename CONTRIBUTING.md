# Contributing

Ojos is meant to stay small, local, and boring. Contributions are welcome when
they preserve that shape.

## Development

```sh
git clone https://github.com/jethros-projects/ojos.git
cd ojos
./script/build_and_run.sh build
```

Run the build check before opening a pull request:

```sh
swift test --scratch-path "$HOME/Library/Caches/com.jethrosprojects.ojos/build"
./script/build_and_run.sh build
```

## Good Pull Requests

- Keep display behavior local and inspectable.
- Prefer SwiftUI/AppKit system patterns over custom chrome.
- Keep wording plain: "monitor", "display", "resolution", "setup".
- Avoid adding dependencies unless the app clearly gets simpler.
- Include the macOS version and monitor model when reporting display behavior.

## Scope

In scope:

- monitor matching
- resolution selection
- launch-at-login behavior
- native macOS UI polish
- source-build packaging

Out of scope for this repo:

- hosted dashboards
- fleet management
- MDM policy control
- enterprise compliance features
- privileged helpers
