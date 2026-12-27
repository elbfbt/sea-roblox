# Sea / Salt — Roblox open-ocean survival systems starter

A Roblox Studio / Luau starter for a gritty, realistic ocean survival game: a static sea base, a reinforced nomad boat, or a hybrid home with a physically moored tender. The package focuses on the systems that are hardest to retrofit: deterministic ocean simulation, physical hull loading, active eating, weather presentation, threat evidence, and server-authoritative building.

> **Scope:** this is a production-oriented systems starter with a **procedural first-playable world** built from Roblox primitives on join. It is not a claim that a complete game, mesh library, animation set, fishing minigame, persistence layer, or licensed PBR asset pack is included. Authored assets and place-specific services are listed in [ASSET_CONTRACTS.md](docs/ASSET_CONTRACTS.md); the starter world itself has no external `rbxassetid://` dependency. PBR map slots are explicitly marked as authoring-only placeholders.

## What is implemented

- **Shared Gerstner spectrum** with storm/rogue scaling, render displacement and inverse world-X/Z height queries.
- **Server-owned boat simulation** using Roblox `VectorForce` samples, draft/heel/trim, flood mass, compartment integrity, leaks, patching and pumping.
- **Deterministic weather clock** synchronized through `workspace:GetServerTimeNow()` and a small `WorldState` packet, not per-frame wave remotes.
- **Multi-stage eating** with server-validated bite timing, partial-portion resume, gradual nutrition, comfort seating and R15 Motor6D presentation.
- **Exact anti-slop lighting baseline** shared by server and client: Future shadows, golden-hour/overcast values, `0.25` bloom at `1.8` threshold, `0.08` sun rays, negative saturation, bounded storm animation and Mobile depth-of-field disabling.
- **Server lantern budget audit** requiring authored lamp meshes, forbidding Neon, and limiting shadowed hero lanterns to 2 per boat / 4 per plot / 12 globally.
- **Authoring-only PBR slot manifest** with clearly marked `rbxassetid://REPLACE_WITH_...` placeholders that runtime code rejects.
- **Wet-surface illusion** using PBR colour/reflectance interpolation and authored dry/wet material variants.
- **Camera-relative volumetric shafts**, optional mist/marine snow and an optional skinned-mesh ocean driver.
- **Threat director** for noise, blood and hull-leak evidence, safe-zone spawn checks, predator steering, bumps and flare flee behaviour.
- **Anti-exploit building** with server catalog/templates, snapped placement, reach/support/overlap/resource/rate checks and plot permissions.
- **Procedural first-playable world** on server join: 2048 x 70 x 2048 Terrain water, a weathered stilt pier with safe spawn, a welded playable boat, a patrolling shark, and starter fishing/eating tools including a minimal cast/reel loop. See [PROCEDURAL_WORLD.md](docs/PROCEDURAL_WORLD.md).
- **Rojo project and boot scripts** for a clean Studio import.

## Repository layout

```text
src/
  ReplicatedStorage/Sea/Shared/
    SeaMath.luau             shared clamping, damping and validation
    WaveField.luau           deterministic Gerstner spectrum and height queries
    BoatPhysics.luau         pure hull sampling, flood and stress math
    BoatSpecs.luau           measured starter skiff definition
    FoodCatalog.luau         food/bite/nutrition definitions
    BuildCatalog.luau        server placement rules and template ids
    LightingConfig.luau      exact lighting baseline, presets and hard limits
    PBRMaterialSlots.luau    marked authoring-only Blender/Substance map slots
  ServerScriptService/
    WorldBuilder.server.luau guaranteed early native-world build entry point
  ServerScriptService/Sea/
    init.server.luau         composition root and remote creation
    FishingService.luau      minimal cast/wait/reel server loop
    WeatherService.luau      day/storm/rogue state authority
    BoatService.luau         fixed-step physical hulls, snapshots and seat binding
    WorldBuilder.luau        procedural terrain, pier, boat and shark
    ToolBuilder.luau         server-built fishing rod and cooked fish tools
    ToolGrantService.luau    join/respawn starter loadout
    ThreatService.luau       evidence sources and spawn director
    PredatorAgent.luau       server-owned underwater steering
    SurvivalService.luau     slow survival stats and digested nutrition
    EatingService.luau       bite cadence, portions and comfort
    BuildService.luau        authoritative placement/removal
    InventoryService.luau    starter salvage inventory used by building
    EnvironmentService.luau  server lighting and Terrain water baseline
    LanternService.luau      hero-light and Neon budget audit
  StarterPlayer/StarterPlayerScripts/Sea/
    init.client.luau         clock, wave, ocean and controller bootstrap
    LightingController.luau  native Future/PBR atmosphere/post stack
    SurfaceWetness.luau      wet/dry material presentation
    VolumetricsController.luau camera-relative beams and optional emitters
    EatingController.luau    R15 poses, bite stages and cancellation
    FishingController.luau   touch-friendly cast/reel input
    OceanRenderer.luau       optional Bone-grid ocean deformation
```

## Quick start

1. Install Rojo and build/serve `default.project.json`:

   ```bash
   rojo build --output sea-roblox.rbxl
   ```

2. Run all checks (Node.js only):

   ```bash
   npm install
   npm test
   ```

3. Read [docs/PROCEDURAL_WORLD.md](docs/PROCEDURAL_WORLD.md). The starter world is built automatically; authored boat, plot, structure, food, predator and optional ocean assets are optional upgrades, not startup requirements.
4. Keep the project-level `Lighting.Technology = Future` in `default.project.json`; runtime Lua must never assign `Lighting.Technology`. Keep `GlobalShadows` enabled for the PC presets.
5. The bootstrap creates and registers `DilapidatedFishingBoat` in `Workspace.SeaBoats` with a working `HelmSeat`. To add another boat, place a welded Model with `PrimaryPart`, `SeaSpec = "skiff"`, and a `VehicleSeat` in `Workspace.SeaBoats`.
6. Test a server + client session. `WorldState` is requested by the client after its listener is connected; both sides evaluate the same wave field from the server clock.

