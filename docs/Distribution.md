# Building, signing and distribution

Prompt is not distributed. This page says how to build it locally, and what the path to a distributable build would be. **Everything below "Local build" is prepared and not tested**: no Developer ID identity exists on the development Mac (`security find-identity` reports none).

## Local build

```sh
cd macOS/Prompt
scripts/build-app.sh release      # build/Prompt.app
open build/Prompt.app
```

The script builds with SwiftPM, assembles the bundle, generates the icon from `identite/Prompt/Prompt-1024.png` and applies an **ad hoc signature**. An ad hoc build runs on the Mac that built it. Copied to another Mac, Gatekeeper refuses it.

macOS ties the microphone and speech-recognition permissions to the signature. With an ad hoc signature, each rebuild can look like a new application, so macOS may ask for the microphone again.

## Before any release

```sh
scripts/check-privacy.sh
```

It fails if the sources gain network code, a remote model, analytics, a private system call, screen capture, or a way to write audio to disk. `scripts/package.sh` runs it first.

## The intended path: Developer ID, outside the Mac App Store

| Step | Command | State |
|---|---|---|
| Sign with the hardened runtime | `PROMPT_SIGN_IDENTITY="Developer ID Application: …" scripts/package.sh` | Not tested |
| Notarise and staple | Same, with `PROMPT_NOTARY_PROFILE=<profile>` | Not tested |
| Check with Gatekeeper | `spctl --assess --type execute build/Prompt.app` | Not tested |

The hardened runtime needs one entitlement, declared in `scripts/Distribution.entitlements`: `com.apple.security.device.audio-input`, for the microphone. Whether on-device speech recognition and the on-device language model need anything more under the hardened runtime has to be checked on a signed build.

Notarisation uploads the archive to Apple. It is the only step that sends anything off the Mac, and it is never run implicitly.

## Why not the Mac App Store, for now

- The App Store requires the sandbox. Prompt keeps files where the user chose them and reopens them later; in a sandbox this needs security-scoped bookmarks. The library already stores bookmarks, but the application has never run sandboxed.
- The global hide shortcut (⌃⌥⌘H) uses a Carbon hot key, which works in a sandbox, but the floating panel above full-screen applications has not been validated there.

Neither is a blocker in principle. Both need a sandboxed build and a test pass before the question is worth deciding.

## Open questions for the owner

- The commercial name. "Prompt" has not been checked for availability.
- The bundle identifier. `local.prompt.Prompt` is a placeholder; a real one is needed before signing.
- The minimum macOS version. The package declares macOS 14; voice following needs the version that provides `SpeechAnalyzer`.
- Updates. There is no update mechanism, by design: adding one means adding network code.
