# Sea / Salt — production game blueprint

This document is the design contract for the code in `src/`. It describes a complete open-ocean survival game, while keeping the distinction between **implemented starter systems** and **content/services that still require production assets or place-specific data** explicit.

## 1. Pillars

1. **The sea is a physical workplace.** A hull has mass, freeboard, loading, leaks and a waterline. A fish has weight and can be cleaned, cut, dried, smoked or seared. Nothing important is an instant click-to-win interaction.
2. **Home is a decision, not a menu.** A player can remain on a stilted reef base, convert a skiff into a travelling home, or moor the boat to the base and move between both without loading screens.
3. **Preparation beats reflex spam.** Fuel, rope, planks, bait, oxygen, lantern oil and weather matter before a voyage. The player reads the water, sky, compass and hull rather than following a quest marker.
4. **Risk is opt-in and legible.** Starter reefs are PvE/building spaces. Deep wreck fields have richer salvage and predator pressure. Peaceful solo and peaceful multiplayer crews are valid ways to play.
5. **Grounded presentation, not toy proportions.** Custom R15 rigs, weathered clothing, PBR meshes, spatial sound and physical props carry the fiction. Classic studs, plastic primary colours, floating RPG panels and blocky silhouettes are out of the language.

The working title **Sea / Salt** is only an internal label; rename it in the place and UI without changing the module boundaries.

## Implemented first-playable world (starter)

The server bootstrap now builds the first playable slice from Roblox primitives before players need any authored content. It creates the required `2048 x 70 x 2048` water volume, a weathered stilt pier with a safe spawn, a welded playable fishing boat with a `VehicleSeat`, a patrolling shark outside the pier, and a starter fishing rod plus cooked fish for each joining player. The exact construction contract is in [PROCEDURAL_WORLD.md](PROCEDURAL_WORLD.md).

This is a first-playable slice, not the full content production pass. The fishing rod is a physical starter tool with a minimal self-contained cast/wait/reel loop; the full charge-and-cast tension minigame, cleaning/cooking chain, production meshes, animations, persistence and crew services remain production work. The important rule is that the published place must contain a world on join without a Studio-authored asset dependency.

## 2. Core loop and the first 15 minutes

### Before spawn

The main menu has three large choices, not a tutorial wall:

- **Solo:** creates a private server, a personal seed and a threat/storm intensity slider. The slider changes weather exposure, not player health or loot quality.
- **Co-op / Open Ocean:** joins a shared persistent ocean. A player can create a crew, invite friends, or sail alone among other crews. Crew permissions are explicit: `Owner`, `Builder`, `Pilot`, `Guest`.
- **Contested waters:** an optional rule set enabled by the server owner. It adds deep-zone boarding/defence events; it does not enable free-for-all PvP in starter reefs or solo.

The menu shows a small chart with three readable regions: sheltered reef, fishing shelf, and deep wreck field. A one-line mode description is enough; controls are taught at the moment of use.

### 0–2 minutes: the skiff and the first line

The player wakes under the pier shelter beside a rough timber fishing boat. The skiff's bow line is visibly tied to a barnacle-crusted piling. A rain catcher ticks into a wooden bucket. There is no modal tutorial.

Contextual prompts appear only when the relevant object is in reach:

- `Hold E — untie mooring`
- `Hold W — scull / lower sail`
- `E — cast line`
- `X — stop eating`

The first fishing interaction uses a physical rod, a charge-and-cast arc and a bobber that follows the shared wave field. A nearby fish silhouette approaches the bait. The player holds the reel direction against a moving tension marker; releasing at the wrong time increases line stress. The first catch is deliberately small and close, so the mechanic is learned without a text panel.

### 2–6 minutes: process and eat

The caught fish is a physical object with species, length and weight. At the cutting board, the player holds the knife and makes two short slicing strokes. The fish becomes fillets; the carcass can be returned to the water as chum, which is a real threat source. A fillet placed in a skillet changes through raw, seared and burnt states with steam, smoke and spatial sizzle.

