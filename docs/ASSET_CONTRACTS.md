# Studio asset and integration contracts

The code is a systems starter with a procedural first-playable world assembled from Roblox primitives. The starter pier, boat, shark and tools do not require authored meshes or external asset IDs. The contracts below still apply to production upgrades and optional authored content; missing optional assets are skipped, not replaced with external runtime downloads.

## Import with Rojo

From the repository root:

```bash
rojo build --output sea-roblox.rbxl
```

Or serve `default.project.json` and connect Roblox Studio with the Rojo plugin. The tree maps:

```text
src/ReplicatedStorage       -> ReplicatedStorage
src/ServerScriptService     -> ServerScriptService
src/StarterPlayer/...       -> StarterPlayer/StarterPlayerScripts
```

The server composition root is `ServerScriptService.Sea.init`. The client composition root is `StarterPlayerScripts.Sea.init`. Run the place with the server and at least one client; `RunService` server checks are intentional.

## Required place folders

The bootstrap creates the service folders if they are absent. The procedural starter also creates its own `DilapidatedFishingBoat`, `CoastalShark`, pier and tools; the authored folders below are optional upgrade points:

```text
Workspace
  SeaBoats/                 procedural starter boat + additional boat models
  SeaPlots/                 one Model per build plot
  SeaOcean                  optional skinned MeshPart
ServerStorage
  SeaBuilding/              server-owned structure templates
  SeaFoodTools/             optional authored food tool templates
  SeaPredators/             optional authored Shark and Stalker models
ReplicatedStorage
  Sea/Shared/               wave, boat, food and build definitions
  Sea/Remotes/              RemoteEvents created by bootstrap
```

## Procedural starter world

`ServerScriptService.WorldBuilder.server` is the guaranteed early entry point; it calls the reusable `ServerScriptService.Sea.WorldBuilder` module to build the first playable slice from primitives on join: Terrain water, `WeatheredStiltPier`, `DilapidatedFishingBoat`, `CoastalShark`, and the pier lanterns. `ToolBuilder`/`ToolGrantService` build and grant the starter fishing rod and cooked fish. The boot log begins with `[BOOT] World builder started` and ends with `[BOOT] Complete`. See [PROCEDURAL_WORLD.md](PROCEDURAL_WORLD.md) for the exact construction contract.

This procedural world is the default published experience. Authored boat/food/predator assets are optional upgrades; they are not required for the place to contain a world.

## Boat model contract

`WorldBuilder` creates the starter boat automatically. Any additional child of `Workspace.SeaBoats` must be a `Model` with:

- `PrimaryPart` set to the welded hull root (name it `HullRoot`);
- all structural parts welded to that root, with no client-owned physics;
- `SeaSpec = "skiff"` or another key from `BoatSpecs`;
- a `VehicleSeat` for a playable helm;
- root origin at the waterline reference used by `originToWaterline`;
- a final `AssemblyMass` measured in Studio after welding;
- enough hull volume/area for the definition's eight sample points.

`BoatService` creates `Attachment` and `VectorForce` objects at the definition's `samples.localPosition` coordinates. Those coordinates are **local to the root**, not the model's visual pivot. If the model's mesh is offset, move the root or change the samples; do not translate the whole model to compensate in a script.

The starter sample layout is eight points around a roughly 5 x 9 stud skiff. Calibrate `waterDensity`, `waterplaneArea`, `verticalDamping` and `engineForce` against the measured mass. A boat that is too heavy for its buoyancy will settle below the surface; a boat that is too light will bounce. Keep `root.Anchored = false` and let the server solver own it.

For upgrades, create a new definition with measured mass/sample/capacity values. A visual plate that does not change the physical definition is only cosmetic.

## Skinned ocean contract

