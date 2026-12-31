# DEAD FREQUENCY

A retro-CGI biomechanical arena FPS prototype built for Godot 4.8.

## Current prototype

- First-person movement, jump and dash with procedural movement sound cues
- Four handcrafted first-person weapons:
  - Resonance Carbine — fast precision fire
  - Breach Scattergun — eight-pellet close-range burst
  - Pulse Lance — heavy shot that pierces up to three hostiles
  - Gravity Maul — wide close-range impact swing that staggers and knocks back enemies
- Weapon switching on keys 1–4 or mouse wheel
- Resonance combo: consecutive direct hits build charge; misses break the chain
- Resonance Overdrive: full charge temporarily increases weapon fire rate and damage
- Echo decoy replays the last 2.4 seconds of movement and draws nearby enemies away
- Deflect: a short timed parry against clearly telegraphed close-range attacks
- Three enemy archetypes with distinct silhouettes, materials and behavior:
  - Sentinel — balanced hovering pursuer
  - Skitter — fast, weaving six-limbed attacker
  - Bulwark — slow armored heavy with a powerful telegraphed strike
- Procedural biomechanical surface shader with mottling, pits and vein-like fibers
- Enemy hit, attack and defeat effects with sound cues
- Round-based incursions with a short intermission and escalating pressure
- Target scan identifies hostile archetypes and shows core integrity, range and attack warning
- Retro instrument HUD with vitality, Resonance, Echo and Deflect readouts
- Brighter enclosed Reactor Bay, now 44 × 44 units, with solid perimeter walls, reactor gantry, floor inlays, recessed wall panels and mixed practical lighting
- Retro post-processing: low-resolution color quantization, dithering, scanlines and restrained vignette
- Procedural weapon, dash, Echo, deflect, impact and reactor ambience audio; enemy warning and defeat sounds are spatialized in 3D
- Pause menu with Resume, Restart, Exit and master-volume slider

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Dash |
| Left mouse | Fire / melee swing |
| 1 / 2 / 3 / 4 or mouse wheel | Switch weapon |
| E | Deploy Echo decoy |
| Right mouse / F | Timed Deflect |
| Esc | Pause / resume |

## Run

Open the project with Godot 4.8 and press F6/F5.

## Export targets

The project is intended to share gameplay code between Web (HTML5/WebAssembly) and desktop Linux x86_64 / Windows x86_64 exports. Export presets and verified release builds are not included yet.

## Prototype status

Experimental prototype. Combat now has four weapon roles and three enemy archetypes. The next important pass is in-engine verification, balance, sound tuning, performance profiling and additional arena content.
