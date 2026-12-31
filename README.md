# DEAD FREQUENCY

A retro-CGI biomechanical arena FPS prototype built for Godot 4.8.

## Current prototype

- First-person movement, jump and dash
- Resonance carbine with layered receiver, vented barrel, visible capacitor coil, recoil, muzzle flash and shot traces
- Resonance combo: consecutive direct hits build charge; misses break the chain
- Resonance Overdrive: full charge temporarily increases weapon fire rate and damage
- Echo decoy: replays the last 2.4 seconds of movement and draws nearby Sentinels away from the player
- Deflect: a short timed parry against a Sentinel's clearly telegraphed close-range strike; successful deflects briefly stagger it
- Sentinels use a hovering low-poly biomechanical silhouette with a rotating eye ring, three orbiting armor fins and an animated frontal core
- Sentinel attack telegraphs use an expanding ground ring; health bars appear briefly after taking damage
- Attack wind-ups show a ground warning ring; enemy health bars appear briefly after taking damage
- Round-based incursions with a short intermission
- Enemies gain health and pressure as incursions advance
- Styled target diagnostic panel with core integrity, target range and an incoming-attack warning
- Framed retro instrument plates unify vitality, Resonance, Echo and Deflect readouts
- Player vitality bar, Resonance meter, Echo recharge and Deflect state indicators
- Player health, damage feedback, hit confirmation and ability recharge indicators
- Low-resolution color quantization, dithering, scanlines and restrained vignette
- Subtle first-person movement bob, weapon sway, recoil and a camera-space Deflect timing ring
- Sentinel hover, orbit, wind-up, strike, hit reaction and defeat animations
- Suspended reactor gantry with rotating rings and a pulsing core, floor inlays, recessed wall panels and two-tone practical lighting

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Dash |
| Left mouse | Fire |
| E | Deploy Echo decoy |
| Right mouse / F | Timed Deflect (parry) |
| Esc | Release / capture mouse |

## Run

Open the project with Godot 4.8 and press F6/F5.

## Export targets

The project is intended to share gameplay code between Web (HTML5/WebAssembly) and desktop Linux x86_64 / Windows x86_64 exports. Export presets and verified release builds are not included yet.

## Prototype status

Experimental prototype. The current focus is on combat readability, enemy identity, and a distinct gameplay loop. The project still needs an in-engine verification pass, a second enemy archetype, sound, score presentation, and balance work.
