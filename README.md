# Overlook

An original iPadOS tweak that adds feed, player, Shorts, navigation and segment-skipping controls to the YouTube app. It aims to offer the features ReVanced offers on Android, with its own code, wording and design. It is not affiliated with ReVanced, YouTube or Google.

**Status: 0.1.0, never run on a device.** The source passes a compile check against hand-written stand-in headers, and the standalone logic has tests. It has not been built with Apple's SDK. See [docs/COVERAGE.md](docs/COVERAGE.md) for each feature, what is unconfirmed and what was left out.

## Build

**On a Mac:** install Xcode and [Theos](https://theos.dev/docs/installation), clone [YouTubeHeader](https://github.com/PoomSmart/YouTubeHeader) and [PSHeader](https://github.com/PoomSmart/PSHeader) into `$THEOS/include`, then run:

    make package FINALPACKAGE=1

Add `ROOTLESS=1` for a rootless jailbreak.

**Without a Mac:** put this folder in a GitHub repository. `.github/workflows/build.yml` builds the package on a macOS runner and attaches it to the run.

## Install

- **Jailbroken iPad:** install the `.deb`.
- **Not jailbroken:** supply your own copy of the YouTube app, inject the `.deb` with a sideloading tool that supports tweaks, and sign it with your Apple ID. The app is not included. Changing the app may break YouTube's terms, so consider using a spare account first.

## First run

1. Open YouTube's settings and choose **Overlook**.
2. Open **Diagnostics** to see which hooks were found in your app version.
3. If the app freezes while loading a feed, suspect `Modules/LayoutEngine.x` first: it reads component details while the app may hold a lock.

## Services contacted

Segment skipping uses sponsor.ajay.app, dislike counts use returnyoutubedislikeapi.com, and the optional DeArrow thumbnails use dearrow-thumb.ajay.app. Each can be turned off in the settings.

## Development

- `bash tools/check.sh` compile-checks everything (Debian WSL or Linux, with Logos). Put the two header repositories in `tools/deps`.
- `bash Tests/run.sh` runs the logic tests.
- `Core/` holds the settings registry, component filter, player state and portable logic. `Modules/` holds the features.

## Licence

GPL-3.0, see [LICENSE](LICENSE).
