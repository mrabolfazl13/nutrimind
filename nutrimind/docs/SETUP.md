# Environment setup

## Toolchain used

| Tool | Version / path |
|---|---|
| Flutter | 3.47.2 stable (`C:\flutter-sdk\flutter`) |
| Dart | 3.13.2 |
| JDK | 17 (`C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot`) |
| Android SDK | `E:\AndroidSdk` — platforms 35 + 36, build-tools 36.0.0, platform-tools, NDK 28.2.13676358 (this machine later lost the platform/NDK folders to a disk-space cleanup; reinstall them before rebuilding) |
| Gradle user home | `E:\gradle-home` (includes the mirror init script) |
| Pub cache | `E:\pub-cache` |

## Environment traps on this workstation

1. The user environment contains `PUB_CACHE=G:\.pub-cache`,
   `ANDROID_HOME=G:\SDK` and `ANDROID_USER_HOME=G:\.android`; `G:` does not
   exist. Flutter fails with `Creation failed, path = 'G:\' (OS Error: The
   system cannot find the path specified, errno = 3)`. Override them per shell:

```powershell
$env:PUB_CACHE='E:\pub-cache'
$env:ANDROID_HOME='E:\AndroidSdk'
$env:ANDROID_SDK_ROOT='E:\AndroidSdk'
$env:ANDROID_USER_HOME='C:\Users\Alex\.android'
$env:JAVA_HOME='C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot'
$env:GRADLE_USER_HOME='E:\gradle-home'
```

2. `pub.dev` returned HTTP 403 from this network, so the Chinese mirrors are
   used for dependency resolution:

```powershell
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
```

## Commands

```powershell
$env:PUB_CACHE='E:\pub-cache'
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
cd nutrimind
flutter pub get
flutter analyze
flutter test
flutter run
```

## Android SDK installation (no Android Studio)

`dl.google.com` is unreachable from this network (all repository XML and
archive URLs fail), so the SDK was installed manually:

- Command-line tools, platform-tools, `platforms;android-36`,
  `platforms;android-35` and `build-tools;36.0.0` were downloaded from
  `https://mirrors.cloud.tencent.com/AndroidSDK/` and extracted into
  `E:\AndroidSdk`.
- `E:\AndroidSdk\licenses\android-sdk-license` contains the standard license
  hashes, so `flutter doctor` reports all licenses accepted.
- NDK 28.2.13676358 was extracted from the same mirror to
  `E:\AndroidSdk\ndk\28.2.13676358`; the Flutter Gradle plugin pins that NDK
  version, and without it the build tries to download the NDK from Google.
- `android/local.properties` pins `sdk.dir=E:\AndroidSdk` and
  `flutter.sdk=C:\flutter-sdk\flutter`.

## Gradle mirrors

Google Maven is also blocked, so `E:\gradle-home\init.gradle` adds Aliyun
mirrors for the root build only (`gradle.parent == null`). The Flutter Gradle
plugin's included build rejects project-level repositories, which is why the
script is scoped this way. If the init script is lost, builds fail while
resolving `com.android.tools.build:gradle` or AndroidX artifacts.

## Android build status

A release APK was built and inspected on this machine before the food
database expansion. Current signed builds come from CI (release `v0.1.0`,
APK 28.2 MB / AAB 27.1 MB). The older local artifact was:

```text
build\app\outputs\flutter-apk\app-release.apk   26.1 MB
package ai.nutrimind.nutrimind  versionName 0.1.0  minSdk 24  targetSdk 36
```

The artifact is signed with the local **release** key (verified with
`apksigner verify --print-certs`: `CN=NutriMind`,
SHA-256 `19f4…f570`), bundles the Flutter engine and Dart AOT code for arm64
only, and is built with R8 shrinking disabled (see
`docs/KNOWN_ISSUES.md`).

Build command:

```powershell
$env:ANDROID_HOME='E:\AndroidSdk'
$env:ANDROID_SDK_ROOT='E:\AndroidSdk'
$env:ANDROID_USER_HOME='C:\Users\Alex\.android'
$env:JAVA_HOME='C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot'
$env:PUB_CACHE='E:\pub-cache'
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$env:GRADLE_USER_HOME='E:\gradle-home'

cd nutrimind
flutter build apk --release --target-platform android-arm64
```

Notes:

- `--target-platform android-arm64` avoids downloading the x86_64 engine
  jar, whose mirror download times out on this network.
- `android/gradle.properties` sets `kotlin.incremental=false`: Kotlin's
  incremental caches cannot store project-relative paths when the pub cache
  is on a different Windows drive, and the compiler otherwise crashes while
  closing its caches.
