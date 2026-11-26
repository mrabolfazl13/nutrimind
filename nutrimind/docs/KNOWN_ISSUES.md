# Known issues and technical debt

## Release blockers

1. **R8 shrinking is disabled for release.** AGP 9 + the current
   `shared_preferences_android` release reports a missing
   `SharedPreferencesPlugin` class during `minifyReleaseWithR8`;
   `isMinifyEnabled`/`isShrinkResources` are false so the release APK builds.
   Re-enable once the plugin/AGP combination is updated.
2. **The APK ships Flutter/Dart code for arm64 only.** It was built with
   `--target-platform android-arm64` because the x86_64 engine artifact
   download times out on this network. Add the other ABIs on a better
   connection for an emulator/x86 build.
3. **The store bundle (AAB) has not been produced yet.** The command is
   wired and documented in `docs/SETUP.md`. It needs NDK `28.2.13676358`
   because the transitive `jni` plugin builds native code with CMake; the local
   SDK currently has no NDK (a disk cleanup removed it, and the ~750 MB
   re-download was skipped). Platforms 35/36, build-tools and platform-tools
   are installed again. Install the NDK, then run
   `flutter build appbundle --release --target-platform android-arm64`.

## Product gaps

4. **Food coverage: 138 / 1000.** Deliberate: no fabricated values. See
   `docs/DATA_CURATION.md`.
5. **No barcode camera scan.** Manual barcode lookup exists in the repository
   layer but no scanner UI/plugin is wired.
6. **Reminder toggles have no scheduler.** Preferences persist, but no local
   notifications are scheduled; the Settings UI does not claim otherwise.
7. **Restore reads the newest local backup only.** There is no file picker, so
   importing an externally stored backup is not possible from the UI yet.
8. **External AI is untested end-to-end.** The adapter and consent flow are
   implemented and code-reviewed, but without a user key and network the
   response parsing has not been exercised in this environment.

## UX / polish

9. App icon and splash are Flutter defaults; no store assets.
10. Charts were verified in widget tests and by review, not on a physical
    device at multiple densities.
11. Large font scale and TalkBack labels were not audited. Semantic labels
    exist on primary actions only.
12. Onboarding does not allow editing allergies/restrictions as chips yet
    (they are stored but always empty from UI).
13. No streak calculation yet; coach context passes `streakDays: 0`.

## Data model notes

14. Deleting a custom food cascades to its diary entries (by design). The food
    detail sheet shows a confirmation dialog before deleting; the action is
    irreversible.
15. Weight/waist values are stored as entered; unit conversion is display-only
    (metric today).
16. Release signing material (`E:\keys\nutrimind-release.jks` and
    `android/key.properties`) is local and gitignored. Losing it prevents
    updates to an already installed app; back it up securely.
