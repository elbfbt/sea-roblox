import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const read = (relative) => fs.readFileSync(path.join(root, relative), 'utf8');
const world = read('src/ServerScriptService/Sea/WorldBuilder.luau');
const tools = read('src/ServerScriptService/Sea/ToolBuilder.luau');
const grant = read('src/ServerScriptService/Sea/ToolGrantService.luau');
const init = read('src/ServerScriptService/Sea/init.server.luau');
const boats = read('src/ServerScriptService/Sea/BoatService.luau');
const threats = read('src/ServerScriptService/Sea/ThreatService.luau');
const foodCatalog = read('src/ReplicatedStorage/Sea/Shared/FoodCatalog.luau');
const worldEntry = read('src/ServerScriptService/WorldBuilder.server.luau');

function requireSource(source, snippet, label) {
  assert.ok(source.includes(snippet), `Missing ${label}: ${snippet}`);
}

// Exact required ocean volume and built-in water material.
requireSource(world, 'FillBlock(CFrame.new(0, -35, 0)', 'Terrain.FillBlock CFrame');
requireSource(world, 'Vector3.new(2048, 70, 2048)', 'Terrain.FillBlock size');
requireSource(world, 'Enum.Material.Water', 'Terrain.FillBlock material');
requireSource(world, 'LightingConfig.applyBaseline', 'water and lighting baseline application');

// Required world objects and their contracts.
for (const snippet of [
  'WeatheredStiltPier',
  'SafeSpawn',
  'SpawnLocation',
  'CFrame.new(0, 6, 0)',
  'CabinBackWall',
  'CabinLantern',
  'MooringPost',
  'MooringLine',
  'SpawnPlatform',
  'Piling',
  'DryingPost',
  'StoveBody',
  'Skillet',
  'ShelterLantern',
  'DilapidatedFishingBoat',
  'HullRoot',
  'VehicleSeat',
  'HarpoonStand',
  'OilLantern',
  'Ballast',
  'CoastalShark',
  'PredatorAgent',
  'Shark',
  'Weld',
]) {
  requireSource(world, snippet, `procedural world contract ${snippet}`);
}

// The boat must be welded and server-bound to a working VehicleSeat.
requireSource(world, 'Weld', 'procedural weld constraint');
requireSource(world, 'Instance.new("VehicleSeat")', 'playable VehicleSeat');
requireSource(world, 'spawn.Neutral = true', 'neutral safe spawn');
requireSource(world, 'spawn.Enabled = true', 'enabled safe spawn');
requireSource(world, 'HelmSeat', 'named helm seat');
requireSource(world, 'Health', 'shark health attribute');
requireSource(boats, 'function BoatService.create', 'procedural boat creation entry point');
requireSource(boats, 'function BoatService._bindSeat', 'VehicleSeat control binding');
requireSource(boats, 'seat:GetPropertyChangedSignal("Throttle")', 'boat throttle binding');
requireSource(boats, 'seat:GetPropertyChangedSignal("Steer")', 'boat steering binding');
requireSource(threats, 'function ThreatService.spawnShark', 'procedural shark registration');
requireSource(threats, 'GetTagged("PredatorAgent")', 'shark tag lookup');
const sharkMatch = world.match(/SHARK_POSITION\s*=\s*Vector3\.new\(([-0-9.]+),\s*([-0-9.]+),\s*([-0-9.]+)\)/);
assert.ok(sharkMatch, 'SHARK_POSITION must be a Vector3 literal');
const sharkDistance = Math.hypot(Number(sharkMatch[1]), Number(sharkMatch[3]));
assert.ok(sharkDistance >= 60 && sharkDistance <= 110, `shark must be 60-110 studs outside the pier, got ${sharkDistance}`);

// Starter tools and the join grant.
for (const snippet of [
  'createFishingRod',
  'createCookedFish',
  'FishingRod',
  'CookedFish',
  'GripForward',
  'GripPos',
  'RequiresHandle = true',
  'CanBeDropped = false',
  'BitesRemaining',
  'UsesRemaining',
  'FoodId',
  'BitesRemaining',
  'FoodVisual',
  'SteamEmitter',
  'CrumbsEmitter',
]) {
  requireSource(tools, snippet, `starter tool contract ${snippet}`);
}
requireSource(grant, 'ToolBuilder.createFishingRod()', 'join grants fishing rod');
requireSource(grant, 'ToolBuilder.createCookedFish(3)', 'join grants three-bite cooked fish');
requireSource(grant, 'PlayerAdded:Connect(grant)', 'join/respawn grant hook');
const fishing = read('src/ServerScriptService/Sea/FishingService.luau');
const fishingClient = read('src/StarterPlayer/StarterPlayerScripts/Sea/FishingController.luau');
requireSource(fishing, 'function FishingService._cast', 'fishing cast loop');
requireSource(fishing, 'function FishingService._reel', 'fishing reel loop');
requireSource(fishingClient, 'FishingRod', 'client fishing tool binding');
requireSource(fishingClient, 'FireServer("Reel")', 'client reel input');
requireSource(foodCatalog, 'cooked_fish', 'cooked fish food catalog entry');
requireSource(foodCatalog, 'bites = 3', 'cooked fish bite count');
requireSource(worldEntry, 'print("[WORLD] Building...")', 'world entry build log');
requireSource(worldEntry, 'print("[WORLD] Ready")', 'world entry ready log');
requireSource(worldEntry, 'WorldBuilder.buildAll(workspace)', 'world entry build call');

// Boot log contract: the first log line and the final line are exact.
const bootStart = init.indexOf('print("[BOOT] World builder started")');
const bootComplete = init.lastIndexOf('print("[BOOT] Complete")');
assert.ok(bootStart >= 0, 'World builder started boot log is missing');
assert.ok(bootComplete > bootStart, 'World builder complete boot log must follow the start log');
assert.ok(init.indexOf('WorldBuilder.buildAll(workspace)') < bootComplete, 'World build must happen before boot completion');
assert.ok(init.indexOf('ToolGrantService.start()') < bootComplete, 'Tool grants must happen before boot completion');
const finalLine = init.trimEnd().split('\n').at(-1).trim();
assert.equal(finalLine, 'print("[BOOT] Complete")', 'BOOT Complete must be the final executable line');

// Technology is a publication property only; runtime Luau must never assign it.
for (const file of fs.readdirSync(path.join(root, 'src'), { recursive: true })) {
  if (!file.endsWith('.luau')) continue;
  const source = read(path.join('src', file));
  assert.ok(!/\.Technology\s*=/.test(source), `${file}: runtime Lighting.Technology assignment is forbidden`);
}

// No external asset dependency is introduced by the procedural world.
for (const file of fs.readdirSync(path.join(root, 'src'), { recursive: true })) {
  if (!file.endsWith('.luau')) continue;
  const source = read(path.join('src', file));
  if (file.endsWith('PBRMaterialSlots.luau')) continue;
  assert.ok(!/rbxassetid:\/\/(?!REPLACE_WITH_)/.test(source), `${file}: external asset ID dependency introduced`);
}

console.log('Procedural world, starter boat, shark, tools, and boot contract verified.');
