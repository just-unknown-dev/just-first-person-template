# Licences of the template's assets

Every asset in `assets/` but the character's models is made by this template's own tools and is dedicated to the public domain (CC0 1.0):

- `assets/models/*.glb` but `player.glb` and `fp_arms.glb` and the five things the hands hold (below) — written by `tool/make_models.dart`: boxes, spheres and cylinders made in code.
- `assets/scenes/` — written by `tool/make_level.dart`.
- `assets/audio/` — synthesised by `tool/make_sounds.dart`.
- `assets/particles/` — the engine editor's own muzzle flash and explosion, written by `tool/make_effects.dart`.
- `assets/input/game.input.json` — the controls, made for this template.
- `assets/materials/enemy_charcoal.material.json`, `enemy_coral.material.json` — the sparring dummies' colours, from the third-person template.

`assets/models/player.glb` is the engine's default character (Adobe Mixamo's X Bot and Mixamo animations, reshaped, coloured in the Just Game Engine palette and prepared in Blender by `Assets/jge_default/_tools/build_base.ps1` and `build_player.ps1`). Here it is the player's own body (walking, running, falling) and the sparring dummies (their guard, a flinch, a fall).

`assets/models/fp_arms.glb` is its arms and hands, cut from it in Blender by `Assets/jge_default/_tools/fp_arms.py`, with the origin at the eyes and 74 first-person clips of our own, keyed by hand in `fp_moves.py` and worked out there (no motion capture):

- bare hands: `fists_idle`, `fists_walk`, `fists_draw`, `fists_holster`, `fists_sprint`, `punch_left`, `punch_right`, `interact`, `carry`, `carry_start`, `throw`, `mantle`, `ladder`
- the left hand alone: `left_press`, `left_push`, `left_grab`, `left_jab`, `left_throw`, `left_heal`
- pistol: `pistol_idle`, `pistol_walk`, `pistol_fidget`, `pistol_aim`, `pistol_fire`, `pistol_aim_fire`, `pistol_draw`, `pistol_holster`, `pistol_ready`, `pistol_sprint`, `pistol_reload`, `pistol_reload_empty`, `pistol_check`, `pistol_inspect`, `pistol_clear`
- rifle: `rifle_idle`, `rifle_walk`, `rifle_fidget`, `rifle_aim`, `rifle_fire`, `rifle_aim_fire`, `rifle_draw`, `rifle_holster`, `rifle_ready`, `rifle_sprint`, `rifle_reload`, `rifle_reload_empty`, `rifle_check`, `rifle_inspect`, `rifle_mode`, `rifle_clear_rack`, `rifle_clear_tap`, `rifle_strike_front`, `rifle_strike_right`, `rifle_strike_left`, `rifle_suppress_on`, `rifle_suppress_off`, `rifle_bipod_down`, `rifle_bipod_up`
- shotgun: `shotgun_idle`, `shotgun_walk`, `shotgun_fidget`, `shotgun_aim`, `shotgun_fire`, `shotgun_aim_fire`, `shotgun_draw`, `shotgun_holster`, `shotgun_ready`, `shotgun_sprint`, `shotgun_reload_start`, `shotgun_reload_shell`, `shotgun_reload_end`, `shotgun_reload_empty`, `shotgun_inspect`, `shotgun_strike`

Two bought animation packs were studied for how such moves are timed and staged: *Tactical FPS Shooter Pack* (KINEMATION) and *Tactical FPS Animation Pack - Assault Rifle* (Infima Games). No motion, model, texture or sound of theirs is in this template.

`pistol.glb`, `rifle.glb`, `shotgun.glb`, `grenade.glb` and `syringe.glb` are what the hands hold, alone. They are shaped in `fp_guns.py`, after no real make, and are CC0.

Mixamo characters and animations are used under Adobe's Mixamo terms: royalty-free in projects such as games, but not to be redistributed on their own. `player.glb` and `fp_arms.glb` are not covered by the CC0 dedication above.

The packages the game uses carry their own licences; `just_jolt` includes Jolt Physics and joltc (both MIT).