- Debug APK builds additionally need the debug engine artifacts
  (`flutter precache --android`); the release build uses the release
  artifacts that were already cached.

## Release signing

`android/app/build.gradle.kts` reads `android/key.properties` when it exists:

```properties
storePassword=…
keyPassword=…
keyAlias=nutrimind
storeFile=E:/keys/nutrimind-release.jks
```

`key.properties` is gitignored. The keystore used on this machine is
`E:\keys\nutrimind-release.jks` (alias `nutrimind`, RSA 4096, validity
10000 days); **back it up** — losing it prevents updates to an installed app.
Without `key.properties` the release build falls back to the debug keystore so
a fresh clone still builds.

For a store bundle:

```powershell
flutter build appbundle --release --target-platform android-arm64
# → build\app\outputs\bundle\release\app-release.aab
```

This command is configured but has not completed on this machine. The bundle
needs NDK `28.2.13676358` because the transitive `jni` plugin compiles native
code; a disk cleanup removed the NDK, and reinstalling it (~750 MB) was
skipped. Platform 36 and build-tools are installed again, so after restoring
the NDK the command above should produce the bundle.

## CI/CD (GitHub Actions)

`.github/workflows/android-release.yml` at the repository root builds Android
on every push to `main` and publishes a GitHub release for `v*` tags (or a
manual run with the `release` input enabled).

Pipeline: checkout → JDK 17 → Android SDK + NDK `28.2.13676358` → Flutter
`3.47.2` → `flutter pub get` → `flutter analyze --no-pub` →
`flutter test --no-pub` → signed APK + AAB (`android-arm64`) → signed Cafe
Bazaar APK (`android-arm,android-arm64`) → artifact upload → GitHub release
with generated notes.

The workflow restores the release keystore from repository secrets:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | base64 of `nutrimind-release.jks` |
| `ANDROID_KEY_ALIAS` | `nutrimind` |
| `ANDROID_STORE_PASSWORD` | keystore password |
| `ANDROID_KEY_PASSWORD` | key password |

If the secrets are missing, the build still succeeds but is debug-signed and
the workflow prints a warning; it is not store-ready in that case. Never
commit `android/key.properties` or the `.jks` file.

## Cafe Bazaar build

Each CI run attaches a separate upload-ready APK for Cafe Bazaar:

- `NutriMind-<version>-cafe-bazaar.apk` — one universal APK carrying both
  `armeabi-v7a` and `arm64-v8a`, signed with the same release keystore.
  Bazaar has many 32-bit devices in circulation, so the arm64-only APK used by
  the in-app updater is not enough on its own.
- `NutriMind-store-icon-512.png` — the 512×512 store icon from
  `docs/branding/store-icon-512.png`.

The `-arm64.apk` asset name must stay intact: the in-app updater looks for a
release asset ending in `-arm64.apk`, so the Cafe Bazaar build deliberately
uses its own name and is never picked up as an update.

To build it locally:

```bash
flutter build apk --release --target-platform android-arm,android-arm64
```

## In-app updates

Android builds read the installed version name through a small platform
channel (`ai.nutrimind.nutrimind/updater`), then compare it with the latest
public GitHub release (`mrabolfazl13/nutrimind`). Settings → «به‌روزرسانی
برنامه» runs a manual check; the first Android screen also checks silently at
most once every 24 hours while the preference is enabled.

The download is verified against the release asset's SHA-256 digest and handed
to the system installer through a `FileProvider`. This needs:

- a published release with an asset ending in `-arm64.apk`;
- the `REQUEST_INSTALL_PACKAGES` permission (already in the manifest);
- the user allowing installs from NutriMind in Android's unknown-sources
  setting, which the update sheet links to when needed.

To test the flow, bump `version:` in `pubspec.yaml`, tag `vX.Y.Z`, wait for the
release, then open Settings → «به‌روزرسانی برنامه» on a device running the old
build. The release body becomes the in-app changelog.

## Reinstalling wiped SDK components

The SDK is only needed for Android builds. On this network use the Tencent
mirror (Google is blocked):

```text
https://mirrors.cloud.tencent.com/AndroidSDK/platform-36_r02.zip
https://mirrors.cloud.tencent.com/AndroidSDK/build-tools_r36-windows.zip   # may be absent; r34 works for apksigner/aapt
https://mirrors.cloud.tencent.com/AndroidSDK/android-ndk-r28c-windows.zip
```

Extract each into `E:\AndroidSdk\platforms\android-36`,
`E:\AndroidSdk\build-tools\36.0.0` and
`E:\AndroidSdk\ndk\28.2.13676358` respectively. The NDK zip is ~750 MB; free
disk first.
