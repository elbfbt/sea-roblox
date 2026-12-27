# Procedural first-playable world

The server bootstrap builds the first playable slice from Roblox built-ins on
join. It does not require Studio-authored meshes, templates, animations, paid
assets, or `rbxassetid://` textures.

## Build order

`ServerScriptService.WorldBuilder.server` prints `[WORLD] Building...` and
calls the reusable `Sea.WorldBuilder` module before players can join. The
`Sea.init` composition root then prints `[BOOT] World builder started` and:

1. `EnvironmentService.apply()` establishes the shared lighting/water preset.
2. `WorldBuilder.buildAll(workspace)` creates or reuses Terrain water, the
   pier, the boat, and the shark. The builder is idempotent, so the early
   entry point and the composition root do not duplicate geometry.
3. `BoatService.create("starter-boat", ...)` registers the welded boat,
   buoyancy samples, server ownership, and VehicleSeat control binding.
4. `ThreatService.spawnShark()` registers the procedural shark as a predator.
5. The pier's `SafeSpawn` is a normal `SpawnLocation`; no custom respawn
   service is required for the starter.
6. `FishingService.start()` and `ToolGrantService.start()` provide the
   minimal fishing loop and the starter loadout.

The early entry point prints `[WORLD] Ready`; the composition root's final
server line is `[BOOT] Complete`.

## Terrain

```lua
terrain:FillBlock(
    CFrame.new(0, -35, 0),
    Vector3.new(2048, 70, 2048),
    Enum.Material.Water
)
```

The water volume's top is `y = 0` and its bottom is `y = -70`. `LightingConfig.applyBaseline` then applies
the requested water values:

- `WaterTransparency = 0.35`
- `WaterReflectance = 0.85`
- `WaterWaveSize = 0.45`
- `WaterWaveSpeed = 12`
- `WaterColor = Color3.fromRGB(18, 42, 48)`

## Weathered pier

`WorldBuilder` creates a `WeatheredStiltPier` Model at deck height `y = 4`:

- 18 x 10 stud timber deck with plank seams;
- eight 34-stud pilings extending below the waterline;
- cross braces, safety rails, a ladder, and a small shelter;
- a drying rack with hanging fabric strips;
- a stove, skillet, pipe, and two warm `PointLight` lanterns;
- supply crate, barrel, rope coil, and folded net;
- `SafeSpawn`, a `SpawnLocation` at `(0, 6, 0)` with `Neutral = true`, `Enabled = true`, `Anchored = true`, and `CanCollide = true`.
- a raised spawn platform and four legs so the spawn pad is supported.
- an enclosed `CorrodedMetal` work cabin with a warm lantern inside.
- mooring posts and a visible bow line to the boat.

All visible parts use built-in Roblox materials (`WoodPlanks`, `Slate`,
`CorrodedMetal`, `Metal`, `Fabric`, and similar). There are no Neon parts.

## Playable boat

`DilapidatedFishingBoat` is a welded, unanchored assembly beside the pier at
`(14, 1.4, 0)`:

- `HullRoot` is the `PrimaryPart`;
- deck, gunwales, bow taper, rusted plates, cabin, mast, and furled sail;
- a harpoon stand and an oil lantern with a `PointLight`;
- a working `VehicleSeat` named `HelmSeat`;
- an invisible welded ballast part that keeps the assembly in the calibrated
  mass range for the existing buoyancy solver.

`BoatService.create` adds eight `VectorForce` buoyancy samples, server network
ownership on the hull, and `VehicleSeat.Throttle`/`Steer` control binding. The
seat keeps normal client input ownership; the server owns the hull forces.

## Shark

`CoastalShark` is a welded, unanchored predator outside the pier at
`(72, -1.2, 42)`, roughly 83 studs from the pier center. It is tagged `PredatorAgent` and `Shark`, has a `Health`
attribute, and is registered by `ThreatService.spawnShark()`. Its body,
dorsal fin, tail, pectoral fins, eyes, and gills are all primitive assemblies.

## Starter tools

`ToolBuilder` creates server-side tools with ordinary `Tool`/`Part` objects:

- `FishingRod`: wooden shaft, grip, reel, line, `ToolKind = "FishingRod"`,
  `UsesRemaining = 8`, and `BiteTime = 3`. `FishingService`/`FishingController`
  provide a minimal touch-friendly cast/wait/reel loop; the server grants a
  cooked fish after a successful reel.
- `CookedFish`: a tiny invisible `Handle`, a visible `FoodVisual` fish body,
  head and tail, built-in particle steam/crumb emitters, `FoodId =
  "cooked_fish"`, `BitesRemaining = 3`, and `InitialBites = 3`.

`ToolGrantService` grants both to the `Backpack` on join and respawn. The
`CookedFish` tool is valid for the existing `EatingService`/`EatingController`
contract: three bites, a shrinking `FoodVisual`, gradual nutrition, and steam
on each bite.

## What is still authored content

The procedural world is intentionally a first playable slice, not a complete
production content pack. These remain authoring-only or place-specific:

- final PBR texture maps (`PBRMaterialSlots`);
- production character/clothing meshes and animations;
- additional predator species and the full charge-and-cast fishing minigame;
- persistence, crew permissions, and place-specific charts;
- final physics calibration against measured production hulls.

The starter world itself must not depend on any of those to load.
