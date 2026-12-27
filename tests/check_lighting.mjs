import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const config = fs.readFileSync(path.join(root, 'src/ReplicatedStorage/Sea/Shared/LightingConfig.luau'), 'utf8');
const controller = fs.readFileSync(path.join(root, 'src/StarterPlayer/StarterPlayerScripts/Sea/LightingController.luau'), 'utf8');
const pbr = fs.readFileSync(path.join(root, 'src/ReplicatedStorage/Sea/Shared/PBRMaterialSlots.luau'), 'utf8');
const project = JSON.parse(fs.readFileSync(path.join(root, 'default.project.json'), 'utf8'));

function requireSource(source, snippet, label) {
  assert.ok(source.includes(snippet), `Missing ${label}: ${snippet}`);
}

const baseline = [
  ['Brightness = 2.2', 'Lighting.Brightness'],
  ['ExposureCompensation = -0.15', 'Lighting.ExposureCompensation'],
  ['EnvironmentDiffuseScale = 0.85', 'EnvironmentDiffuseScale'],
  ['EnvironmentSpecularScale = 0.95', 'EnvironmentSpecularScale'],
  ['Ambient = Color3.fromRGB(32, 38, 44)', 'Lighting.Ambient'],
  ['OutdoorAmbient = Color3.fromRGB(68, 76, 86)', 'Lighting.OutdoorAmbient'],
  ['Density = 0.34', 'Atmosphere.Density'],
  ['Offset = 0.15', 'Atmosphere.Offset'],
  ['Glare = 0.18', 'Atmosphere.Glare'],
  ['Haze = 1.6', 'Atmosphere.Haze'],
  ['Intensity = 0.25', 'Bloom.Intensity'],
  ['Size = 18', 'Bloom.Size'],
  ['Threshold = 1.8', 'Bloom.Threshold'],
  ['Intensity = 0.08', 'SunRays.Intensity'],
  ['Spread = 0.65', 'SunRays.Spread'],
  ['TSpread = 0.65', 'SunRays.TSpread'],
  ['Brightness = -0.02', 'ColorCorrection.Brightness'],
  ['Contrast = 0.12', 'ColorCorrection.Contrast'],
  ['Saturation = -0.12', 'ColorCorrection.Saturation'],
  ['FarIntensity = 0.12', 'DepthOfField.FarIntensity'],
  ['FocusDistance = 65', 'DepthOfField.FocusDistance'],
  ['InFocusRadius = 50', 'DepthOfField.InFocusRadius'],
  ['Color = Color3.fromRGB(18, 42, 48)', 'Terrain.WaterColor'],
  ['Transparency = 0.35', 'Terrain.WaterTransparency'],
  ['Reflectance = 0.85', 'Terrain.WaterReflectance'],
  ['WaveSize = 0.45', 'Terrain.WaterWaveSize'],
  ['WaveSpeed = 12', 'Terrain.WaterWaveSpeed'],
];
for (const [snippet, label] of baseline) requireSource(config, snippet, label);

requireSource(config, 'BloomIntensity = { Min = 0, Max = 0.25 }', 'bloom intensity hard cap');
requireSource(config, 'BloomThreshold = { Min = 1.8, Max = 2.4 }', 'bloom threshold hard cap');
requireSource(config, 'SunRaysIntensity = { Min = 0, Max = 0.08 }', 'sun rays hard cap');
requireSource(config, 'AtmosphereDensity = { Min = 0.34, Max = 0.58 }', 'squall density cap');
requireSource(controller, 'LightingConfig.LIMITS', 'bounded controller');
requireSource(controller, 'LightingConfig.BASELINE', 'shared baseline');
assert.ok(!controller.includes('0.48'), 'Old excessive bloom value remains');
assert.ok(!controller.includes('Saturation = 0.22'), 'Old positive saturation remains');

const lighting = project.tree.Lighting.$properties;
assert.equal(lighting.Technology, 'Future');
assert.equal(lighting.GlobalShadows, true);
assert.equal(lighting.Brightness, 2.2);
assert.equal(lighting.ExposureCompensation, -0.15);
assert.equal(lighting.EnvironmentDiffuseScale, 0.85);
assert.equal(lighting.EnvironmentSpecularScale, 0.95);
assert.equal(lighting.ClockTime, 17.6);

for (const slot of ['Albedo', 'Normal', 'Roughness', 'Metalness']) {
  assert.ok(pbr.includes(`rbxassetid://REPLACE_WITH_${slot.toUpperCase()}`), `Missing marked PBR placeholder for ${slot}`);
}
requireSource(pbr, 'function PBRMaterialSlots.isPlaceholder', 'placeholder validator');
requireSource(pbr, 'Placeholder " .. slot .. " slot; replace it in Studio', 'placeholder rejection');

console.log('Lighting baseline, animation caps, project values, and PBR slots verified.');