## The simulation contract

The important rule is **one surface, two query modes**:

```lua
-- Render an undisplaced skinned-mesh vertex:
local worldPosition = waveField.surfaceAtBase(baseX, baseZ, simulationTime)

-- Query the same ocean at a world X/Z for a hull, bobber or predator:
local height = waveField.heightAt(worldX, worldZ, simulationTime)
```

`heightAt` solves the horizontal Gerstner displacement with three fixed-point iterations. Storm changes amplitude, not wavelength or phase, so objects do not teleport when weather changes. The server runs boat samples at 30 Hz and publishes compact draft/flood/stress snapshots at 10 Hz. Clients do not send physical state.

The procedural boat root is unanchored and welded by `WorldBuilder`. `BoatService` creates one `VectorForce` per hull sample, so off-centre cargo and flooding produce torque, heel and draft in the Roblox solver. Flood water is also a downward load. Patch a named compartment or run its pump; do not heal the boat with a single generic repair button.

## Eating contract

A food Tool carries a server-owned `FoodId` and remaining bite state. The client sends only `Start`, `Bite` and `End`. The server checks the equipped Tool, food catalog, cadence and comfort seat. Nutrition is accumulated into a digestion buffer and applied gradually by `SurvivalService`.

The client drives R15 shoulder/wrist/neck `Motor6D` poses, optional `BiteN` meshes and a shrinking `FoodVisual`, plus chew/swallow/crumb/steam effects. The starter `CookedFish` includes a visible `FoodVisual` and built-in particle steam/crumb emitters. X or unequip cancels the presentation and saves the remaining bites. Sitting at a `Seat` with `SeaComfort > 0` improves digestion and health recovery; it is not an instant heal.

## Lighting contract / honest rendering terminology

This is **Future-lighting PBR with pseudo-ray-traced art direction**, not hardware ray tracing. The exact golden-hour/overcast baseline is defined in [LightingConfig.luau](src/ReplicatedStorage/Sea/Shared/LightingConfig.luau) and documented in [docs/LIGHTING.md](docs/LIGHTING.md):

- `Brightness = 2.2`, `ExposureCompensation = -0.15`;
- `EnvironmentDiffuseScale = 0.85`, `EnvironmentSpecularScale = 0.95`;
- `Ambient = Color3.fromRGB(32, 38, 44)`, `OutdoorAmbient = Color3.fromRGB(68, 76, 86)`;
- `Atmosphere.Density = 0.34`, `Offset = 0.15`, `Glare = 0.18`, `Haze = 1.6`;
- `BloomEffect`: intensity `0.25`, size `18`, threshold `1.8`;
- `SunRaysEffect`: intensity `0.08`, spread `0.65`;
- `ColorCorrectionEffect`: brightness `-0.02`, contrast `0.12`, saturation `-0.12`;
- `DepthOfFieldEffect`: far intensity `0.12`, focus distance `65`, in-focus radius `50`, disabled on Mobile;
- Terrain water: `Color3.fromRGB(18, 42, 48)`, transparency `0.35`, reflectance `0.85`, wave size `0.45`, wave speed `12`.

Weather animation is clamped to explicit ranges; bloom can never exceed `0.25` or drop below threshold `1.8`, and sun rays can never exceed `0.08`. No runtime code requests an external lighting texture ID. The PBR slot manifest contains only clearly marked `rbxassetid://REPLACE_WITH_...` placeholders for later Blender/Substance authoring.

`SurfaceAppearance` texture-map properties are plugin-security gated, so the wetness controller interpolates script-writable colour and `Reflectance` and toggles pre-authored dry/wet variants rather than assigning `RoughnessMap` at runtime. Lanterns require actual lamp meshes, Neon is forbidden, and only bounded hero lanterns cast shadows. Floating `BillboardGui` text walls are not used.

## Performance starting budget

| Target | Ultra | Balanced | Mobile |
|---|---:|---:|---:|
| Frame budget | 16.6 ms | 16.6 ms | 20–22 ms |
| Near-camera triangles | 450k–700k | 250k–400k | 100k–180k |
| Near-camera draw calls | 650–900 | 350–550 | 150–280 |
| Ocean bone update | 30 Hz | 24 Hz | 15–20 Hz |
| Boat snapshots | 10 Hz | 8 Hz | 5–6 Hz |
| Active predators | 6–10 | 4–6 | 3–4 |
| Shadow casters near camera | 120–180 | 60–100 | 20–40 |

Use StreamingEnabled, authored LODs, non-shadow-casting distant modules, cached attachments/bones, bounded evidence sources and event-driven material swaps. Do not replicate wave heights every frame or run `GetDescendants` in gameplay loops. The complete tuning and acceptance checklist is in [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md).

## Verification

The package includes three checks: every `.luau` file is parsed with `luau-parser`, exact lighting/project values are asserted, and the anti-slop audit rejects Neon/plastic assignments, `BillboardGui` text walls, unmarked runtime asset IDs, and non-hero shadowed lanterns. Roblox Studio play tests are still required for API/runtime validation, especially final hull mass, bone-space ocean transforms, R15 animation layering and authored predator/food templates.

See [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) for the first-15-minutes loop, dual-playstyle progression, fishing/cooking/diving design, multiplayer persistence, threat rules and production acceptance tests.
