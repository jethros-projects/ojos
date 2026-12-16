# Contributing

Keep Ojos small, local and easy to use from the menu bar.

## Development

Follow the [build instructions](README.md#build-from-source). Before a PR:

```sh
swift test --enable-swift-testing --scratch-path "$HOME/Library/Caches/com.jethrosprojects.ojos/tests"
./script/build_and_run.sh build
```

Tests simulate displays and login. Set `OJOS_SCRATCH_PATH` and `OJOS_DIST_DIR`
to isolate the script’s output.

## Good pull requests

- Keep display behavior local and inspectable.
- Prefer SwiftUI and AppKit over custom controls.
- Use plain words: “monitor”, “display”, “resolution”, “setup”.
- Add dependencies only if they simplify the app.
- For display issues, include your macOS version and monitor model.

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
