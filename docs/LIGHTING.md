# Lighting and anti-slop contract

The authoritative values live in [LightingConfig.luau](../src/ReplicatedStorage/Sea/Shared/LightingConfig.luau). The server applies them through [EnvironmentService.luau](../src/ServerScriptService/Sea/EnvironmentService.luau), and the client controller animates only within the hard limits below. There are no external lighting texture IDs or missing asset dependencies.

## Exact baseline

### Lighting

| Property | Starting value |
|---|---:|
| `Technology` | `Enum.Technology.Future` |
| `GlobalShadows` | `true` |
| `Brightness` | `2.2` |
| `ExposureCompensation` | `-0.15` |
| `EnvironmentDiffuseScale` | `0.85` |
| `EnvironmentSpecularScale` | `0.95` |
| `Ambient` | `Color3.fromRGB(32, 38, 44)` |
| `OutdoorAmbient` | `Color3.fromRGB(68, 76, 86)` |
| `ClockTime` | `17.6` (golden-hour starting point) |

`Technology` is a **project property only**. Runtime Lua must never assign `Lighting.Technology`; `LightingConfig.applyBaseline` deliberately omits it and uses `pcall` for restricted property writes. The ambient values are a cool muted shadow floor, not pure black and not neon blue. The weather controller keeps brightness within `1.5–2.8` and exposure within `-0.25–-0.08`.

### Atmosphere

| Property | Starting value |
|---|---:|
| `Density` | `0.34` |
| `Offset` | `0.15` |
| `Glare` | `0.18` |
| `Haze` | `1.6` |
| `Color` | `Color3.fromRGB(104, 124, 128)` |
| `Decay` | `Color3.fromRGB(150, 126, 103)` |

The baseline color is muted overcast teal; the decay is warm amber-gray for golden hour. Storm density is animated from `0.34` toward `0.53`, always inside the `0.34–0.58` clamp. Haze is capped at `2.6`.

### Post-processing

| Instance | Property | Starting value |
|---|---|---:|
| `BloomEffect` | `Enabled` | `true` |
|  | `Intensity` | `0.25` |
|  | `Size` | `18` |
|  | `Threshold` | `1.8` |
| `SunRaysEffect` | `Enabled` | `true` |
|  | `Intensity` | `0.08` |
|  | `Spread` | `0.65` |
|  | `TSpread` | `0.65` |
| `ColorCorrectionEffect` | `Enabled` | `true` |
|  | `Brightness` | `-0.02` |
|  | `Contrast` | `0.12` |
|  | `Saturation` | `-0.12` |
|  | `TintColor` | `Color3.fromRGB(232, 224, 214)` |
| `DepthOfFieldEffect` | `Enabled` | preset-dependent |
|  | `FarIntensity` | `0.12` |
|  | `FocusDistance` | `65` |
|  | `InFocusRadius` | `50` |
|  | `NearIntensity` | `0.04` |

`BloomEffect.Intensity` has a hard maximum of `0.25`; its threshold can never fall below `1.8`. Only sun glints and actual lantern highlights should cross that threshold. Surfaces, UI text, foam, and ordinary wet decking must not bloom.

`SunRaysEffect.Intensity` has a hard maximum of `0.08`. `ColorCorrectionEffect.Saturation` remains negative (`-0.18–-0.06`), never positive neon saturation.

### Presets

| Preset | `GlobalShadows` | `DepthOfFieldEffect.Enabled` |
|---|---|---|
| `Ultra` | `true` | `true` |
| `Balanced` | `true` | `true` |
| `Mobile` | `true` | `false` |

All presets use the same restrained post-processing baseline. Mobile does not receive a stronger bloom or saturation profile to compensate for lower geometry density.

## Animation limits

[LightingController.luau](../src/StarterPlayer/StarterPlayerScripts/Sea/LightingController.luau) clamps every animated property:

