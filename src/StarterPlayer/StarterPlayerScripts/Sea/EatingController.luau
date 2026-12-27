--!strict
-- Local eating presentation. The server owns bites and nutrition. This module
-- drives R15 Motor6D poses, optional authored bite meshes, crumbs/steam and
-- spatial chew sounds; cancellation leaves the server-owned portion intact.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)
local FoodCatalog = require(game:GetService("ReplicatedStorage").Sea.Shared.FoodCatalog)

local EatingController = {}
EatingController.__index = EatingController

local function findFoodTool(character: Model?, foodId: string?): Tool?
	if not character then
		return nil
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and (not foodId or child:GetAttribute("FoodId") == foodId) then
			return child
		end
	end
	return nil
end

local function playNamedSound(tool: Tool?, name: string)
	local sound = tool and tool:FindFirstChild(name, true)
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

function EatingController.new(actionRemote: RemoteEvent, stateRemote: RemoteEvent)
	local self = setmetatable({}, EatingController)
	self.actionRemote = actionRemote
	self.stateRemote = stateRemote
	self.session = nil
	self.visual = nil
	self.tool = nil
	self.sentBite = false
	self.renderConnection = nil
	self.version = 0
	self.started = false
	return self
end

function EatingController._getMotor(self: any, character: Model, name: string): Motor6D?
	local motor = character:FindFirstChild(name, true)
	if motor and motor:IsA("Motor6D") then
		return motor
	end
	return nil
end

function EatingController._pauseAnimator(self: any, character: Model): { any }
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return {}
	end
	local paused = {}
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		table.insert(paused, {
			track = track,
			weight = track.Weight,
			speed = track.PlaybackSpeed,
			time = track.Time,
		})
		track:Stop(0)
	end
	return paused
end

function EatingController._beginVisual(self: any, state: any)
	self:_finishVisual()
	self.version += 1
	local player = Players.LocalPlayer
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid then
		return
	end
	local tool = state.tool
	if not tool or not tool:IsA("Tool") then
		tool = findFoodTool(character, state.foodId)
	end
	if not tool then
		return
	end
	local food = FoodCatalog.get(state.foodId)
	local rightShoulder = self:_getMotor(character, "RightShoulder")
	local rightWrist = self:_getMotor(character, "RightWrist")
	local neck = self:_getMotor(character, "Neck")
	local motors = {}
	for _, motor in ipairs({ rightShoulder, rightWrist, neck }) do
		if motor then
			motors[motor] = motor.C0
		end
	end
	if not rightShoulder then
		warn("[Sea] Eating presentation expects an R15 rig with RightShoulder/RightWrist/Neck.")
	end
	local foodVisual = tool:FindFirstChild("FoodVisual", true)
	local stageParts = {}
	for _, child in ipairs(tool:GetDescendants()) do
		if child:IsA("BasePart") and string.match(child.Name, "^Bite%d+$") then
			table.insert(stageParts, child)
		end
	end
	self.tool = tool
	self.visual = {
		character = character,
		humanoid = humanoid,
		tool = tool,
		food = food,
		rightShoulder = rightShoulder,
		rightWrist = rightWrist,
		neck = neck,
		motors = motors,
		pausedTracks = self:_pauseAnimator(character),
		foodVisual = foodVisual and foodVisual:IsA("BasePart") and foodVisual or nil,
		baseFoodSize = foodVisual and foodVisual:IsA("BasePart") and foodVisual.Size or nil,
		stageParts = stageParts,
	}
	self.renderConnection = RunService.RenderStepped:Connect(function()
		self:_render()
	end)
	self:_setFoodStage(state.remainingBites, state.bitesTotal)
end

function EatingController._setFoodStage(self: any, remaining: number?, total: number?)
	if not self.visual then
		return
	end
	remaining = math.max(math.floor(remaining or 0), 0)
	total = math.max(math.floor(total or 1), 1)
	for _, part in ipairs(self.visual.stageParts) do
		local stage = tonumber(string.match(part.Name, "%d+")) or 0
		part.Transparency = stage <= remaining and 0 or 1
		part.CanCollide = false
		part.CanTouch = false
	end
	local visual = self.visual.foodVisual
	if visual and self.visual.baseFoodSize then
		local fraction = math.max(remaining / total, 0.12)
		visual.Size = self.visual.baseFoodSize * Vector3.new(1, 1, fraction)
		visual.CanCollide = false
		visual.CanTouch = false
	end
