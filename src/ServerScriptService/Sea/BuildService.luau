--!strict
-- Server-authoritative snapped building. A client sends intent only: template
-- ids, resources, plot permissions, reach, support, clearance and rate are all
-- checked against server-owned models and the shared build catalog.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)
local BuildCatalog = require(game:GetService("ReplicatedStorage").Sea.Shared.BuildCatalog)

local BuildService = {}
BuildService.__index = BuildService

function BuildService.new(context: any)
	local self = setmetatable({}, BuildService)
	self.remote = context.remote
	self.resultRemote = context.resultRemote
	self.plotsFolder = context.plotsFolder
	self.templatesFolder = context.templatesFolder
	self.resourceService = context.resourceService
	self.crewService = context.crewService
	self.waveField = context.waveField
	self.getSimulationTime = context.getSimulationTime or function()
		return workspace:GetServerTimeNow()
	end
	self.lastAction = {}
	self.partCounts = {}
	self.maxPartsPerPlot = context.maxPartsPerPlot or 400
	self.started = false
	return self
end

function BuildService._isBuilder(self: any, player: Player, plot: Model): boolean
	local owner = plot:GetAttribute("OwnerUserId")
	if owner == player.UserId then
		return true
	end
	if self.crewService and self.crewService.canBuild then
		return self.crewService:canBuild(player, plot)
	end
	return false
end

function BuildService._findPlot(self: any, position: Vector3): Model?
	local nearest, nearestDistance = nil, math.huge
	for _, plot in ipairs(self.plotsFolder:GetChildren()) do
		if plot:IsA("Model") and plot.PrimaryPart then
			local distance = (plot:GetPivot().Position - position).Magnitude
			local radius = plot:GetAttribute("BuildRadius") or 90
			if distance <= radius and distance < nearestDistance then
				nearest, nearestDistance = plot, distance
			end
		end
	end
	return nearest
end