| Property | Allowed range |
|---|---:|
| `Brightness` | `1.5–2.8` |
| `ExposureCompensation` | `-0.25–-0.08` |
| `EnvironmentDiffuseScale` | `0.70–0.85` |
| `EnvironmentSpecularScale` | `0.75–0.95` |
| `Atmosphere.Density` | `0.34–0.58` |
| `Atmosphere.Haze` | `1.6–2.6` |
| `BloomEffect.Intensity` | `0–0.25` |
| `BloomEffect.Threshold` | `1.8–2.4` |
| `SunRaysEffect.Intensity` | `0–0.08` |
| `ColorCorrectionEffect.Brightness` | `-0.04–-0.01` |
| `ColorCorrectionEffect.Contrast` | `0.10–0.16` |
| `ColorCorrectionEffect.Saturation` | `-0.18–-0.06` |
| `DepthOfFieldEffect.FarIntensity` | `0–0.12` |

Depth of field is also disabled during heavy storms (`storm >= 0.85`) to preserve readability, and is always disabled on Mobile.

## Terrain water fallback

When `workspace.Terrain` exists, [EnvironmentService.luau](../src/ServerScriptService/Sea/EnvironmentService.luau) applies:

```lua
terrain.WaterColor = Color3.fromRGB(18, 42, 48)
terrain.WaterTransparency = 0.35
terrain.WaterReflectance = 0.85
terrain.WaterWaveSize = 0.45
terrain.WaterWaveSpeed = 12
```

This is deep desaturated slate-teal, not tropical cyan. The authored skinned ocean should use the same palette family and a roughness/reflection response consistent with the lighting baseline.

## Applying the contract

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LightingConfig = require(ReplicatedStorage.Sea.Shared.LightingConfig)

local lighting = game:GetService("Lighting")
local terrain = workspace:FindFirstChildOfClass("Terrain")
LightingConfig.applyBaseline(lighting, terrain)

-- Client controller, after the WorldState remote is available:
local LightingController = require(script.LightingController)
local lightingController = LightingController.new(worldStateRemote, "Balanced")
lightingController:start()
```

`applyBaseline` is idempotent. It constructs or finds the named `Atmosphere`, `BloomEffect`, `SunRaysEffect`, `ColorCorrectionEffect`, and `DepthOfFieldEffect` instances. It does not depend on a missing image asset.

## PBR map slots

[PBRMaterialSlots.luau](../src/ReplicatedStorage/Sea/Shared/PBRMaterialSlots.luau) contains clearly marked authoring-only placeholders:

```lua
Albedo = "rbxassetid://REPLACE_WITH_ALBEDO"
Normal = "rbxassetid://REPLACE_WITH_NORMAL"
Roughness = "rbxassetid://REPLACE_WITH_ROUGHNESS"
Metalness = "rbxassetid://REPLACE_WITH_METALNESS"
```

These strings are intentionally rejected by `PBRMaterialSlots.validate` and are never requested by runtime gameplay. In a Studio/PluginSecurity authoring workflow, export the Blender/Substance maps, upload them, and replace the placeholders with real numeric `rbxassetid://` values. Empty strings are also rejected. Do not assign `SurfaceAppearance` texture-map properties from ordinary runtime scripts; the wetness system uses script-writable color/reflectance and pre-authored dry/wet variants instead.

## Anti-slop rules

- No classic stud silhouettes, visible plastic Parts, blocky Lego proportions, or toy-scale character rigs.
- No `Enum.Material.Neon` light shells and no `Enum.Material.Plastic` hero surfaces. `LanternService` rejects neon lamp meshes rather than converting them to plastic.
- Lanterns are actual `PointLight` or `SpotLight` objects inside MeshParts/Parts tagged `SeaLamp = true`.
- Only lanterns also tagged `SeaHeroLantern = true` may set `Shadows = true`.
- Budgets: **2 hero lanterns per boat, 4 per plot, 12 globally**. Over-budget lanterns are disabled; non-hero lanterns remain shadowless.
- No floating `BillboardGui` labels over every crate, fish, or boat. Use proximity prompts only within reach, subtle diegetic highlights, and physical compass/chart/waterline feedback.
- No oversaturated cyan water, neon fog, glowing decks, excessive bloom, or positive-saturation color grades.
- Camera beam rigs are invisible technical Parts with `Transparency = 1`, no collision, and no shadow casting; they are not rendered geometry.

Run `npm test` to parse all Luau files, verify the exact lighting/project values, and scan for these banned patterns.
