# Licences of the template's assets

Every asset in `assets/` but the character's models is made by this template's own tools and is dedicated to the public domain (CC0 1.0):

- `assets/models/*.glb` but `player.glb`, `fp_arms.glb` and `pistol.glb` — written by `tool/make_models.dart`: boxes, spheres and cylinders made in code.
- `assets/scenes/` — written by `tool/make_level.dart`.
- `assets/audio/` — synthesised by `tool/make_sounds.dart`.
- `assets/input/game.input.json` — the controls, made for this template.
- `assets/materials/enemy_charcoal.material.json`, `enemy_coral.material.json` — the sparring dummies' colours, from the third-person template.

`assets/models/player.glb` is the engine's default character (Adobe Mixamo's X Bot and Mixamo animations, reshaped, coloured in the Just Game Engine palette and prepared in Blender by `Assets/jge_default/_tools/build_base.ps1` and `build_player.ps1`). Here it is the player's own body (walking, running, falling) and the sparring dummies (their guard, a flinch, a fall).

`assets/models/fp_arms.glb` is its arms and hands, cut from it in Blender by `Assets/jge_default/_tools/fp_arms.py`, with the origin at the eyes and twenty first-person clips posed there by a two-bone IK from hand-made keys (no motion capture): `fists_idle`, `fists_draw`, `fists_holster`, `fists_sprint`, `punch_left`, `punch_right`, `interact`, `carry`, `carry_start`, `throw`, `mantle`, `ladder`, `pistol_idle`, `pistol_aim`, `pistol_fire`, `pistol_aim_fire`, `pistol_reload`, `pistol_draw`, `pistol_holster`, `pistol_sprint`. The sample pistol rides a bone of its own (`Pistol`, under `Hand.R`); `pistol.glb` is the same pistol alone, for the one lying on the table. The pistol is made of boxes in that script (CC0).

Mixamo characters and animations are used under Adobe's Mixamo terms: royalty-free in projects such as games, but not to be redistributed on their own. `player.glb` and `fp_arms.glb` are not covered by the CC0 dedication above.

The packages the game uses carry their own licences; `just_jolt` includes Jolt Physics and joltc (both MIT).
