--!strict
-- Applies the shared lighting contract once on the server. Terrain water is
-- optional; when present it uses the same desaturated slate-teal as the ocean.

local LightingConfig = require(game:GetService("ReplicatedStorage").Sea.Shared.LightingConfig)

local EnvironmentService = {}

function EnvironmentService.apply()
	local lighting = game:GetService("Lighting")
	local terrain = workspace:FindFirstChildOfClass("Terrain") :: Terrain?
	LightingConfig.applyBaseline(lighting, terrain)
end

return EnvironmentService
