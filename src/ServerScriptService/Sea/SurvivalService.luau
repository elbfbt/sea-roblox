--!strict
-- Minimal authoritative survival state. Hunger, hydration, warmth and stamina
-- are replicated attributes; health remains owned by the Humanoid.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)

local SurvivalService = {}
SurvivalService.__index = SurvivalService

function SurvivalService.new()
	local self = setmetatable({}, SurvivalService)
	self.players = {}
	self.accumulator = 0
	self.lastUpdate = 0
	return self
end

function SurvivalService._getState(self: any, player: Player)
	local state = self.players[player]
	if not state then
		state = {
			hunger = 100,
			hydration = 100,
			warmth = 100,
			stamina = 100,
			buffs = {},
			lastComfort = 0,
		}
		self.players[player] = state
	end
	return state
end

function SurvivalService.start(self: any)
	Players.PlayerRemoving:Connect(function(player)
		self.players[player] = nil
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		self:_getState(player)
	end
	RunService.Heartbeat:Connect(function(_, delta)
		self:_update(delta)
	end)
end

function SurvivalService._getCharacter(player: Player): (Model?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return character, humanoid
end

function SurvivalService._publish(self: any, player: Player, state: any)
	player:SetAttribute("SeaHunger", state.hunger)
	player:SetAttribute("SeaHydration", state.hydration)
	player:SetAttribute("SeaWarmth", state.warmth)
	player:SetAttribute("SeaStamina", state.stamina)
end

function SurvivalService._update(self: any, delta: number)
	-- One simulation tick per second avoids changing attributes every frame.
	self.accumulator += delta
	if self.accumulator < 1 then
		return
	end
	local step = self.accumulator
	self.accumulator = 0
	local now = workspace:GetServerTimeNow()
	for _, player in ipairs(Players:GetPlayers()) do
		local state = self:_getState(player)
		local _, humanoid = self:_getCharacter(player)
		if humanoid and humanoid.Health > 0 then
			state.hunger = SeaMath.clamp(state.hunger - step * 0.075, 0, 100)
			state.hydration = SeaMath.clamp(state.hydration - step * 0.095, 0, 100)
			local warmthDrain = 0.018 + (100 - state.warmth) * 0.0005
			if state.buffs["Warm meal"] and state.buffs["Warm meal"] > now then
				warmthDrain -= 0.012
			end
			state.warmth = SeaMath.clamp(state.warmth - warmthDrain * step, 0, 100)
			local staminaRegen = state.hunger > 15 and 1.4 or 0.25
			if state.buffs["Ration"] and state.buffs["Ration"] > now then
				staminaRegen += 0.45
			end
			state.stamina = SeaMath.clamp(state.stamina + staminaRegen * step, 0, 100)
			if state.hunger <= 0 or state.hydration <= 0 then
				humanoid:TakeDamage(step * 0.35)
			elseif state.warmth <= 0 then
				humanoid:TakeDamage(step * 0.18)
			end
		end
		for id, expiry in pairs(state.buffs) do
			if expiry <= now then
				state.buffs[id] = nil
			end
		end
		self:_publish(player, state)
	end
end

-- Called by EatingService with already digested nutrition. Nothing here is an
-- instant heal button: the caller supplies a small, time-integrated increment.
function SurvivalService.applyNutrition(
	self: any,
	player: Player,
	hunger: number,
	hydration: number,
	health: number,
	comfortMultiplier: number?
)
	local state = self:_getState(player)
	state.hunger = SeaMath.clamp(state.hunger + hunger, 0, 100)
	state.hydration = SeaMath.clamp(state.hydration + hydration, 0, 100)
	local _, humanoid = self:_getCharacter(player)
	if humanoid and humanoid.Health > 0 then
		local multiplier = comfortMultiplier or 1
		humanoid.Health = SeaMath.clamp(humanoid.Health + math.max(health, 0) * multiplier, 0, humanoid.MaxHealth)
	end
	self:_publish(player, state)
end

function SurvivalService.addBuff(self: any, player: Player, id: string, duration: number)
	local state = self:_getState(player)
	state.buffs[id] = workspace:GetServerTimeNow() + math.max(duration, 0)
end

function SurvivalService.getState(self: any, player: Player)
	return self:_getState(player)
end

return SurvivalService
