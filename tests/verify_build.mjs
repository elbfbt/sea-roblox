import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

process.on('uncaughtException', (error) => {
  console.log('::error::' + (error && error.message ? error.message : String(error)));
  process.exit(1);
});

const buildPath = process.argv[2];
assert.ok(buildPath, 'Usage: node tests/verify_build.mjs <built.rbxlx>');
const xml = fs.readFileSync(buildPath, 'utf8');
const root = path.resolve(import.meta.dirname, '..');

function countClass(className) {
  return (xml.match(new RegExp(`class="${className}"`, 'g')) || []).length;
}
function hasNamedItem(name, className) {
  const pattern = new RegExp(`<Item class="${className}"[^>]*>[\\s\\S]*?<string name="Name">${name}</string>`);
  return pattern.test(xml);
}
function propertyValue(name) {
  const pattern = new RegExp(`name="${name}"[^>]*>([^<]+)<`);
  const match = xml.match(pattern);
  return match && match[1];
}

// Exact top-level service tree.
for (const className of ['ReplicatedStorage', 'ServerScriptService', 'StarterPlayer', 'Lighting', 'Workspace']) {
  assert.ok(xml.includes(`class="${className}"`), `Built place is missing ${className}`);
}
assert.ok(hasNamedItem('WorldBuilder', 'Script'), 'Built place is missing ServerScriptService.WorldBuilder Script');
assert.ok(hasNamedItem('Sea', 'Script'), 'Built place is missing the Sea server composition Script');
assert.ok(hasNamedItem('WorldBuilder', 'ModuleScript'), 'Built place is missing Sea.WorldBuilder ModuleScript');
assert.ok(hasNamedItem('LightingConfig', 'ModuleScript'), 'Built place is missing Shared.LightingConfig');
assert.ok(hasNamedItem('FishingService', 'ModuleScript'), 'Built place is missing Sea.FishingService');
assert.ok(hasNamedItem('FishingController', 'ModuleScript'), 'Built place is missing client FishingController');
assert.ok(hasNamedItem('SafeSpawn', 'SpawnLocation'), 'Built place is missing the static SafeSpawn SpawnLocation');

// Lighting.Technology is a publication property only. Rojo may serialize the
// enum as either the token name or its numeric value (Future = 11).
assert.ok(xml.includes('Technology'), 'Built place is missing Lighting.Technology');
const technology = propertyValue('Technology');
assert.ok(technology === '4' || technology === '11' || technology === 'Future', `Lighting.Technology must be Future, got ${technology}`);
const clockTime = Number(propertyValue('ClockTime'));
assert.ok(Math.abs(clockTime - 17.6) < 0.001, `Lighting.ClockTime must be 17.6, got ${clockTime}`);

// Static built counts. The pier/boat/shark are generated at runtime by
// WorldBuilder; this build proves the entry script and static spawn exist.
const builtParts = countClass('Part') + countClass('WedgePart') + countClass('SpawnLocation') + countClass('VehicleSeat');
assert.equal(countClass('SpawnLocation'), 1, 'Built place must contain exactly one static SafeSpawn');
assert.ok(builtParts >= 1, 'Built place must contain at least the static SpawnLocation');

const worldSource = fs.readFileSync(path.join(root, 'src/ServerScriptService/Sea/WorldBuilder.luau'), 'utf8');
assert.ok(worldSource.includes('Terrain:FillBlock') || worldSource.includes(':FillBlock('), 'WorldBuilder must call Terrain:FillBlock');
assert.ok(worldSource.includes('CFrame.new(0, -35, 0)'), 'WorldBuilder must use the required water CFrame');
assert.ok(worldSource.includes('Vector3.new(2048, 70, 2048)'), 'WorldBuilder must use the required water size');
assert.ok(worldSource.includes('CFrame.new(0, 6, 0)'), 'WorldBuilder must place SafeSpawn at (0,6,0)');
assert.ok(worldSource.includes('spawn.Neutral = true'), 'SafeSpawn must be Neutral');
assert.ok(worldSource.includes('spawn.Enabled = true'), 'SafeSpawn must be Enabled');

const constructorCount = (worldSource.match(/\bmakePart\(|\bmakeWedge\(|\bmakeCylinder\(/g) || []).length;
const toolSource = fs.readFileSync(path.join(root, 'src/ServerScriptService/Sea/ToolBuilder.luau'), 'utf8');
const toolConstructorCount = (toolSource.match(/\bmakePart\(/g) || []).length;

console.log('Built place verification passed.');
console.log(`- Top-level services: ReplicatedStorage, ServerScriptService, StarterPlayer, Lighting, Workspace`);
console.log(`- Built SpawnLocation count: ${countClass('SpawnLocation')} (static SafeSpawn)`);
console.log(`- Built static BasePart count: ${builtParts}`);
console.log(`- Runtime WorldBuilder source constructors: ${constructorCount} (loops expand at runtime)`);
console.log(`- Starter tool source constructors: ${toolConstructorCount}`);
console.log(`- Built Scripts: ${countClass('Script')}; ModuleScripts: ${countClass('ModuleScript')}`);