Equipping cooked fish and clicking presents the fish in the hand. The R15 arm rises, the head turns slightly, and four bite stages play. Nutrition is added over the digestion period, not at the click. Walking slows to 7 studs/s; sitting at a tagged bench improves digestion and health recovery. Pressing X or unequipping stops the sequence and leaves the remaining bites in the tool.

### 6–10 minutes: a home with a purpose

The player gathers driftwood, rope and scrap from the shoreline and nearby shallow wreck. The build ghost snaps to a 12-stud foundation grid. The server validates permission, reach, resources, support and overlap. A foundation, two stilts and a rain catcher are enough to make a useful shelter; the player does not need to construct a whole base to progress.

A storage crate at the pier accepts fish, scrap and planks. Offloading physical cargo updates the authoritative inventory. The boat's draft visibly changes when cargo and armour are added.

### 10–15 minutes: the first weather decision

The sky darkens and the wind shifts. A distant squall produces rain, fog and a rising sea state. The player can:

- return to the pier and tie the boat with a physical rope;
- lower the lantern, close the cabin shutters and wait;
- run for the fishing shelf while the engine is loud and predators are more likely to investigate; or
- use the storm to reach a shallow wreck that is exposed by the swell.

A rogue wave produces a hull-impact event, not a random damage popup. A poorly loaded boat heels, water enters a compartment, the waterline rises and the bilge alarm becomes audible. The player bails with a bucket, patches the named compartment with planks, or switches on an electric pump if fuel remains. The first session ends with a choice: reinforce the skiff, improve the base, or both.

### First-session completion signal

After 15 minutes the player has caught, processed and eaten food; placed at least one useful structure; moored or anchored a boat; and responded to one weather/leak event. No experience bar is required. The next goal is visible in the world: a deeper chart mark, an empty reinforced hull plate, or a wreck mast above the water.

## 3. Modes, persistence and crews

### Solo

`GamePrivateServerId` is treated as a private instance. The server owns the seed, weather intensity and save key. There are no other crews and no contested boarding director. A solo reset may clear predators but must not silently reset the player's base or boat.

### Co-op / Open Ocean

A crew has a persistent `CrewId`, an owner and a permission set. Build and boat interactions resolve the crew through the server; a client cannot pass an owner ID or a plot CFrame as proof of permission. Shared base permissions and co-piloting are separate capabilities:

- `Builder` may place/remove on the crew plot and use the repair bench.
- `Pilot` may request throttle/steering and lamp controls on a crew boat.
- `Guest` may fish, cook and carry cargo but cannot alter the structure.
- Only the owner can change permissions or designate a new home pier.

A recommended persistence record is versioned and stored per crew/base and per boat:

```text
SaveV2 {
  schemaVersion = 2,
  crewId = "…",
  plot = { modules = [{ kind, grid, yaw, durability }], inventory = … },
  boats = [{ boatId, specId, upgrades, compartments, position, mooredTo }],
  world = { seed, day, stormIntensity, wreckStates },
}
```

Use a session lock or optimistic revision before writing a shared record. Never save every physics tick. Save meaningful changes (placement, upgrade, cargo transfer, mooring, compartment repair) and a throttled position checkpoint. Solo saves can use the same schema with an empty crew.

### Safe and contested zones

Safe zones are server-defined circles or AABBs with a chart-readable boundary. They suppress predator spawning and PvP, not weather or ordinary hull damage. Contested deep zones add salvage value and scripted encounters. A crew can place a beacon flare to call a defence event; it is a consented risk, not an automatic attack on nearby players.

## 4. Living on the ocean

### Static sea base

The foundation is a 12-stud snapped module. Stilts ray-test to terrain or existing structure; pontoons use the same shared wave height as boats but have a much larger waterplane area and are not player-driven. Supported modules include:

- foundation and cross-braced stilt;
- enclosed cabin wall, roof, door and fogged porthole;
- rain catcher, drying rack, storage crate, repair bench, cutting board and stove;
- mooring pier, fuel generator, bilge manifold and lantern rig;
- physical mooring cleats and a chart table with a compass.

Structural rules are intentionally simple enough to read: a wall needs a foundation or another wall beneath it, a stilt needs a valid seabed/reef contact, and a floating pontoon cannot support an arbitrary tower without cross-bracing. Durability is per module, not a single base HP bar. A smashed plank creates a local leak or opening that can be patched.

