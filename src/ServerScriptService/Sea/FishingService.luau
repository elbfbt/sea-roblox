--!strict
-- Minimal self-contained fishing loop. A player taps the rod to cast, waits
-- for the server-side bite, then taps again to reel. No external asset or
-- Studio-authored fishing system is required.
local Players = game:GetService("Players")
local ToolBuilder = require(script.Parent.ToolBuilder)

local FishingService = {}
FishingService.__index = FishingService

function FishingService.new(actionRemote: RemoteEvent)
	local self = setmetatable({}, FishingService)
	self.remote = actionRemote
	self.sessions = {}
	self.random = Random.new(1965)
	self.started = false
	return self
end

function FishingService._tool(player: Player): Tool?
	local character = player.Character
	if not character then
		return nil
	end
	local tool = character:FindFirstChild("FishingRod")
	if tool and tool:IsA("Tool") then
		return tool
	end
	return nil
end

function FishingService._notify(self: any, player: Player, text: string)
	self.remote:FireClient(player, "Notify", text)
end

function FishingService._grantFish(player: Player): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return false
	end
	local fish = ToolBuilder.createCookedFish(3)
	fish.Parent = backpack
	return true
end

function FishingService._cast(self: any, player: Player)
	local tool = self:_tool(player)
	if not tool then
		self:_notify(player, "Equip the fishing rod first.")
		return
	end
	local uses = math.max(math.floor(tool:GetAttribute("UsesRemaining") or 0), 0)
	if uses <= 0 then
		self:_notify(player, "The rod is worn out.")
		return
	end
	local session = self.sessions[player]
	if session and session.waiting then
		self:_notify(player, "Wait for the bite.")
		return
	end
	if session and session.bite then
		self:_notify(player, "A fish is on the line — reel it in.")
		return
	end

	self.sessions[player] = { tool = tool, waiting = true, bite = false }
	tool.ToolTip = "Waiting for a bite..."
	local token = self.sessions[player]
	task.delay(self.random:NextNumber(2.2, 4.0), function()
		if self.sessions[player] ~= token or not token.waiting then
			return
		end
		if tool.Parent ~= player.Character then
			self.sessions[player] = nil
			return
		end
		token.waiting = false
		token.bite = true
		tool.ToolTip = "Bite! Tap to reel."
		self.remote:FireClient(player, "Bite")
		self:_notify(player, "A fish is on the line — tap to reel.")
	end)
end

function FishingService._reel(self: any, player: Player)
	local tool = self:_tool(player)
	local session = self.sessions[player]
	if not tool then
		self:_notify(player, "Equip the fishing rod first.")
		return
	end
	if not session or not session.bite or session.tool ~= tool then
		self:_notify(player, "Nothing yet — wait for the bite.")
		return
	end

	self.sessions[player] = nil
	local uses = math.max(math.floor(tool:GetAttribute("UsesRemaining") or 0) - 1, 0)
	tool:SetAttribute("UsesRemaining", uses)
	local serverOnly = tool:FindFirstChild("ServerOnly")
	if serverOnly then
		local usesValue = serverOnly:FindFirstChild("UsesRemaining")
		if usesValue and usesValue:IsA("IntValue") then
			usesValue.Value = uses
		end
	end
	tool.ToolTip = uses > 0 and "Cast, wait for the bite, and reel in a meal." or "The rod is worn out."
	if self:_grantFish(player) then
		self:_notify(player, "Caught a cooked fish.")
	else
		self:_notify(player, "Your backpack is unavailable.")
	end
end

function FishingService.start(self: any)
	if self.started then
		return
	end
	self.started = true
	self.remote.OnServerEvent:Connect(function(player: Player, action: string)
		if action == "Cast" then
			self:_cast(player)
		elseif action == "Reel" then
			self:_reel(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.sessions[player] = nil
	end)
end

return FishingService
