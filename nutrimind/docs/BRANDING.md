# Branding

## Mark

A cream plate with a dark-teal fork and knife inside an almost-closed mint
progress ring on a deep-teal gradient. The plate and cutlery say "food logged
as meals"; the open ring is the daily energy budget. There is no text, letter
or framework mark in the icon, so the launcher surface is purely product
identity.

- Deep teal `#05201D` → `#158576` background, mint `#A6F9DE` → `#46BCA2`
  ring, cream `#FFFDF7` → `#E2D3B8` plate with a bevel rim.
- The generator renders at up to 4× the target size with multi-stop gradients,
  soft shadows, edge highlights and a small glowing progress dot, then
  downsamples with Lanczos. Keep supersampling when editing it — flat shapes
  at final resolution look crude at 48 px.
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
