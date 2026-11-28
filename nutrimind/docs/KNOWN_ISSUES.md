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
3. **Local release rebuilds currently need the NDK; CI provides it.** The
   transitive `jni` plugin (via `flutter_secure_storage` 11) builds native code
   with CMake, so Gradle requires NDK `28.2.13676358`. The local SDK has no NDK
   (a disk cleanup removed it and the ~750 MB re-download was skipped per the
   user's instruction), but GitHub Actions installs it and publishes a signed
   arm64 APK + AAB on every `v*` tag — see the `v0.1.0` release. The old file
   in `E:\deliverables` predates both the branding and the food expansion;
   download the current APK from the GitHub release instead.

## Product gaps

4. **Extended food data is CC BY-NC-SA 4.0.** 10,873 records come from the
   Fig Fit Persian food database. Attribution is required, the adapted
   database must stay share-alike, and **commercial distribution needs the
   publisher's permission**. The curated 457-record tier is original. See
   `docs/DATA_CURATION.md`.
5. **First launch seeds ~11k foods / ~35k portions synchronously before the
   first frame.** Batched in one transaction, but on slow devices the native
   splash may remain visible for a few seconds; move seeding behind a progress
   screen if cold-start time becomes a problem.
6. **No barcode camera scan.** Manual barcode lookup exists in the repository
   layer but no scanner UI/plugin is wired.
7. **Reminder toggles have no scheduler.** Preferences persist, but no local
   notifications are scheduled; the Settings UI does not claim otherwise.
8. **Restore reads the newest local backup only.** There is no file picker, so
   importing an externally stored backup is not possible from the UI yet.
9. **External AI is untested end-to-end.** The adapter and consent flow are
   implemented and code-reviewed, but without a user key and network the
   response parsing has not been exercised in this environment.

## UX / polish

10. **In-app updates are Android-only and arm64-only.** The checker reads the
    public GitHub release feed, so a release must exist before it can offer an
    update, and the downloaded asset is the arm64 APK. Installing it requires
    the user to allow "install unknown apps" for NutriMind (the flow links to
    that setting). Google Play restricts `REQUEST_INSTALL_PACKAGES`, so this
    self-update path is intended for direct/Bazaar distribution, not Play.
    Downloads are full APKs (~27 MB), not deltas.
11. Charts were verified in widget tests and by review, not on a physical
    device at multiple densities.
12. Large font scale and TalkBack labels were not audited. Semantic labels
    exist on primary actions only.
13. Onboarding does not allow editing allergies/restrictions as chips yet
    (they are stored but always empty from UI).
14. No streak calculation yet; coach context passes `streakDays: 0`.

## Data model notes

15. Deleting a custom food cascades to its diary entries (by design). The food
    detail sheet shows a confirmation dialog before deleting; the action is
    irreversible.
16. Weight/waist values are stored as entered; unit conversion is display-only
    (metric today).
17. Release signing material (`E:\keys\nutrimind-release.jks` and
    `android/key.properties`) is local and gitignored. Losing it prevents
    updates to an already installed app; back it up securely.