### Mobile home

The starter skiff is upgraded by replacing/adding authored hull modules and changing the server `BoatDefinition`:

- riveted steel plates add mass, reduce leak rate and increase draft;
- a reinforced ramming bow changes the collision mesh and impact response;
- a bilge pump consumes fuel and removes water per second;
- deck lockers add physical cargo capacity and move the centre of mass;
- sail/outboard upgrades change thrust and noise emission;
- a harpoon turret and lantern rig occupy hardpoints and add topweight;
- a cabin/galley adds comfort, a stove and shelter but reduces deck clearance.

The boat's physical `AssemblyMass`, sample areas and compartment capacities must be measured from the final welded model. `BoatSpecs.skiff` is a calibration starting point, not a universal conversion between Roblox mass and kilograms. Higher armour should visibly increase draft and reduce acceleration/top speed; it must not be a stat card alone.

### Hybrid docking

A pier has an `Attachment` at its cleat and the boat has a matching `Attachment`. After a server proximity and permission check, create a `RopeConstraint` between them with a finite length and low restitution. Keep both bodies unanchored and let the solver hold the boat. A visual hemp-rope mesh or `Beam` follows the same attachments. Untying removes only the server-created constraint; it never teleports the boat.

The base and boat share the same wave clock, so a moored hull rises beside the pier without a separate visual-only swell. Cargo transfer is a short physical carry interaction: pick up a crate, walk to the boat locker, lower it, and update the server inventory after the handoff completes.

## 5. Fishing, processing and cooking

### Active fishing

The rod is a tool with a physical `Handle`, a skinned/Bone rod-tip and a line rendered as a camera-facing `Beam` or rope mesh. Server-owned fishing state contains bobber position, bait, tension, species and a monotonic cast ID.

1. **Charge and cast:** hold to draw the rod, move the mouse to choose a direction, release to apply an impulse to the bobber. Clamp the impulse and validate the player's equipped rod and reach.
2. **Wave-synced float:** the bobber samples `WaveField:heightAt` every fixed step and uses a damped spring toward the surface. Its line tension is based on the distance between rod tip and bobber.
3. **Fish approach:** server-selected fish silhouettes move along a baited approach path. The client sees silhouettes and wake particles; bite timing and species are server decisions.
4. **Reel:** the player holds a direction and manages a moving tension marker. Pulling with the fish increases tension; easing allows it to fall. Reaching the maximum for too long snaps the line; reaching the minimum lets the fish escape.
5. **Landing:** the fish becomes a physical `Model` with `Species`, `Weight`, `Length` and `Freshness` attributes. It can be carried, stored, cleaned or released.

A hand-thrown harpoon uses the same server projectile validation, with a line/tether and a bleed/chum event on a hit. Pier gill-nets and crab traps are placed structures with a server catch timer, bait consumption and a physical catch model when retrieved. They supplement active fishing; they do not replace it with an idle clicker loop.

### Cleaning and cooking

A cutting board exposes a short three-state sequence: `Raw` → `Fillet` → `Carcass`. The knife animation is an authored `Motor6D`/animation track; server validation checks the board, tool and fish state at the end of the stroke. Fillets retain weight and species.

The stove/campfire has fuel, heat and doneness. The server advances doneness only while the pan is on a lit heat source. At the authored thresholds, the client swaps the fillet mesh or tint and enables steam/smoke. Burnt food has reduced nutrition and can create a smoke cloud. Drying racks and smokers use slower, fuel-dependent state machines with visible hanging meshes.

## 6. Eating and comfort

The server `EatingService` owns the session. It validates that a real equipped food tool belongs to the player, uses a server-side `BitesRemaining` value, checks the configured bite interval, and saves the remainder on interruption. `SurvivalService.applyNutrition` receives only the small amount digested during the current update.

