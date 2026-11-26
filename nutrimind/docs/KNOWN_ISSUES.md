# Known issues and technical debt

## Release blockers

1. **Release signing not configured.** `android/app/build.gradle.kts` still
   uses the debug keystore, so the produced APK is installable for testing but
   not suitable for a store listing.
2. **R8 shrinking is disabled for release.** AGP 9 + the current
   `shared_preferences_android` release reports a missing
   `SharedPreferencesPlugin` class during `minifyReleaseWithR8`;
   `isMinifyEnabled`/`isShrinkResources` are false so the release APK builds.
   Re-enable once the plugin/AGP combination is updated.
3. **The APK ships Flutter/Dart code for arm64 only.** It was built with
   `--target-platform android-arm64` because the x86_64 engine artifact
   download times out on this network. Add the other ABIs on a better
   connection for an emulator/x86 build.

## Product gaps

4. **Food coverage: 138 / 1000.** Deliberate: no fabricated values. See
   `docs/DATA_CURATION.md`.
5. **No barcode camera scan.** Manual barcode lookup exists in the repository
   layer but no scanner UI/plugin is wired.
6. **Reminder toggles have no scheduler.** Preferences persist, but no local
   notifications are scheduled; the Settings UI does not claim otherwise.
7. **Restore reads the newest local backup only.** There is no file picker, so
   importing an externally stored backup is not possible from the UI yet.
8. **No CSV export.** JSON backup only.
9. **External AI is untested end-to-end.** The adapter and consent flow are
   implemented and code-reviewed, but without a user key and network the
   response parsing has not been exercised in this environment.

## UX / polish

10. App icon and splash are Flutter defaults; no store assets.
11. Charts were verified in widget tests and by review, not on a physical
    device at multiple densities.
12. Large font scale and TalkBack labels were not audited. Semantic labels
    exist on primary actions only.
13. Onboarding does not allow editing allergies/restrictions as chips yet
    (they are stored but always empty from UI).
14. No streak calculation yet; coach context passes `streakDays: 0`.

## Data model notes

15. Deleting a custom food cascades to its diary entries (by design, but
    irreversible). The confirm dialog for deletion is not implemented in the
    food UI because custom-food creation UI is not exposed yet.
16. Weight/waist values are stored as entered; unit conversion is display-only
    (metric today).
