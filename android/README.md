# Brain Gym — Android build

Native Android wrapper around `../index.html`. The web app stays the single source of
truth: `build.ps1` copies it into the APK's assets on every build, so editing
`index.html` and rebuilding is all it takes to update the app.

## Install on your phone

1. Copy `out\BrainGym.apk` to the phone (USB, OneDrive, email to yourself).
2. Tap it. Android will ask to allow installing from this source — approve it.
3. "Brain Gym" appears in your app drawer.

Because the APK is self-signed rather than Play Store–signed, Play Protect may show a
"unknown app" warning; choosing "Install anyway" is expected for a sideloaded build.

Over USB with debugging enabled, this also works:

```bash
adb install -r android/out/BrainGym.apk
```

Updates signed with the same key install straight over the top and keep your scores.
Moving to a different phone is a Backup → copy → Restore round trip (see **Scores**).

## Rebuild after changing index.html

Set the password for the existing local signing key in the current PowerShell
session, then build:

```powershell
$env:BRAIN_GYM_KEYSTORE_PASSWORD = "<your local keystore password>"
powershell -ExecutionPolicy Bypass -File android/build.ps1
```

The script requires Android SDK platform 36, a stable Android SDK build-tools
release, and a JDK. It honors `ANDROID_HOME`/`ANDROID_SDK_ROOT`, `JAVA_HOME`, and
an optional `BRAIN_GYM_BUILD_TOOLS` version override.

Run the lightweight web preflight separately when Node.js is available:

```bash
node android/validate-index.cjs
```

## What it does

`build.ps1` drives the Android SDK build tools directly — no Gradle, no Android
Studio, no network access:

| Step | Tool | Purpose |
|---|---|---|
| 1 | — | copy `index.html` into assets |
| 2 | `aapt2 compile` | compile `res/` |
| 3 | `aapt2 link` | build resource table + assets, emit `R.java` |
| 4 | `javac` | compile `MainActivity.java` + `R.java` |
| 5 | `d8` | class files → `classes.dex` |
| 6 | `zipalign` | insert dex, align to 4 bytes |
| 7 | `apksigner` | sign (v2 + v3 schemes) and verify |

## App details

- Package `com.trionsystem.braingym`, label **Brain Gym**
- Version 1.2 (`versionCode 3`)
- `minSdk 26` (Android 8.0+), `targetSdk 36` (Android 16)
- Fullscreen `WebView`, DOM storage on so scores persist in `localStorage`
- General file/content/network loading disabled; only the packaged asset runs in-app
- Active drills pause their timers while the app is backgrounded
- Hardware **back** returns to the menu during a drill; exits only from the menu
- Citation links in the science panel open in the real browser, not in-app
- Responsive layouts and accessible controls for narrow phones and keyboards
- Adaptive color, round, and Android 13+ themed launcher icons
- Fully offline — nothing is fetched at runtime

## Signing key — keep this file

The current `braingym.keystore` was generated for local sideloading. **Android
requires every update to be signed with the same key**, so if this file is lost you
cannot upgrade an installed copy — users would have to uninstall and reinstall,
losing their scores.

The build no longer stores its password in source. Set
`BRAIN_GYM_KEYSTORE_PASSWORD` at build time. You can also move the key outside the
workspace and set `BRAIN_GYM_KEYSTORE_PATH`; use `BRAIN_GYM_KEY_PASSWORD` only if
the key entry has a different password.

Do not distribute the bundled development key as a production credential. Before
Play Store or wider distribution, create a proper release/upload key with a strong
secret and keep it outside source control and synced folders.

## Icon artwork

- `artwork/brain-gym-icon.svg` is the editable vector source.
- `artwork/play-store-icon-512.png` is the 512×512 store-ready export.
- `artwork/brain-gym-icon-concept.png` preserves the generated visual exploration.
- `artwork/render-icon.cjs` regenerates the PNG when Node.js and `sharp` are available.

## Scores

Stored per-device in the WebView's `localStorage`, and charted as a percentage of
each level's target rather than as a raw number — raw scores are not comparable
across levels (a 7×7 Schulte and a 4×4 are different tasks), so charting them made
a player who levelled up look like they were regressing.

Three layers protect that history:

1. `allowBackup="true"` plus `res/xml/data_extraction_rules.xml` include the
   WebView storage in Android cloud backup and device-to-device transfer.
2. The in-app **💾 Backup** screen exports the whole database as text to copy
   somewhere safe, and restores from pasted text.
3. Nothing else — there is no server, so a factory reset with no backup is final.

Scores still do not sync automatically between the phone and the desktop version;
use Backup → copy → Restore to move them.