The client `EatingController` uses R15 `Motor6D` poses for the right shoulder, wrist and neck. It pauses and restores the existing animator tracks, supports optional `Bite1`…`BiteN` meshes and a `FoodVisual` whose length shrinks, and plays authored `Chew`, `Swallow`, `CrumbsEmitter` and `SteamEmitter` children when present. The starter `CookedFish` includes a visible `FoodVisual` and built-in particle steam/crumb emitters, so the shrinking-fish and steam presentation works without external assets. For a production character, replace or layer this procedural fallback with an authored eat animation; keep the server cadence authoritative.

A tagged `Seat` or `VehicleSeat` has `SeaComfort = 1`. Sitting at the cabin bench reduces walking speed to zero, increases digestion rate and applies the configured comfort health multiplier. Standing or walking does not cancel nutrition already digested.

## 7. Weather, threats and diving

### Weather

`WeatherService` produces a smooth deterministic front from the world seed and server elapsed time. It publishes only `epoch`, server time, time of day, storm, rogue, wind and day length. The server and clients call `WaveField.setStormIntensity` and `setRogueIntensity`; the wave phase never resets when intensity changes.

Storm effects include rolling fog, rain, lightning audio/visual cues, rising chop and rogue-wave pulses. A rogue pulse is a temporary spectrum change, not a giant moving block. Hull impacts are sampled from the same surface and applied to the physical hull.

### Predators

`ThreatService` accepts three evidence types from server gameplay:

- engine, harpoon and impact **noise**;
- blood/chum from fishing, cleaning and wounded predators;
- leaking hulls and storm damage.

A source has position, strength and expiry. Safe zones suppress spawn candidates. The director caps active agents, enforces a spawn cooldown, and picks the strongest evidence source. `PredatorAgent` steers an authored shark/stalker with `VectorForce` and `AlignOrientation`, circles a target, makes a bounded bump attack, and flees from a flare. Bump damage calls `BoatService.damageHull`; it does not apply arbitrary client health damage.

A flare is a physical projectile with a bright authored light and a server `ThreatService.applyFlare(position, radius)` event. Engine evasion works by turning off throttle, which lowers future noise evidence. Reinforced compartments reduce the consequence of a bump but do not make the animal disappear.

### Diving

Diving gear has oxygen capacity, consumption, a physical light/flare and a buoyancy state. Oxygen is server-owned and drains with depth and exertion; low oxygen produces breathing/heartbeat audio and a vignette, not a sudden death popup. Currents are sampled vector fields with a small server-side drift force. Wreck interiors use authored collision and light probes; the same wave field drives surface visibility and exit timing.

Wreck loot is physical scrap, blueprints and steel plates. A diver must carry it to the surface or a lift bag. Predator patrols use the same threat evidence but have depth and safe-zone constraints. A surface flare marks the boat and can attract help or risk, depending on the server rules.

## 8. Diegetic feedback

- A brass compass and paper chart sit on the wheel; the compass is a physical rotating mesh, not a screen-space arrow.
- The boat's waterline is visible at the hull, and the HUD only echoes draft/flood when the player looks at the wheel or bilge hatch.
- Lantern flame size, light range and fuel consumption are linked. A low-fuel lantern dims and flickers before going out.
- Hull stress uses spatial creaks, pumps, sloshing water and bucket sounds. The camera does not shake for every wave.
- Oxygen and low health use local breathing/heartbeat audio and a restrained colour/vignette response.
- Build ghosts show support and resource failures in-world with a red joint or a snapped rope, not a paragraph of red UI text.
- The chart marks known reefs and wrecks only after discovery; no omniscient minimap is required.
- Do not place floating `BillboardGui` labels over every crate, fish, or boat. Use subtle proximity prompts only within reach and physical highlights/feedback instead.
- Lantern meshes are real lamp geometry containing `PointLight` or `SpotLight`. Neon material is forbidden. Only `SeaHeroLantern` lights cast shadows, with a server-enforced budget of 2 per boat, 4 per plot, and 12 globally.

## 9. Art direction and asset pipeline

### Characters and props

Use custom R15 rigs with grounded proportions, layered oilskins, damp canvas, leather gloves, harnesses and worn boots. Avoid default plastic accessories, visible studs, toy-scale weapons and perfectly clean flat colours. Tools have weight, bevels, rope wraps and asymmetric wear. Fish are species-specific meshes with fins and tail bones, not coloured blocks.

