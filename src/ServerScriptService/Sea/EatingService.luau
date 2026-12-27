--!strict
-- Authoritative, multi-bite eating. The client supplies only Start/Bite/End
-- intents. Tool identity, equipped state, bite cadence, remaining portions,
-- comfort seating and nutrition integration are checked here.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)
local FoodCatalog = require(game:GetService("ReplicatedStorage").Sea.Shared.FoodCatalog)

local EatingService = {}
EatingService.__index = EatingService

function EatingService.new(actionRemote: RemoteEvent, stateRemote: RemoteEvent, survivalService: any)
	local self = setmetatable({}, EatingService)
	self.actionRemote = actionRemote
	self.stateRemote = stateRemote
	self.survival = survivalService
	self.sessions = {}
	self.digestion = {}
	self.toolBites = {}
	self.started = false
	return self
end

function EatingService._getComfort(self: any, player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not humanoid.Sit or not humanoid.SeatPart then
		return false
	end
	local comfort = humanoid.SeatPart:GetAttribute("SeaComfort")
	return typeof(comfort) == "number" and comfort > 0
end

function EatingService._getRemaining(self: any, tool: Tool, food: any): number
	local authoritative = self.toolBites[tool]
	if type(authoritative) == "number" then
		return SeaMath.clamp(math.floor(authoritative), 0, food.bites)
	end
	local replicated = tool:GetAttribute("BitesRemaining")
	local remaining = type(replicated) == "number" and math.floor(replicated) or food.bites
	remaining = SeaMath.clamp(remaining, 0, food.bites)
	self.toolBites[tool] = remaining
	tool.Destroying:Connect(function()
		self.toolBites[tool] = nil
	end)
	return remaining
end

function EatingService._setRemaining(self: any, tool: Tool, food: any, remaining: number)
	remaining = SeaMath.clamp(math.floor(remaining), 0, food.bites)
	self.toolBites[tool] = remaining
	tool:SetAttribute("BitesRemaining", remaining)
end

function EatingService._validateTool(self: any, player: Player, tool: Tool): (any?, Tool?)
	if not tool or not tool:IsA("Tool") or tool.Parent ~= player.Character then
		return nil, nil
	end
	local foodId = tool:GetAttribute("FoodId")
	if type(foodId) ~= "string" then
		return nil, nil
	end
	local food = FoodCatalog.get(foodId)
	if not food then
		return nil, nil
	end
	return food, tool
end

function EatingService._sendState(self: any, player: Player, session: any?)
	local now = workspace:GetServerTimeNow()
	if session and not session.tool.Parent then
		session.remainingBites = self.toolBites[session.tool] or session.remainingBites or 0
	end
	if not session then
		self.stateRemote:FireClient(player, {
			active = false,
			finished = true,
			completed = false,
			serverTime = now,
		})
		return
	end
	local remaining = session.tool.Parent and self:_getRemaining(session.tool, session.food) or session.remainingBites or 0
	self.stateRemote:FireClient(player, {
		active = session.active,
		finished = session.finished,
		completed = session.completed,
		foodId = session.food.id,
		biteIndex = session.bites,
		bitesTotal = session.totalBites,
		remainingBites = remaining,
		nextBiteAt = session.nextBiteAt,
		serverTime = now,
		comfort = session.comfort,
		tool = session.tool,
	})
end

function EatingService._setLocomotion(self: any, player: Player, session: any, eating: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if eating then
		if session.previousWalkSpeed == nil then
			session.previousWalkSpeed = humanoid.WalkSpeed
		end
		humanoid.WalkSpeed = session.comfort and 0 or 7
	else
		if session.previousWalkSpeed ~= nil then
			humanoid.WalkSpeed = session.previousWalkSpeed
			session.previousWalkSpeed = nil
		end
	end
end

function EatingService._finish(self: any, player: Player, session: any, completed: boolean?)
	if session.finished then
		return
	end
	if not session.remainingBites then
		session.remainingBites = session.totalBites - session.bites
	end
	session.finished = true
	session.active = false
	session.completed = completed == true
	local remaining = session.tool.Parent and self:_getRemaining(session.tool, session.food) or session.remainingBites or 0
	session.remainingBites = remaining
	if session.tool.Parent then
		self:_setRemaining(session.tool, session.food, remaining)
	end
	self:_setLocomotion(player, session, false)
	self.sessions[player] = nil
	self:_sendState(player, session)
	if remaining <= 0 then
		local tool = session.tool
		task.delay(0.2, function()
			if tool.Parent then
				tool:Destroy()
			end
		end)
	end
end

function EatingService._start(self: any, player: Player, tool: Tool)
	local food, validatedTool = self:_validateTool(player, tool)
	if not food or not validatedTool then
		return
	end
	local existing = self.sessions[player]
	if existing then
		self:_finish(player, existing, false)
	end
	local remaining = self:_getRemaining(validatedTool, food)
	if remaining <= 0 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	local session = {
		tool = validatedTool,
		food = food,
		totalBites = food.bites,
		bites = food.bites - remaining,
		remainingBites = remaining,
		active = true,
		finished = false,
		completed = false,
		nextBiteAt = now + food.firstBiteDelay,
		comfort = self:_getComfort(player),
		previousWalkSpeed = nil,
		buffApplied = false,
		finishingAt = nil,
	}
	self.sessions[player] = session
	self:_setLocomotion(player, session, true)
	self:_sendState(player, session)
end

function EatingService._bite(self: any, player: Player, tool: Tool)
	local session = self.sessions[player]
	if not session or not session.active or session.tool ~= tool then
		return
	end
	local now = workspace:GetServerTimeNow()
	-- A small tolerance covers packet scheduling, not macro-speed eating.
	if now + 0.12 < session.nextBiteAt or session.bites >= session.totalBites then
		return
	end
	session.bites += 1
	session.remainingBites = session.totalBites - session.bites
	self:_setRemaining(session.tool, session.food, session.remainingBites)
	local digestion = self.digestion[player]
	if not digestion then
		digestion = { hunger = 0, hydration = 0, health = 0, food = session.food }
		self.digestion[player] = digestion
	end
	local bites = math.max(session.totalBites, 1)
	digestion.hunger += session.food.nutrition.hunger / bites
	digestion.hydration += session.food.nutrition.hydration / bites
	digestion.health += session.food.nutrition.health / bites
	digestion.food = session.food
	if session.food.buff and not session.buffApplied then
		session.buffApplied = true
		self.survival:addBuff(player, session.food.buff.id, session.food.buff.duration)
	end
	if session.bites >= session.totalBites then
		session.active = false
		session.completed = true
		session.finishingAt = now + 0.7
	else
		session.nextBiteAt = now + session.food.biteInterval
	end
	self:_sendState(player, session)
end

function EatingService._end(self: any, player: Player)
	local session = self.sessions[player]
	if session then
		self:_finish(player, session, false)
	end
end

function EatingService._update(self: any, delta: number)
	local now = workspace:GetServerTimeNow()
	for player, session in pairs(self.sessions) do
		if not player.Parent then
			self.sessions[player] = nil
			continue
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or session.tool.Parent ~= character then
			self:_finish(player, session, false)
			continue
		end
		local wasComfort = session.comfort
		session.comfort = self:_getComfort(player)
		if session.comfort ~= wasComfort then
			self:_setLocomotion(player, session, true)
		end
		if session.finishingAt and now >= session.finishingAt then
			self:_finish(player, session, true)
		end
	end
	for player, digestion in pairs(self.digestion) do
		if not player.Parent then
			self.digestion[player] = nil
			continue
		end
		local total = math.abs(digestion.hunger) + math.abs(digestion.hydration) + math.abs(digestion.health)
		if total < 0.0001 then
			self.digestion[player] = nil
			continue
		end
		local comfort = self:_getComfort(player)
		local comfortMultiplier = comfort and (digestion.food.comfortDigestionMultiplier or 1) or 1
		local fraction = math.min(delta / math.max(digestion.food.digestion, 0.1) * comfortMultiplier, 1)
		local hunger = digestion.hunger * fraction
		local hydration = digestion.hydration * fraction
		local health = digestion.health * fraction
		digestion.hunger -= hunger
		digestion.hydration -= hydration
		digestion.health -= health
		self.survival:applyNutrition(player, hunger, hydration, health, comfort and 1.15 or 1)
	end
end

function EatingService.start(self: any)
	if self.started then
		return
	end
	self.started = true
	self.actionRemote.OnServerEvent:Connect(function(player: Player, action: string, tool: Tool)
		if type(action) ~= "string" then
			return
		end
		if action == "Start" then
			self:_start(player, tool)
		elseif action == "Bite" then
			self:_bite(player, tool)
		elseif action == "End" then
			self:_end(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.sessions[player] = nil
		self.digestion[player] = nil
	end)
	RunService.Heartbeat:Connect(function(_, delta)
		self:_update(delta)
	end)
end

return EatingService
