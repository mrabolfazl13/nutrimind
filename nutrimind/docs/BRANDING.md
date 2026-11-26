# Branding

## Mark

A cream leaf inside an almost-closed mint progress ring on a deep-teal
gradient. The leaf stands for food and natural ingredients; the open ring is
the daily energy budget. There is no text, letter or framework mark in the
icon, so the launcher surface is purely product identity.

- Deep teal `#08312C` → `#0F766E` background, mint `#6FE3C8` ring,
  cream `#F7F1E3` leaf.
- Master assets: `docs/branding/icon-1024.png`, `icon-512.png`.
- Generator: `tool/generate_icons.py` (Pillow). Re-run
  `python tool/generate_icons.py` after changing colours or geometry; it
  rewrites every Android density, adaptive foreground and splash logo.

## Android surfaces

- Legacy/round launcher icons: `mipmap-*/ic_launcher.png`,
  `ic_launcher_round.png` (48–192 px).
- Adaptive icon: `mipmap-anydpi-v26/ic_launcher.xml` with a solid brand
  background and the leaf/ring foreground; a monochrome layer feeds themed
  icons on Android 13+.
- Splash: `drawable-*/splash_logo.png` over `splash_background` for pre-12,
  and `values-v31/styles.xml` / `values-night-v31/styles.xml` for the
  Android 12+ system splash. The default framework splash and icon are gone.

## No framework branding

Nothing user-facing names Flutter, Dart, Drift or any other implementation
detail: the launcher label is `NutriMind`, the icon and splash are custom, and
the debug banner is disabled in release. The open-source licence screen still
lists dependency licences because those notices are legally required.