`Workspace.SeaOcean` is an optional anchored `MeshPart` with authored `SurfaceAppearance`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false` and `CastShadow = false`. Its descendants include `Bone` objects with either:

```text
SeaGridX = -16, SeaGridZ = -16   (integer attributes)
```

or names such as:

```text
Grid_-16_-16
Grid_-12_-16
Grid_-8_-16
```

The coordinates are undisplaced grid coordinates in studs. `OceanRenderer` calls `WaveField.surfaceAtBase(origin + grid, time)`, converts the result to mesh-local space and computes the required `Bone.Transform` offset from the bone's reference `CFrame` (Roblox's `Transform` is an animated offset, not an absolute pose). Use flat bones parented directly to the MeshPart for this starter; nested bone hierarchies need their parent-space conversion added. The mesh's local bone space and pivot must be verified in Studio before adding detail layers. Keep one local tile around the camera; distant tiles can use a coarser grid and no per-frame bone update.

The wave field has four spectrum components and a three-iteration inverse displacement query. Do not replace `heightAt` with `surfaceAtBase` for gameplay: the former solves for a world X/Z query, while the latter is for undisplaced render vertices.

## Building templates and plots

`ServerStorage.SeaBuilding` must contain Models named by `BuildCatalog`:

| Key | Required template | Declared size |
|---|---|---|
| `foundation` | `SaltDeckFoundation` | 12 x 0.8 x 12 |
| `stilt` | `BarnacleStilt` | 1.2 x 18 x 1.2 |
| `cabin_wall` | `DampCabinWall` | 12 x 8 x 0.6 |
| `rain_catcher` | `CanvasRainCatcher` | 5 x 2 x 5 |

Each template needs a `PrimaryPart`, an authored pivot at its snap origin, and all visual meshes inside the declared bounds. Templates are cloned only on the server. The build service anchors parts and tags them `SeaBuild = true`; do not make the template's PrimaryPart a visible stud.

Each `Workspace.SeaPlots` child is a Model with:

- `PrimaryPart`: an invisible, non-colliding plot anchor (excluded from overlap tests);
- `OwnerUserId`: the owner's numeric user ID;
- optional `BuildRadius` (default 90);
- optional `CrewId` for a crew permission adapter.

For multiplayer, supply an adapter to `BuildService.new` with:

```lua
function CrewAdapter:canBuild(player, plot)
    return self:GetPermission(player, plot:GetAttribute("CrewId")) ~= nil
end
```

The adapter is intentionally not implemented in the starter because crew persistence is place-specific. Without it, only the plot owner can build.

## Food tool contract

Each `ServerStorage.SeaFoodTools` Model/Tool is named by its food id (`cooked_mackerel`, `smoked_fish`, `burnt_fish`). A Tool template should contain:

- `FoodId` string attribute and `BitesRemaining` integer attribute;
- a `Handle` with an authored weathered food mesh;
- optional `FoodVisual` BasePart for local shrinking (set `CanCollide = false`, `CanTouch = false`);
- optional `Bite1`…`BiteN` BaseParts for discrete mesh swaps;
- optional `Chew` and `Swallow` `Sound` objects parented to the handle or head;
- optional `CrumbsEmitter` and `SteamEmitter` authored `ParticleEmitter` objects.

Grant a clone on the server when a fish is cooked or a ration is created. Never let a client create a Tool with a FoodId and expect it to be valid; the production inventory service must be the only grant path.

## Predator contract

`ServerStorage.SeaPredators` contains Models named `Shark` and optionally `Stalker`. Each needs a `PrimaryPart`, an authored underwater mesh facing local **-Z**, and a welded body. `PredatorAgent` unanchors the root and creates its own `VectorForce` and `AlignOrientation`. Keep the root's mass realistic for the model; the agent clamps force by `AssemblyMass`.

The default starter safe zone is a circle at world origin with radius 180. Replace it with chart/place-specific circles or AABBs in the bootstrap. Safe zones suppress predator spawning; they are not invisible walls.

## PBR authoring slots

Use [PBRMaterialSlots.luau](../src/ReplicatedStorage/Sea/Shared/PBRMaterialSlots.luau) as the optional authoring checklist. Its `rbxassetid://REPLACE_WITH_ALBEDO`, `NORMAL`, `ROUGHNESS`, and `METALNESS` strings are clearly marked placeholders, not runtime dependencies. `PBRMaterialSlots.resolve` returns nil for placeholder surfaces, so the procedural world falls back to built-in Roblox materials. Replace them with real numeric asset IDs only in a Studio/PluginSecurity authoring pass after exporting Blender/Substance maps.

