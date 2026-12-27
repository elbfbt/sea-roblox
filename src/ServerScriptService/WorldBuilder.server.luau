--!strict
-- Top-level server Script, explicitly mapped in default.project.json. It runs
-- before players can join and builds the native primitive world. The Sea.init
-- composition root also calls the idempotent builder before registering boats
-- and predators, so this script is the guaranteed early entry point.
print("[WORLD] Building...")

local WorldBuilder = require(script.Parent:WaitForChild("Sea"):WaitForChild("WorldBuilder"))
WorldBuilder.buildAll(workspace)

print("[WORLD] Ready")
