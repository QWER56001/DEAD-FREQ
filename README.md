# DEAD FREQUENCY

A retro-CGI biomechanical arena FPS prototype built for Godot 4.8.

## Current prototype

- First-person movement, jump and dash
- Hitscan weapon with recoil, muzzle flash and shot traces
- Resonance combo: consecutive direct hits build charge; misses break the chain
- Resonance Overdrive: full charge temporarily increases weapon fire rate and damage
- Echo / Afterimage: replays the last 2.4 seconds of movement and shots
- Echo acts as a decoy: nearby enemies prioritize it over the player while it is active
- Echo shots deal reduced damage
- Round-based incursions with a short intermission
- Enemies gain health and pressure as incursions advance
- Readable enemy health bars, player vitality bar, target-health readout and hit confirmation
- A readable hovering biomechanical sentinel with a visible health bar
- Player health, damage feedback, hit confirmation and ability recharge indicators
- Low-resolution color quantization, dithering, scanlines and restrained vignette

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Dash |
| Left mouse | Fire |
| E | Deploy Echo decoy |
| Esc | Release / capture mouse |

## Run

Open the project with Godot 4.8 and press F6/F5.

## Export targets

The project is intended to share gameplay code between Web (HTML5/WebAssembly) and desktop Linux x86_64 / Windows x86_64 exports. Export presets and verified release builds are not included yet.

## Prototype status

Experimental prototype. The current focus is on combat readability, enemy identity, and a distinct gameplay loop. The project still needs an in-engine verification pass, a second enemy archetype, sound, score presentation, and balance work.
