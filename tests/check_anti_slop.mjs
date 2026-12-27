import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const files = [];
function walk(directory) {
  for (const name of fs.readdirSync(directory)) {
    const file = path.join(directory, name);
    const stat = fs.statSync(file);
    if (stat.isDirectory()) walk(file);
    else if (file.endsWith('.luau')) files.push(file);
  }
}
walk(path.join(root, 'src'));

for (const file of files) {
  const source = fs.readFileSync(file, 'utf8');
  const relative = path.relative(root, file);
  assert.ok(!/Material\s*=\s*Enum\.Material\.Neon/.test(source), `${relative}: Neon material assignment is forbidden`);
  assert.ok(!/Material\s*=\s*Enum\.Material\.Plastic/.test(source), `${relative}: visible plastic material is forbidden`);
  assert.ok(!/\bBillboardGui\b/.test(source), `${relative}: floating BillboardGui text walls are forbidden`);
  if (!relative.endsWith('PBRMaterialSlots.luau')) {
    assert.ok(!/rbxassetid:\/\/(?!REPLACE_WITH_)/.test(source), `${relative}: runtime code must not request an external asset ID`);
  }
}

const volumetrics = fs.readFileSync(path.join(root, 'src/StarterPlayer/StarterPlayerScripts/Sea/VolumetricsController.luau'), 'utf8');
assert.ok(volumetrics.includes('rig.Transparency = 1'), 'Technical beam rig must be invisible');
assert.ok(volumetrics.includes('rig.CanCollide = false'), 'Technical beam rig must not collide');
assert.ok(volumetrics.includes('rig.CastShadow = false'), 'Technical beam rig must not cast shadows');

const lanterns = fs.readFileSync(path.join(root, 'src/ServerScriptService/Sea/LanternService.luau'), 'utf8');
assert.ok(lanterns.includes('SeaLamp'), 'Lantern audit must require authored lamp meshes');
assert.ok(lanterns.includes('SeaHeroLantern'), 'Lantern audit must distinguish hero lights');
assert.ok(lanterns.includes('light.Shadows = hero == true'), 'Only hero lanterns may cast shadows');
assert.ok(lanterns.includes('LightingConfig.LANTERN_BUDGET.Global'), 'Global lantern budget must be enforced');

console.log(`Anti-slop audit passed for ${files.length} Luau files.`);
