# DEAD FREQUENCY

A retro-CGI biomechanical arena FPS prototype built for Godot 4.8.

## Current prototype

- First-person movement, jump and dash with a short cooldown
- Hitscan weapon with recoil, muzzle flash and visible shot traces
- Resonance combo: clean hits build charge, while missed shots break the chain
- Resonance overdrive: reaching full charge temporarily increases weapon fire rate and damage
- Afterimage: records the last 2.4 seconds of movement and shots, then replays both as a damaging echo
- Round-based enemy incursions with a short intermission
- Enemies gain health and pressure as incursions advance
- Procedurally assembled low-poly industrial arena with biomechanical growths
- Low-resolution color quantization, dithering, scanlines and restrained vignette for a retro-CGI presentation

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Dash |
| Left mouse | Fire |
| E | Activate Afterimage |
| Esc | Release / capture mouse |

## Run

Open the project with Godot 4.8 and press F6/F5.

## Export targets

The project is intended to share gameplay code between Web (HTML5/WebAssembly) and desktop Linux x86_64 / Windows x86_64 exports. Export presets and verified release builds are not included yet.

## Prototype status

This is still an experimental prototype, not a finished game. It needs an in-engine verification pass, stronger enemy variety, environmental art, sound, score presentation and balance work.
