# DEAD FREQUENCY

A retro-CGI biomechanical arena FPS prototype built for Godot 4.8.

## Current prototype

- First-person movement, jump and dash
- Three handcrafted procedural weapons: Resonance Carbine (fast precision fire), Breach Scattergun (eight-pellet close-range burst), and Pulse Lance (heavy piercing shot); each has a distinct low-poly model and firing profile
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
- Low-resolution color quantization, restrained dithering, subtle scanlines and a softer vignette for clearer dark-area readability
- Subtle first-person movement bob, weapon sway, recoil and a camera-space Deflect timing ring
- Sentinel hover, orbit, wind-up, strike, hit reaction and defeat animations
- Enclosed Reactor Bay with solid perimeter collision walls, suspended reactor gantry, rotating rings, floor inlays, recessed wall panels, layered warm/cool practical lighting and brighter neutral fill lights

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Dash |
| Left mouse | Fire |
| 1 / 2 / 3 or mouse wheel | Switch weapon |
| E | Deploy Echo decoy |
| Right mouse / F | Timed Deflect (parry) |
| Esc | Release / capture mouse |

## Run

Open the project with Godot 4.8 and press F6/F5.

## Export targets

The project is intended to share gameplay code between Web (HTML5/WebAssembly) and desktop Linux x86_64 / Windows x86_64 exports. Export presets and verified release builds are not included yet.

## Prototype status

Experimental prototype. The current focus is on combat readability, distinct weapon roles, enemy identity, and a stronger visual language. The project still needs an in-engine verification pass, a second enemy archetype, sound, score presentation, and balance work.
