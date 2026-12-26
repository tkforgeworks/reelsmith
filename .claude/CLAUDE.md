# Reelsmith — Claude Reference

## What this is

A simple one-second-a-day video app: record or import a clip each day, keep one
second of it, and compile the days into one video. Android first. Current
phase: building `0.1.0`. The design is locked: the canvas linked from epic
REEL-20 (17 phone screens) is the reference for every screen. The theme is
`forge_ui`'s seed scheme (`forgeColorScheme`, temporary seed `#1E6A72`) with
the surface roles shifted two tones darker, light only (see the REEL-20
comment; FU-14 would move the shift into `forge_ui`).

**This repo is public.** Never name or describe a person the app is for, or
quote personal details from Jira, in code, docs, commits, branches or PRs. Say
"the user". The copyright holder in `NOTICE` and the `CODEOWNERS` handle are
the only exceptions.

## Stack & commands

Flutter 3.47.5 / Dart 3.13.4. Package `reelsmith`, application id
`com.tkforgeworks.reelsmith`.

| Task | Command |
|---|---|
| Install | `flutter pub get` |
| Format check | `dart format --output=none --set-exit-if-changed .` |
| Lint | `flutter analyze` |
| Test | `flutter test` |
| Regenerate Drift code | `dart run build_runner build` (commit the `.g.dart`; CI doesn't generate it) |
| Release build | `scripts/release/build-android.sh` (`ANDROID_SIGNING=debug` for a dry run without the keystore) |

## Repo & process conventions (org standard)

- Branching (org standard, `tkforgeworks/.github/docs/branching-and-release.md`):
  `main` is the released state; work accumulates on the current release branch
  `vX.Y.Z/main` (currently `v0.1.0/main`); topic branches PR **into the
  release branch**, never into `main`; the release branch reaches `main` via a
  release PR.
- `main` is protected by the org repository ruleset: PR-only, no force-push or
  deletion, **no bypass actors** (not even admins). Required check: `ci / ci`.
  Release branches (`v*/main`) have a second ruleset: no force-push/deletion,
  no required check (the bump scripts push to them directly).
  Topic branches are deleted automatically when their PR merges (repo
  setting); a finished release branch is deleted by hand.
  Standard: `tkforgeworks/.github/docs/branch-protection-ruleset.md`.
- CI consumes the shared reusable workflow
  `tkforgeworks/.github/.github/workflows/ci-flutter.yml@main`.
  Don't hand-roll steps that belong in the shared workflow — change it there.
  It does not build the app; builds belong to `release.yml`. Jobs run on
  `ubuntu-*`; a Windows or macOS job only when it builds or tests something
  specific to that OS, with a comment saying why.
- The Flutter version is pinned in `ci.yml`, `release.yml` and `.fvmrc`. Move
  all three together.
- **Commit subjects are the changelog.** `REEL-N: Imperative summary`.
  Bug fixes: `REEL-N: Fix ...`. Release notes are generated from subjects by
  `release-notes.yml`; `ticket-prefix: REEL`.
- Jira project **Reelsmith**, key **`REEL`**. Move a ticket to *In
  Progress* when its branch opens. **Never close a ticket unless asked** —
  comment "Actions taken" + commit hash and leave it for the human to verify.
- Branch names: `vX.Y.Z/REEL-N-short-topic`, cut from and PR'd into
  `vX.Y.Z/main`.
- Releases (tagless pipeline): **never hand-edit the version or push tags.**
  `scripts/release/bump-version.{ps1,sh} <rc|final>` on the `vX.Y.Z/main`
  branch (the base version comes from the branch name). CI creates the tag
  when it publishes.
- When a new release branch is cut, point every `target-branch` in
  `.github/dependabot.yml` at it, in a PR straight into `main`.
- License: **Apache-2.0** (`LICENSE` is the verbatim Apache text — never
  edit it). Image assets (`.svg`/`.png`/etc.) are **all rights reserved** via
  `NOTICE`. Standard: `tkforgeworks/.github/docs/licensing.md`.
- Update this file as the last step of closing any ticket that changed
  conventions, architecture, or status.

## Architecture decisions (locked)

- Android only for `0.1.0`; `ios/` is kept but not built.
- The application id is permanent: a build has been uploaded to Google Play.
- Video work (trim, crop, date stamp, join) uses Media3 Transformer through
  the app's own channel (`VideoEngine.kt` / `lib/video/video_engine.dart`),
  not FFmpeg: FFmpeg's hardware H.264 encoder failed on the test phone (see
  `docs/video-engine-spike.md`). Keep `media3Version` equal to the Media3
  version the `video_player` plugin uses.