### PBR material contract

The exact lighting baseline and animation limits are maintained in [LIGHTING.md](LIGHTING.md) and `LightingConfig.luau`; they are not tuned ad hoc in gameplay scripts.

Every hero structure, hull, tool and fish uses a `SurfaceAppearance` with:

- `ColorMap` (albedo, sRGB);
- `NormalMap` (tangent-space normal, non-colour data);
- `RoughnessMap` (non-colour data);
- `MetalnessMap` (non-colour data);
- optional alpha for canvas, nets and glass.

Use 512 px for small props, 1K for hull/cabin modules and 2K only for hero surfaces. Keep texel density consistent at the module scale. Author salt bloom, rust streaks, chipped edges, barnacles, damp patches and oil stains into the maps rather than stacking dozens of transparent decals. `SurfaceAppearance.Color` is a multiplier, not a replacement for the albedo map.

For wet surfaces, keep the dry `SurfaceAppearance` as a direct child of the MeshPart and put a pre-authored wet variant named `WetAppearance` inside a direct child Folder named `SeaAppearanceStorage`. `SurfaceWetness` moves those existing variants between the part and Folder; it does not assign plugin-security-gated map properties at runtime. Optional `SeaDryAlbedo`, `SeaWetAlbedo`, `SeaDryReflectance` and `SeaWetReflectance` attributes tune the smooth tint/reflectance interpolation.

The `PBRMaterialSlots` module marks `rbxassetid://REPLACE_WITH_ALBEDO`, `NORMAL`, `ROUGHNESS`, and `METALNESS` as authoring-only placeholders. Runtime code never requests those placeholders; a Studio/PluginSecurity authoring pass replaces them with real uploaded maps. Empty strings and placeholders are rejected by validation.

Terrain water fallback is `Color3.fromRGB(18, 42, 48)` with `WaterTransparency = 0.62`, `WaterReflectance = 0.06`, `WaterWaveSize = 12`, and `WaterWaveSpeed = 12`. Do not substitute tropical neon water.

### Native rendering limits

Roblox does not expose hardware ray tracing or a general custom raster shader in this stack. “Pseudo-ray-traced” means **Future lighting + PBR + atmosphere + controlled reflections + indirect fill lights + wet/dry material variation + restrained post-processing**. Do not market it as actual path tracing.

The starting post stack is intentionally restrained: bloom intensity `0.25` / size `18` / threshold `1.8`, sun rays `0.08` / spread `0.65`, color correction brightness `-0.02` / contrast `0.12` / saturation `-0.12`, and depth of field far intensity `0.12` / focus distance `65` / in-focus radius `50`. Bloom and sun rays have hard maxima; saturation stays negative. Depth of field is disabled on Mobile and during heavy storms.

`SurfaceAppearance` has no scalar roughness setter, and its texture-map properties are plugin-security gated. `SurfaceWetness` therefore interpolates the script-writable `Color` and `Reflectance`, and toggles pre-authored dry/wet `SurfaceAppearance` variants between the MeshPart and a hidden `SeaAppearanceStorage` Folder with hysteresis. It never assigns `RoughnessMap` at runtime. If a surface needs a different metal/roughness response, author a separate wet material variant rather than inventing a property.

A dual scrolling normal ocean is not a single native `SurfaceAppearance` animation. The included renderer drives a skinned mesh with the shared Gerstner spectrum. For production detail, use an authored detail-normal layer or two skinned detail meshes with different phase/scale, plus animated foam/roughness masks. Keep the gameplay height field independent of the number of visual detail layers.

## 10. Performance and replication budgets

These are starting budgets for a mid-range PC at 1080p, not guarantees. Profile on the actual place and tune by measured frame time.

