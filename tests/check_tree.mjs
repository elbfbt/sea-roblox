import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const project = JSON.parse(fs.readFileSync(path.join(root, 'default.project.json'), 'utf8'));
const tree = project.tree;

const expected = [
  ['ReplicatedStorage', 'src/ReplicatedStorage'],
  ['ServerScriptService/Sea', 'src/ServerScriptService/Sea'],
  ['ServerScriptService/WorldBuilder', 'src/ServerScriptService/WorldBuilder.server.luau'],
  ['StarterPlayer/StarterPlayerScripts', 'src/StarterPlayer/StarterPlayerScripts'],
];

for (const [rojoPath, diskPath] of expected) {
  const parts = rojoPath.split('/');
  let node = tree;
  for (const part of parts) {
    assert.ok(node[part], `default.project.json is missing tree node ${rojoPath}`);
    node = node[part];
  }
  assert.equal(node.$path, diskPath, `${rojoPath} must map to ${diskPath}`);
}

const workspace = tree.Workspace;
assert.ok(workspace && workspace.SafeSpawn, 'Workspace must contain a built SafeSpawn fallback');
assert.equal(workspace.SafeSpawn.$className, 'SpawnLocation');
assert.equal(workspace.SafeSpawn.$properties.Enabled, true);
assert.equal(workspace.SafeSpawn.$properties.Neutral, true);
assert.deepEqual(workspace.SafeSpawn.$properties.Position, [0, 6, 0]);

function walk(directory) {
  const result = [];
  for (const name of fs.readdirSync(directory)) {
    const file = path.join(directory, name);
    const stat = fs.statSync(file);
    if (stat.isDirectory()) result.push(...walk(file));
    else result.push(path.relative(root, file));
  }
  return result;
}

const sourceFiles = walk(path.join(root, 'src'));
const allowedPaths = expected.flatMap(([, diskPath]) => [diskPath, diskPath + path.sep]);
for (const file of sourceFiles) {
  assert.ok(
    allowedPaths.some((allowed) => file === allowed || file.startsWith(allowed)),
    `${file} is outside every Rojo-mapped source directory`,
  );
}

for (const required of [
  'src/ServerScriptService/WorldBuilder.server.luau',
  'src/ServerScriptService/Sea/init.server.luau',
  'src/ServerScriptService/Sea/WorldBuilder.luau',
  'src/ServerScriptService/Sea/ToolBuilder.luau',
  'src/ServerScriptService/Sea/ToolGrantService.luau',
  'src/ReplicatedStorage/Sea/Shared/LightingConfig.luau',
  'src/StarterPlayer/StarterPlayerScripts/Sea/init.client.luau',
]) {
  assert.ok(fs.existsSync(path.join(root, required)), `Missing required source path ${required}`);
}

console.log(`Rojo tree paths verified for ${sourceFiles.length} source files.`);