- Clip storage (`lib/clips/`): `ClipStore` is the only way clips are saved,
  replaced or deleted. One clip per day **and shape** in a Drift table, files
  in the app's own folder, and a copy in the "Reelsmith" gallery album through
  the app's own MediaStore channel (`Gallery.kt`). Replacing or deleting a day
  removes its gallery copy too. A failed gallery copy never fails a save.
- Getting a clip (`lib/capture/`): `Capture` runs the whole flow, from the
  camera (`FilmCamera`, a thin wrapper around the `camera` package) or the
  system video picker, through `PickSecondScreen`, to `ClipMaker`. The camera
  is let go whenever another screen or app covers it.
- Pinching or dragging the picture on `PickSecondScreen` crops it (`Framing`).
  The crop is a rectangle in fractions of the upright picture, which the
  preview and `VideoEngine.normalise` both use. Null means the middle.
- An imported video with a date only fills the day it was taken, in the
  phone's local time (`import_rule.dart`). Without a date the user is warned
  and decides. Filming today never asks.
- Making a video (`lib/reel/`): `ReelMaker` joins the chosen days' clips by
  copying them (`ReelJoiner`), encoding again only when the copy fails or the
  clips aren't all stored the same way up (a joined file has one rotate flag), and
  saves the result in its own "Reelsmith videos" gallery album. The app keeps
  its own copy only while the video is on screen, and no record of it. It
  works only while the app is open: no background service or notification.
- `ClipMaker` turns any video into a stamped one-second clip and saves it.
- No state-management package: screens get what they need through their
  constructor, wired in `main.dart`, and the home screen listens to
  `ClipStore.watchAll`.
- Settings (`lib/settings/settings.dart`): `SettingsStore`, a `ValueNotifier`
  kept in `shared_preferences`. The video shape is a setting only until the
  first clip; after that `ClipLibrary.lockedShape` (from the clips themselves)
  decides. The date stamp is part of the picture, so its settings only affect
  new clips.
- The first run (`lib/first_run/`) shows until `Settings.firstRunDone`. It
  explains the permissions before Android asks; a refused one is asked again
  when it's needed. `permission_handler` stays on 12 until Flutter builds
  against Android SDK 37.
- The daily reminder (`lib/reminder/`, `Reminder.kt`) is the app's own channel,
  not `flutter_local_notifications` (which needs Android SDK 37). Android's
  side keeps the time and the last filmed day, so it works while the app is
  closed. It uses approximate alarms on purpose: exact ones need a permission
  that Play reviews.
- Landscape clips are filmed with the camera screen turned sideways, whatever
  the phone's rotation setting. Every other screen follows the phone.
- `PrivacyScreen` (`lib/settings/about.dart`) says what the app does with data.
  Check it with every new permission or package.
- The theme is `lib/app/theme.dart`; colours come from it, never literals.
- `minSdk` is 29 (Android 10), so the gallery needs no storage permission.
- Every change to a Drift table needs a schema version bump and an upgrade
  step.

## Current status

- `v0.1.0/main` is open. `v0.2.0/main` exists too, cut from it, and has nothing
  of its own yet but its version. Don't cut a `0.2.0` release candidate before
  `0.1.0` is final: both go to the same Play track, and Play needs rising build
  numbers.
- The app opens on the calendar home (`lib/home/`,
  REEL-6). Filming, importing and picking the second work in the app
  (`lib/capture/`, REEL-5 and REEL-37).
- The home menu has "Make a video" (`lib/reel/`, REEL-8), Settings and About
  (`lib/settings/`, REEL-9), and "Phone checks" (`lib/spike/`: video engine,
  clip storage and joining 365 clips) in release candidates and debug builds
  only.
- The daily reminder (REEL-7) is set in the first run and in settings.
- The logo (a film strip on a gradient circle) is the launcher icon and
  `AppBadge`. Its sources and the Play icon are in `assets/brand/`; the
  launcher icons are generated from them (`assets/brand/README.md`).
- The upload keystore exists (kept in the password manager) and its three repo
  secrets are set. `v0.1.0-rc.1` is the first signed prerelease, and its AAB
  has been uploaded to Google Play by hand.
- `release.yml` announces each published release in Discord, using the
  `DISCORD_RELEASE_WEBHOOK_URL` repo secret. The `play-store` job uploads each
  release's AAB to Play (RCs to internal) with Reelsmith's own service account,
  through the `GCP_WORKLOAD_IDENTITY_PROVIDER` and `PLAY_SERVICE_ACCOUNT` repo
  variables. Until those are set, the job fails without touching the release.