| Area | Ultra target | Balanced target | Mobile target |
|---|---:|---:|---:|
| Frame budget | 16.6 ms | 16.6 ms | 20–22 ms |
| Visible triangles near camera | 450k–700k | 250k–400k | 100k–180k |
| Draw calls / material batches near camera | 650–900 | 350–550 | 150–280 |
| Ocean bone update | 30 Hz | 24 Hz | 15–20 Hz |
| Boat fixed step | 30 Hz | 30 Hz | 20 Hz |
| Boat snapshots | 10 Hz | 8 Hz | 5–6 Hz |
| Active predators / server | 6–10 | 4–6 | 3–4 |
| Shadow casters near camera | 120–180 | 60–100 | 20–40 |
| Base modules / plot | 400 hard cap in starter | 300 recommended | 150 recommended |

### Rendering

- Use `StreamingEnabled`, streaming targets and `StreamingMinRadius` tuned to the chart scale. Keep the local ocean tile loaded around the camera, not every distant base.
- Mark distant base modules and wrecks as non-shadow casters; use one low-poly proxy for the far LOD and hide small ropes, rivets and greebles beyond 180–250 studs.
- Use `Model.LevelOfDetail` where applicable and authored LOD meshes for cabins, boats and wrecks. Do not instantiate a unique `PointLight` for every lantern: one real local light plus a shared emissive mesh is usually enough.
- Restrict `Beam` rigs to a handful of camera-relative shafts. Use authored textures for mist/marine snow and stop emitters when off-screen or underwater.
- Use `SurfaceAppearance` variants as atlased material batches where possible. Avoid hundreds of one-off transparent decals and hundreds of unique particle emitters.
- Future lighting is the base, not a reason to make every small object cast a shadow. Keep wet roughness map swaps event-driven, not per frame.

### Networking

- The wave spectrum is static configuration. Only weather state is replicated, at 4 Hz or when a meaningful change occurs. Never fire a wave-height remote every frame.
- Boat snapshots contain `id`, draft, heel, trim, flood ratio, stress, speed, capsized and a position checkpoint. At 10 Hz for eight boats this is a small, bounded packet stream; physical hull parts remain replicated by Roblox physics.
- Client boat input is intent (`throttle`, `steer`) with a server crew/boat check and rate limit. The client never sends force, CFrame, mass, health or compartment water.
- Fishing and build remotes carry small ids and intent. Fish positions and catch results are server-owned; clients receive visual target/effect events rather than full inventories every tick.
- Predator spawn/bump events are discrete. Do not replicate every steering force. Cap evidence sources and active agents, and prune expired sources once per second.
- Use `SetAttribute` only for slow survival state. Do not write hunger/hydration every frame; `SurvivalService` publishes once per second.

### CPU / memory

- `WaveField.heightAt` uses three fixed inverse-displacement iterations and four spectrum waves. Batch boat samples at 30 Hz and avoid allocating a `WaveSample` in hot paths; `heightAt` is the allocation-light query.
- Avoid per-frame `GetDescendants`, `FindFirstChild`, `Raycast` and `Instance.new` in gameplay loops. Cache attachments, bones, food templates and plot references.
- Use a fixed-step accumulator with a maximum catch-up delta (the starter caps at 0.2 s) so a lag spike cannot produce an unbounded physics spiral.
- Pool transient foam/splash/steam effects by authored emitter and emit counts. Despawn physical fish/cargo after a bounded lifetime only when the persistence layer has recorded the transaction.

## 11. Acceptance tests

Before calling a build production-ready, verify:

1. Server and client wave heights agree at the same world X/Z and server time during a storm and a rogue pulse.
2. A loaded boat settles at a different draft from an empty one; adding water lowers freeboard and pumping/patching changes the trajectory.
3. A player cannot place a structure outside reach, without resources, on another crew's plot, inside another module, or faster than the rate limit.
4. Eating four bites takes the configured time, restores nutrition gradually, preserves remaining bites after X/unequip/death, and grants the comfort bonus only while seated.
5. Noise and blood create evidence, safe zones prevent spawn there, flares make an agent flee, and a bump damages the named hull compartment on the server.
6. The first 15 minutes can be completed with no modal tutorial and no instant heal.
7. Ultra/Balanced/Mobile presets all retain readable silhouettes and no post effect blows out wet metal or lantern highlights.
8. A server restart restores bases, boats, upgrades and meaningful cargo without restoring transient predators or weather phase.