Do not assign `SurfaceAppearance.ColorMap`, `NormalMap`, `RoughnessMap`, or `MetalnessMap` from ordinary runtime gameplay. Pre-author dry/wet variants and let `SurfaceWetness` move those variants; runtime color/reflectance interpolation uses script-writable properties.

## Lighting and volumetric assets

`LightingConfig.luau` is the single source of truth for the exact golden-hour/overcast baseline and hard caps. `EnvironmentService` applies it on the server, including Terrain water `Color3.fromRGB(18, 42, 48)` when a Terrain exists. `LightingController` uses native `Atmosphere`, `SunRaysEffect`, `BloomEffect`, `ColorCorrectionEffect` and optional `DepthOfFieldEffect`. It does not create a fake ray-tracing shader. Use authored PBR maps and a sky/atmosphere palette that match the horizon.

Lantern assets must be actual lamp meshes tagged `SeaLamp = true`, with `PointLight`/`SpotLight` children. `SeaHeroLantern = true` is reserved for the bounded shadowed heroes. `LanternService` disables Neon or over-budget lights without replacing them with plastic and preserves intentionally off lamps. No `BillboardGui` text walls should be added to crates, fish, or boats.

`VolumetricsController.new` accepts an optional asset table:

```lua
local volumetrics = VolumetricsController.new({
    -- Authoring-only placeholders; replace in Studio, never request at runtime.
    BeamTexture = "rbxassetid://REPLACE_WITH_BEAM_TEXTURE",
    MistTexture = "rbxassetid://REPLACE_WITH_MIST_TEXTURE",
    MarineSnowTexture = "rbxassetid://REPLACE_WITH_MARINE_SNOW_TEXTURE",
})
```

The included client bootstrap passes `{}` so no invented texture IDs are requested. Add licensed/authored assets before enabling mist and marine snow; the marked example slots above are authoring placeholders, not live dependencies. Camera-relative beams work without a texture; authored soft beam textures are strongly preferred.

## RemoteEvent contracts

| Remote | Direction | Payload / validation |
|---|---|---|
| `WorldState` | both | Client sends empty request; server sends `epoch, serverTime, timeOfDay, dayLength, storm, rogue, wind, seed`. Server ignores payload values. |
| `BoatState` | server → client | `{id, draft, heel, trim, flood, stress, speed, capsized, position}` at 10 Hz. |
| `EatAction` | client → server | `"Start", Tool`, `"Bite", Tool`, or `"End", Tool`; server validates equipped tool and timing. |
| `EatState` | server → client | Active/finished state, bite index, remaining bites, next bite time, comfort and food id. |
| `BuildAction` | client → server | `"Place", kind, CFrame` or `"Remove", BasePart`; server recomputes snap and checks all rules. |
| `BuildResult` | server → client | Small success/failure message and server-generated build id. |
| `ThreatEvent` | server → client | Discrete spawn/bump events; never client-authoritative threat state. |

Add a crew-checked `BoatControl` remote before exposing piloting. A server handler should resolve the boat id from the player's crew and proximity, then call `BoatService.setControl(boatId, throttle, steer)`. Do not pass a force, CFrame or mass from the client.

## Persistence and remaining services

The repository deliberately does not fake a DataStore or a fishing/cooking minigame as a few lines of pseudo-code. Production integration should add:

- `CrewService` and a versioned `PersistenceService` with session locking;
- `FishingService` / `ProjectileService` using the shared wave field;
- `ProcessingService` and `CookingService` with physical food models;
- `DockingService` with server-created `RopeConstraint`s;
- `DivingService` and a sampled current field;
- `CrewBoatControl` and a role/permission adapter;
- authored rigs, animations, PBR maps, sounds and UI.

Keep these services on the same ownership boundary: clients send intent and render feedback; servers own simulation, inventory, persistence and damage.
