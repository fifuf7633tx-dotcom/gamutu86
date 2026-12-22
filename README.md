# Lilelti (lilelti.nop) - offline 3D Android shooter, Godot 4.3

STATUS: written by Claude, NOT run in Godot, NOT built, NOT tested on a device. Expect to fix script errors on first run.
No license, account or secrets are needed (unlike Unity).

## Run / build
- Desktop: open this folder in Godot 4.3 (https://godotengine.org), press F5. Mouse acts as touch.
- APK on GitHub: push this folder to a repo, Actions > "Build Lilelti APK (Godot)" > Run. Download artifact "Lilelti-APK".
  It is a debug-signed APK (installable). A Play-Store release needs your own keystore.
- APK on PC: Godot > Project > Install Android Build Template not required; set Android SDK + JDK in Editor Settings, then Project > Export > Android.

## Included
6 characters + 8 weapons from All_item.zip (models/*.glb; the two real-politician models are intentionally not used).
Main menu with 3D character + animated camera, character select/unlock, inventory (characters, skins, weapons, gear), weapon collection, settings.
Modes: CS Rank 5v5 (buy phase before every round, economy, first to 5), Bot Match (team deathmatch), Practice range.
Weapon shop (preview, price, buy/equip, ammo, armor, grenade), AI bots (4 difficulties, cover, roles, hear shots), 3 maps, touch HUD, minimap,
local JSON save (user://lilelti.json), procedural sounds. Prices/rewards: economy.json.

## Known limits
- Models are static meshes (no rig): body animation is procedural (bob, fall). Muzzle/hold positions are auto-fitted.
- If a gun points backwards: Weapon Collection > FLIP DIRECTION (saved).
- No bomb objective, LODs or occlusion culling. Bangla = romanized labels. Maps are simple primitives.
- Balance, performance on 4 GB phones and touch feel are untested.
