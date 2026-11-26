# Environment setup

## Toolchain used

| Tool | Version / path |
|---|---|
| Flutter | 3.47.2 stable (`C:\flutter-sdk\flutter`) |
| Dart | 3.13.2 |
| JDK | 17 (`C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot`) |
| Android SDK | `E:\AndroidSdk` — platforms 35 + 36, build-tools 36.0.0, platform-tools, NDK 28.2.13676358 |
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

A release APK has been built and inspected on this machine:

```text
build\app\outputs\flutter-apk\app-release.apk   26.1 MB
package ai.nutrimind.nutrimind  versionName 0.1.0  minSdk 24  targetSdk 36
```

The artifact is signed with the debug keystore, bundles the Flutter engine and
Dart AOT code for arm64 only, and is built with R8 shrinking disabled (see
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

For a store build, add a real signing config and consider re-enabling R8:

```powershell
flutter build appbundle --release --target-platform android-arm64
```
