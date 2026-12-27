--!strict
-- Minimal touch-friendly fishing input. Tapping the equipped rod casts; after
-- the server sends Bite, the next tap reels. No HUD panel or external asset.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local FishingController = {}
FishingController.__index = FishingController

function FishingController.new(actionRemote: RemoteEvent)
	local self = setmetatable({}, FishingController)
	self.remote = actionRemote
	self.waiting = false
	self.tool = nil
	self.started = false
	return self
end

local function notify(text: string)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Fishing",
			Text = text,
			Duration = 2.5,
		})
	end)
end

function FishingController._equip(self: any, tool: Tool)
	if not tool:IsA("Tool") or tool.Name ~= "FishingRod" then
		return
	end
	self.tool = tool
	self.waiting = false
	tool.Activated:Connect(function()
		if self.waiting then
			self.waiting = false
			self.remote:FireServer("Reel")
		else
			self.remote:FireServer("Cast")
		end
	end)
	tool.AncestryChanged:Connect(function()
		if self.tool == tool and tool.Parent ~= Players.LocalPlayer.Character then
			self.tool = nil
			self.waiting = false
		end
	end)
end

function FishingController.start(self: any)
	if self.started then
		return
	end
	self.started = true
	local player = Players.LocalPlayer

	local function bindCharacter(character: Model)
		character.ChildAdded:Connect(function(child)
			if child:IsA("Tool") and child.Name == "FishingRod" then
				self:_equip(child)
			end
		end)
		local existing = character:FindFirstChild("FishingRod")
		if existing and existing:IsA("Tool") then
			self:_equip(existing)
		end
	end

	if player.Character then
		bindCharacter(player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)

	self.remote.OnClientEvent:Connect(function(event: string, payload: any)
		if event == "Bite" then
			self.waiting = true
		elseif event == "Notify" and type(payload) == "string" then
			notify(payload)
		end
	end)
end

return FishingController