function BuildService._getPartCount(self: any, plot: Model): number
	local count = self.partCounts[plot]
	if count ~= nil then
		return count
	end
	count = 0
	for _, descendant in ipairs(plot:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant:GetAttribute("SeaBuild") then
			count += 1
		end
	end
	self.partCounts[plot] = count
	return count
end

function BuildService._canAfford(self: any, player: Player, cost: { [string]: number }): boolean
	if not self.resourceService or not self.resourceService.canAfford then
		return false
	end
	return self.resourceService:canAfford(player, cost)
end

function BuildService._spend(self: any, player: Player, cost: { [string]: number }): boolean
	if self.resourceService and self.resourceService.spend then
		return self.resourceService:spend(player, cost)
	end
	return false
end

function BuildService._isSupported(self: any, cframe: CFrame, definition: any, plot: Model): boolean
	if definition.support == "water" then
		if not self.waveField then
			return false
		end
		local surface = self.waveField:heightAt(cframe.Position.X, cframe.Position.Z, self.getSimulationTime())
		return math.abs(cframe.Position.Y - surface) <= 4
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { plot.PrimaryPart }
	params.IgnoreWater = true
	local origin = cframe.Position - Vector3.new(0, definition.size.Y * 0.5 + 0.1, 0)
	local result = workspace:Raycast(origin, Vector3.new(0, -18, 0), params)
	if not result then
		return false
	end
	return result.Instance:GetAttribute("SeaBuild") == true
		or result.Instance:IsDescendantOf(plot)
		or result.Instance:IsA("Terrain")
end

function BuildService._clear(self: any, cframe: CFrame, definition: any, plot: Model): boolean
	local parts = workspace:GetPartBoundsInBox(cframe, definition.size)
	for _, part in ipairs(parts) do
		if part == plot.PrimaryPart then
			continue
		end
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		-- Characters move and are not structural obstructions. Every existing
		-- build part, including one on this plot, is an obstruction.
		if not humanoid then
			return false
		end
	end
	return true
end

function BuildService._result(self: any, player: Player, ok: boolean, message: string, id: string?)
	self.resultRemote:FireClient(player, { ok = ok, message = message, id = id })
end

function BuildService.place(self: any, player: Player, kind: string, requestedCFrame: CFrame)
	local definition = BuildCatalog.get(kind)
	if not definition or not SeaMath.isFiniteCFrame(requestedCFrame) then
		self:_result(player, false, "Unknown building part.")
		return
	end
	local now = workspace:GetServerTimeNow()
	if now - (self.lastAction[player] or 0) < 0.16 then
		return
	end
	self.lastAction[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		self:_result(player, false, "You need a body to build.")
		return
	end
	local plot = self:_findPlot(requestedCFrame.Position)
	if not plot or not self:_isBuilder(player, plot) then
		self:_result(player, false, "No build permission at this plot.")
		return
	end
	if (root.Position - requestedCFrame.Position).Magnitude > definition.reach then
		self:_result(player, false, "That placement is out of reach.")
		return
	end
	if self:_getPartCount(plot) >= self.maxPartsPerPlot then
		self:_result(player, false, "This plot has reached its structural budget.")
		return
	end
	if not self:_canAfford(player, definition.cost) then
		self:_result(player, false, "Insufficient salvage.")
		return
	end
	local _, yaw, _ = requestedCFrame:ToEulerAngles()
	local position = requestedCFrame.Position
	local snapped = CFrame.new(
		SeaMath.snap(position.X, definition.grid),
		SeaMath.snap(position.Y, definition.grid),
		SeaMath.snap(position.Z, definition.grid)
	) * CFrame.Angles(0, SeaMath.snapAngle(yaw, math.rad(90)), 0)
	if (root.Position - snapped.Position).Magnitude > definition.reach + definition.grid then
		return
	end
	if not self:_isSupported(snapped, definition, plot) or not self:_clear(snapped, definition, plot) then
		self:_result(player, false, "Placement is obstructed or unsupported.")
		return
	end
	local template = self.templatesFolder:FindFirstChild(definition.template)
	if not template or not template:IsA("Model") or not template.PrimaryPart then
		self:_result(player, false, "The structure asset is unavailable.")
		return
	end
	local model = template:Clone()
	model:SetAttribute("SeaBuildId", HttpService:GenerateGUID(false))
	model:PivotTo(snapped)
	model.Parent = plot
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = definition.anchored
			descendant:SetAttribute("SeaBuild", true)
			descendant:SetAttribute("SeaBuildKind", definition.id)
		end
	end
	if not self:_spend(player, definition.cost) then
		model:Destroy()
		self:_result(player, false, "Insufficient salvage.")
		return
	end
	self.partCounts[plot] = self:_getPartCount(plot)
	self:_result(player, true, "Placed " .. definition.id, model:GetAttribute("SeaBuildId"))
end

function BuildService.remove(self: any, player: Player, target: BasePart)
	if not target or not target:IsA("BasePart") or target:GetAttribute("SeaBuild") ~= true then
		return
	end
	local plot = target
	while plot and plot.Parent ~= self.plotsFolder do
		plot = plot.Parent
	end
	if plot == self.plotsFolder then
		plot = nil
	end
	if not plot or not self:_isBuilder(player, plot) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - target.Position).Magnitude > 30 then
		return
	end
	target:Destroy()
	self.partCounts[plot] = nil
	self:_getPartCount(plot)
end

function BuildService.start(self: any)
	if self.started then
		return
	end
	self.started = true
	self.remote.OnServerEvent:Connect(function(player: Player, action: string, ...)
		if action == "Place" then
			local kind, cframe = ...
			if type(kind) == "string" and typeof(cframe) == "CFrame" then
				self:place(player, kind, cframe)
			end
		elseif action == "Remove" then
			local target = ...
			if typeof(target) == "Instance" and target:IsA("BasePart") then
				self:remove(player, target)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		self.lastAction[player] = nil
	end)
end

return BuildService
