-- Grants the starter loadout on join and on every respawn. Tools are created
-- by the server so a client cannot choose an arbitrary starting inventory.
local ToolBuilder = require(script.Parent.ToolBuilder)
local Players = game:GetService("Players")

local ToolGrantService = {}

local function hasTool(player: Player, name: string): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack and backpack:FindFirstChild(name) then
		return true
	end
	local character = player.Character
	return character ~= nil and character:FindFirstChild(name) ~= nil
end

local function grant(player: Player)
	task.spawn(function()
		local character = player.Character or player.CharacterAdded:Wait()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid then
			warn("[Sea] Starter tools skipped: character has no Humanoid.")
			return
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not backpack then
			backpack = player:WaitForChild("Backpack", 10)
		end
		if not backpack then
			warn("[Sea] Starter tools skipped: Backpack is unavailable.")
			return
		end

		if not hasTool(player, "FishingRod") then
			local rod = ToolBuilder.createFishingRod()
			rod.Parent = backpack
		end
		if not hasTool(player, "CookedFish") then
			local fish = ToolBuilder.createCookedFish(3)
			fish.Parent = backpack
		end
	end)
end

function ToolGrantService.start()
	Players.PlayerAdded:Connect(grant)
	for _, player in Players:GetPlayers() do
		grant(player)
	end
end

return ToolGrantService