end

function EatingController._render(self: any)
	if not self.session or not self.visual then
		return
	end
	local visual = self.visual
	local now = workspace:GetServerTimeNow()
	local state = self.session
	local interval = visual.food and visual.food.biteInterval or 1
	local lift = 0
	if state.active and state.nextBiteAt then
		local untilBite = SeaMath.clamp((state.nextBiteAt - now) / interval, 0, 1)
		lift = math.sin((1 - untilBite) * math.pi)
		if not self.sentBite and now >= state.nextBiteAt - 0.02 then
			self.sentBite = true
			self.actionRemote:FireServer("Bite", self.tool)
			playNamedSound(self.tool, "Chew")
			local crumbs = self.tool:FindFirstChild("CrumbsEmitter", true)
			if crumbs and crumbs:IsA("ParticleEmitter") then
				crumbs:Emit(4)
			end
			local steam = self.tool:FindFirstChild("SteamEmitter", true)
			if steam and steam:IsA("ParticleEmitter") then
				steam:Emit(6)
			end
		end
	end
	if visual.rightShoulder then
		visual.rightShoulder.C0 = visual.motors[visual.rightShoulder] * CFrame.Angles(-0.72 * lift, 0, 0.32 * lift)
	end
	if visual.rightWrist then
		visual.rightWrist.C0 = visual.motors[visual.rightWrist] * CFrame.Angles(0.38 * lift, 0, 0)
	end
	if visual.neck then
		local chew = math.sin(now * 17) * 0.028 * lift
		visual.neck.C0 = visual.motors[visual.neck] * CFrame.Angles(chew, 0, 0)
	end
	if state.completed and not state.finished and not visual.swallowed then
		visual.swallowed = true
		playNamedSound(self.tool, "Swallow")
	end
end

function EatingController._finishVisual(self: any)
	if self.renderConnection then
		self.renderConnection:Disconnect()
		self.renderConnection = nil
	end
	local visual = self.visual
	if visual then
		for motor, c0 in pairs(visual.motors) do
			if motor.Parent then
				motor.C0 = c0
			end
		end
		for _, paused in ipairs(visual.pausedTracks) do
			if paused.track and paused.track.Parent then
				paused.track:Play(0, paused.weight, paused.speed)
			end
		end
	end
	self.visual = nil
	self.tool = nil
	self.session = nil
	self.sentBite = false
	self.version += 1
end

function EatingController._onState(self: any, state: any)
	if not state then
		return
	end
	if state.active then
		if not self.session or not self.visual or self.tool ~= state.tool then
			self:_beginVisual(state)
		end
		self.session = state
		self.sentBite = false
		self:_setFoodStage(state.remainingBites, state.bitesTotal)
	elseif state.finished then
		self:_finishVisual()
	end
end

function EatingController.cancel(self: any)
	if self.session and self.tool then
		self.actionRemote:FireServer("End", self.tool)
	end
	self:_finishVisual()
end

function EatingController._watchCharacter(self: any, character: Model?)
	if not character then
		return
	end
	local function watchTool(tool: Tool)
		if tool:GetAttribute("FoodId") then
			tool.Activated:Connect(function()
				if not self.session and self.tool ~= tool then
					self.actionRemote:FireServer("Start", tool)
				end
			end)
			tool.Unequipped:Connect(function()
				if self.tool == tool then
					self:cancel()
				end
			end)
		end
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") then
			watchTool(child)
		end
	end
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			watchTool(child)
		end
	end)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			self:cancel()
		end)
	end
	character.Removing:Connect(function()
		self:cancel()
	end)
end

function EatingController.start(self: any)
	if self.started then
		return
	end
	self.started = true
	self.stateRemote.OnClientEvent:Connect(function(state)
		self:_onState(state)
	end)
	self:_watchCharacter(Players.LocalPlayer.Character)
	Players.LocalPlayer.CharacterAdded:Connect(function(character)
		self:_watchCharacter(character)
	end)
	ContextActionService:BindAction("SeaCancelEating", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			self:cancel()
		end
	end, false, Enum.KeyCode.X, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("SeaCancelEating", "Stop eating")
end

return EatingController
