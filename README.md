# Reelsmith

A simple one-second-a-day video app: keep one short clip per day and compile the days into a single video.

## Status

Pre-release. `0.1.0` is being built: the calendar home, filming, importing, choosing the second, making a video, settings and the daily reminder work. Testing on phones comes next.

## Development

Flutter 3.47.5 (stable, see `.fvmrc`), Android SDK, JDK 17+. The application id is `com.tkforgeworks.reelsmith`. Android is the only platform built for now; `ios/` is kept for later.

```sh
flutter pub get
flutter run                                          # on a connected device or a running emulator
dart format --output=none --set-exit-if-changed .    # the three checks CI runs, from the repo root
flutter analyze
flutter test
```

CI consumes the org's reusable [`ci-flutter.yml`](https://github.com/tkforgeworks/.github/blob/main/.github/workflows/ci-flutter.yml); the check reports as `ci / ci`. It does not build the app: platform builds belong to the release workflow.

## Contributing / branch policy

This repo follows the TK ForgeWorks branching model ([`docs/branching-and-release.md`](https://github.com/tkforgeworks/.github/blob/main/docs/branching-and-release.md)):

- `main` is the released state and only moves by merging a release PR.
- Work accumulates on the current release branch, `v0.1.0/main`.
- Topic branches are named `v0.1.0/REEL-N-short-topic` and PR into the release branch, never into `main`.
- Commit subjects are the changelog: `REEL-N: Imperative summary`, with `REEL-N: Fix ...` for bug fixes.

Both branches are protected by repository rulesets per [`docs/branch-protection-ruleset.md`](https://github.com/tkforgeworks/.github/blob/main/docs/branch-protection-ruleset.md).

Work is tracked in Jira project [REEL](https://tkforgeworks.atlassian.net/browse/REEL).

## Releasing

Releases use the org's tagless Flutter pipeline ([`release-flutter.yml`](https://github.com/tkforgeworks/.github/blob/main/.github/workflows/release-flutter.yml)). Version bumps are ordinary commits made on the release branch:

```sh
scripts/release/bump-version.sh rc      # X.Y.Z-rc.N: CI publishes a prerelease
scripts/release/bump-version.sh final   # X.Y.Z: opens the release PR; merging it cuts the stable release
```

CI builds a signed APK and AAB with `scripts/release/build-android.sh` and creates the tag when it publishes. Never hand-edit the version or push tags.

Signing uses an upload keystore that is never committed. `scripts/release/new-android-keystore.ps1` (or `.sh`) creates it once; save both files it writes in the password manager. Running it again with `-SetSecrets` sets the repo secrets (the `.sh` prints the commands instead). Until those secrets exist, the Android release build fails on purpose.

## License

Apache-2.0 — see [`LICENSE`](LICENSE). Image assets (logos, icons,
illustrations, screenshots) are **not** covered and are all rights reserved;
see [`NOTICE`](NOTICE).
