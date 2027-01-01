# DEAD FREQUENCY

A retro-CGI biomechanical arena FPS prototype built for Godot 4.8.

## Current prototype

- First-person movement, jump and dash with procedural movement sound cues, stepped camera bob, lateral lean, landing response, mouse-look inertia and matching weapon sway
- Four handcrafted first-person weapons:
  - Resonance Carbine — fast precision fire
  - Breach Scattergun — eight-pellet close-range burst
  - Pulse Lance — heavy shot that pierces up to three hostiles
  - Gravity Maul — wide close-range impact swing that staggers and knocks back enemies; a timed post-dash strike creates a forward area impact, critically hitting a cluster while the dash phases through the crowd
- Weapon switching on keys 1–4 or mouse wheel
- Resonance combo: consecutive direct hits build charge; misses break the chain
- Resonance Overdrive: full charge temporarily increases weapon fire rate and damage
- Echo decoy replays the last 2.4 seconds of movement and draws nearby enemies away; when a hostile catches the decoy, it detonates in a short-range burst that damages and staggers nearby hostiles, rewarding a well-placed bait
- Deflect: a short timed parry against clearly telegraphed close-range attacks; a successful parry releases a short-range pulse that damages and pushes nearby hostiles
- Resonance Relays: four shootable arena pylons form a linked diamond circuit; a charged relay pulses against nearby hostiles, then passes charge to a neighboring relay to create a cascading chain; activating one during Resonance Overdrive increases pulse damage and radius and speeds up the chain
- Three enemy archetypes with distinct silhouettes, materials, segmented two-joint limbs and individual procedural gait animations:
  - Sentinel — balanced hovering pursuer
  - Skitter — fast, weaving six-limbed attacker
  - Bulwark — slow armored heavy with a powerful telegraphed strike
- Improved enemy navigation: obstacle probes steer around walls and cover, line-of-sight checks prevent attacks through solid geometry, and a stuck-recovery turn helps enemies escape corners
- Enemies navigate between both floors using the nearest connecting ramp; upper-floor pursuit follows the balcony perimeter instead of cutting across the open atrium
- Expanded the Reactor Bay from 44 × 44 to 60 × 60 units, extending the perimeter, upper service ring, floor markings, lighting, structural supports and enemy spawn lanes
- Procedural biomechanical surface shader with mottling, pits and vein-like fibers
- Enemy hit, attack and defeat effects with sound cues
- Round-based incursions with a short intermission and escalating pressure
- Target scan identifies hostile archetypes and shows core integrity, range and attack warning
- Retro instrument HUD with vitality, Resonance, Echo and Deflect readouts
- Enclosed two-storey Reactor Bay, 60 × 60 units, with an upper service-ring balcony, open central atrium, two broad connecting ramps, solid perimeter walls, reactor gantry, floor inlays and mixed practical lighting
- Four lower-arena Resonance Relays sit around the central ring, connected by recessed cyan floor conduits; four angled service barricades add new cover positions along the lower lanes
- Reactor Surge: a warning precedes a fast expanding shockwave across the lower arena; jump over it or escape to the upper service ring, while grounded hostiles are damaged and knocked back
- Softened retro post-processing: lower contrast and saturation, subtle color quantization, fine dithering, faint scanlines and restrained vignette; the biomechanical material shader also uses gentler vein and pore contrast
- Softer procedural sound effects with reduced noise and a low-pass filter to tame sharp high frequencies; enemy cues remain spatialized in 3D
- Quiet, beatless reactor background score layered under the machinery hum, with separate sound-effect and ambience/score volume controls
- Center-anchored responsive pause menu with a live CRT terminal shader, scan sweep, subtle grain and styled Resume/Restart/Exit controls; compact master/SFX/ambience sliders and persistent touch-control toggle
- Adaptive mobile touch layer: left virtual joystick, right-side drag camera look, jump, dash and Echo buttons, plus a pause shortcut
- Touchscreen HUD layout keeps health and status readouts clear of the virtual controls, with compact bottom-center indicators and responsive resizing
- Touch controls auto-enable on touch-capable devices and can be toggled from the pause menu; the pause shortcut remains available when the rest of the overlay is hidden

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Dash |
| Left mouse | Fire / melee swing; shoot a Resonance Relay to activate its pulses; during a dash with Gravity Maul, strike to trigger a multi-target critical impact and pass through the crowd |
| 1 / 2 / 3 / 4 or mouse wheel | Switch weapon |
| E | Deploy Echo decoy; if a hostile catches it, it detonates and damages nearby enemies |
| Right mouse / F | Timed Deflect; a successful parry releases a short-range pulse that damages and pushes nearby hostiles |
| Esc | Pause / resume |

### Touchscreen

| Gesture / control | Action |
|---|---|
| Left-side virtual stick | Move |
| Drag on the right half | Look around |
| On-screen buttons | Jump, dash, Echo, pause |

## Run

Open the project with Godot 4.8 and press F6/F5.

## Export targets

The project is intended to share gameplay code between Web (HTML5/WebAssembly) and desktop Linux x86_64 / Windows x86_64 exports. Export presets and verified release builds are not included yet.

## Prototype status

Experimental prototype. Combat now has four weapon roles and three enemy archetypes. The next important pass is in-engine verification, balance, sound tuning, performance profiling and additional arena content.
