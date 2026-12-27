--!strict
-- Server-owned physical boats. Hull roots are unanchored and welded by the boat
-- asset; each buoyancy sample is an attachment on that root. Clients may request
-- throttle/steering through a separate crew-checked remote, never set forces.

local RunService = game:GetService("RunService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)
local BoatPhysics = require(game:GetService("ReplicatedStorage").Sea.Shared.BoatPhysics)

local BoatService = {}
BoatService.__index = BoatService

local UP = Vector3.new(0, 1, 0)

function BoatService.new(context: any)
	local self = setmetatable({}, BoatService)
	self.waveField = context.waveField
	self.weatherService = context.weatherService
	self.remote = context.remote
	self.specs = context.specs
	self.boatsFolder = context.boatsFolder
	self.random = context.random or Random.new(context.seed or 1965)
	self.threatService = context.threatService
	self.boats = {}
	self.roots = {}
	self.nextId = 0
	self.accumulator = 0
	self.fixedStep = 1 / 30
	self.started = false
	return self
end

function BoatService._makeAttachment(self: any, root: BasePart, sample: any, index: number): (Attachment, VectorForce)
	local attachment = Instance.new("Attachment")
	attachment.Name = "SeaBuoyancy" .. tostring(index)
	attachment.Position = sample.localPosition
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Name = "SeaBuoyancyForce" .. tostring(index)
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = false
	force.Force = Vector3.zero
	force.Parent = root
	return attachment, force
end

local function findVehicleSeat(model: Model): VehicleSeat?
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("VehicleSeat") then
			return descendant
		end
	end
	return nil
end

function BoatService._bindSeat(self: any, record: any): VehicleSeat?
	if record.seat then
		return record.seat
	end
	local seat = findVehicleSeat(record.model)
	if not seat then
		warn("[Sea] Boat has no VehicleSeat:", record.model.Name)
		return nil
	end
	record.seat = seat
	-- Leave the VehicleSeat's normal client input ownership intact. The server
	-- owns the hull forces; the seat only reports throttle and steering.
	seat:GetPropertyChangedSignal("Throttle"):Connect(function()
		self:setControl(record.id, seat.Throttle, seat.Steer)
	end)
	seat:GetPropertyChangedSignal("Steer"):Connect(function()
		self:setControl(record.id, seat.Throttle, seat.Steer)
	end)
	self:setControl(record.id, seat.Throttle, seat.Steer)
	return seat
end

function BoatService.registerBoat(self: any, model: Model, definition: any?, specId: string?)
	if not model.PrimaryPart then
		warn("[Sea] Boat has no PrimaryPart:", model:GetFullName())
		return nil
	end
	if self.roots[model.PrimaryPart] then
		return self.roots[model.PrimaryPart]
	end
	local id = model:GetAttribute("SeaBoatId")
	if type(id) ~= "string" or id == "" or (self.boats[id] and self.boats[id].root ~= model.PrimaryPart) then
		self.nextId += 1
		id = "boat-" .. tostring(self.nextId)
		model:SetAttribute("SeaBoatId", id)
	end
	local requestedSpec = specId or model:GetAttribute("SeaSpec")
	if type(requestedSpec) ~= "string" then
		requestedSpec = "skiff"
	end
	definition = definition or self.specs[requestedSpec]
	if not definition then
		warn("[Sea] Unknown boat definition for", model.Name)
		return nil
	end
	local root = model.PrimaryPart
	root.Anchored = false
	root.Massless = false
	root.CanCollide = true
	root.CanTouch = true
	root.CanQuery = true
	-- Server physics ownership prevents a seated player from taking ownership of
	-- the hull and disagreeing with the authoritative buoyancy forces.
	root:SetNetworkOwner(nil)
	local state = BoatPhysics.newState(definition)
	local attachments = {}
	local forces = {}
	for index, sample in ipairs(definition.samples) do
		local attachment, force = self:_makeAttachment(root, sample, index)
		table.insert(attachments, attachment)
		table.insert(forces, force)
	end
	local comAttachment = Instance.new("Attachment")
	comAttachment.Name = "SeaBoatControl"
	comAttachment.Parent = root
	local thrust = Instance.new("VectorForce")
	thrust.Name = "SeaEngineAndDrag"
	thrust.Attachment0 = comAttachment
	thrust.RelativeTo = Enum.ActuatorRelativeTo.World
	thrust.ApplyAtCenterOfMass = true
	thrust.Force = Vector3.zero
	thrust.Parent = root
	local torque = Instance.new("Torque")
	torque.Name = "SeaYawDamping"
	torque.Attachment0 = comAttachment
	torque.RelativeTo = Enum.ActuatorRelativeTo.World
	torque.Torque = Vector3.zero
	torque.Parent = root
	local record = {
		id = id,
		model = model,
		root = root,
		definition = definition,
		state = state,
		attachments = attachments,
		forces = forces,
		thrust = thrust,
		torque = torque,
		lastBroadcast = 0,
		leakCooldown = 0,
	}
	self.boats[id] = record
	self.roots[root] = record
	self:_bindSeat(record)
	self:_broadcast(record, true)
	return record
end

-- Create a procedurally assembled playable boat. The model must already be
-- welded to its PrimaryPart; this service adds server buoyancy, ownership and
-- VehicleSeat control binding.
function BoatService.create(self: any, boatId: string, model: Model, definition: any?): any
	if not model.PrimaryPart then
		warn("[Sea] Cannot create boat without PrimaryPart:", model.Name)
		return nil
	end
	if model.Parent ~= self.boatsFolder then
		model.Parent = self.boatsFolder
	end
	model:SetAttribute("SeaBoatId", boatId)
	model:SetAttribute("SeaSpec", "skiff")
	local spec = definition
	if type(spec) == "table" and not spec.samples then
		spec = spec.starter or spec.skiff
	end
	if type(spec) == "string" then
		spec = self.specs[spec]
	end
	if type(spec) ~= "table" then
		spec = self.specs.skiff
	end
	local record = self:registerBoat(model, spec)
	if record then
		self:_bindSeat(record)
	end
	return record
end

function BoatService.registerFromWorkspace(self: any)
	for _, child in ipairs(self.boatsFolder:GetChildren()) do
		if child:IsA("Model") then
			self:registerBoat(child)
		end
	end
end

function BoatService.setControl(self: any, boatId: string, throttle: number, steer: number)
	local record = self.boats[boatId]
	if not record then
		return false
	end
	record.state.throttle = SeaMath.clamp(throttle, -1, 1)
	record.state.steer = SeaMath.clamp(steer, -1, 1)
	return true
end

function BoatService.damageHull(self: any, boatId: string, amount: number, compartmentName: string?)
	local record = self.boats[boatId]
	if not record then
		return
	end
	local target = record.state.compartments[1]
	if compartmentName then
		for _, compartment in ipairs(record.state.compartments) do
			if compartment.name == compartmentName then
				target = compartment
				break
			end
		end
	end
	if not target then
		return
	end
	amount = SeaMath.clamp(SeaMath.isFiniteNumber(amount) and amount or 0, 0, 1)
	target.integrity = SeaMath.clamp(target.integrity - amount, 0, 1)
	target.leakRate = math.max(target.leakRate, amount * 18)
	target.water = SeaMath.clamp(target.water + amount * 45, 0, target.capacity)
	record.state.stress = math.max(record.state.stress, amount)
	if self.threatService then
		self.threatService:reportLeak(boatId, record.root.Position, amount)
	end
end

function BoatService.patch(self: any, boatId: string, compartmentName: string, planks: number)
	local record = self.boats[boatId]
	if not record then
		return false
	end
	planks = SeaMath.clamp(planks, 1, 8)
	for _, compartment in ipairs(record.state.compartments) do
		if compartment.name == compartmentName then
			compartment.integrity = SeaMath.clamp(compartment.integrity + planks * 0.16, 0, 1)
			compartment.leakRate = math.max(compartment.leakRate - planks * 3.2, 0)
			return true
		end
	end
	return false
end

function BoatService.setPump(self: any, boatId: string, active: boolean)
	local record = self.boats[boatId]
	if record then
		record.state.pumpActive = active
		return true
	end
	return false
end

function BoatService.getSnapshot(self: any, record: any)
	local state = record.state
	return {
		id = record.id,
		draft = state.draft,
		heel = state.heelDegrees,
		trim = state.trimDegrees,
		flood = state.floodRatio,
		stress = state.stress,
		speed = state.speed,
		capsized = state.capsized,
		position = record.root.Position,
	}
end

function BoatService.getLeaks(self: any, record: any): { { position: Vector3, severity: number } }
	local leaks = {}
	for _, compartment in ipairs(record.state.compartments) do
		if compartment.leaking and compartment.leakRate > 0.1 then
			table.insert(leaks, {
				position = record.root.Position,
				severity = SeaMath.clamp(compartment.leakRate / 18, 0.1, 1),
			})
		end
	end
	return leaks
end

function BoatService._broadcast(self: any, record: any, force: boolean?)
	local now = workspace:GetServerTimeNow()
	if not force and now - record.lastBroadcast < 0.1 then
		return
	end
	record.lastBroadcast = now
	self.remote:FireAllClients(self:getSnapshot(record))
end

function BoatService._stepBoat(self: any, record: any, delta: number, time: number)
	local root = record.root
	if not root.Parent then
		self.roots[root] = nil
		self.boats[record.id] = nil
		return
	end
	local definition = record.definition
	local state = record.state
	local cframe = root.CFrame
	local linearVelocity = root.AssemblyLinearVelocity
	local angularVelocity = root.AssemblyAngularVelocity
	local mass = math.max(root.AssemblyMass, 1)
	local floodMass = BoatPhysics.getFloodMass(state)
	for index, sample in ipairs(definition.samples) do
		local result = BoatPhysics.computeSample(definition, sample, cframe, linearVelocity, angularVelocity, self.waveField, time)
		-- A hard cap prevents a malformed hull mesh or an extreme wave sample from
		-- producing an unbounded solver impulse.
		local force = math.min(result.force, mass * 90)
		record.forces[index].Force = UP * force
	end
	-- Water in the bilge is a downward load. It also raises draft through the
	-- solver rather than merely changing a HUD number.
	record.thrust.Force = UP * (-floodMass * (definition.gravity or 196.2) * (definition.floodWeightScale or 0.85))
	local forward = cframe.LookVector
	local horizontalVelocity = Vector3.new(linearVelocity.X, 0, linearVelocity.Z)
	local speed = horizontalVelocity.Magnitude
	local throttle = state.throttle
	local engine = definition.engineForce or 0
	local throttleForce = forward * engine * (throttle < 0 and throttle * (definition.reverseFactor or 0.4) or throttle)
	local drag = -horizontalVelocity * (definition.linearDrag or 0.2) * mass
		- horizontalVelocity * speed * (definition.quadraticDrag or 0.004) * mass
	record.thrust.Force += SeaMath.clampMagnitude(throttleForce + drag, mass * 45)
	local steeringAuthority = SeaMath.clamp(speed / 8, 0, 1)
	record.torque.Torque = Vector3.new(0, state.steer * (definition.steerTorque or 0) * steeringAuthority, 0)
		- angularVelocity * (definition.angularDamping or 12) * mass * 0.02
	local waveHeight = self.waveField:heightAt(root.Position.X, root.Position.Z, time)
	state.draft = BoatPhysics.getDraft(definition, root.Position.Y, waveHeight)
	state.heelDegrees, state.trimDegrees = BoatPhysics.getHeelAndTrim(cframe)
	state.speed = speed
	state.stress = BoatPhysics.calculateStress(definition, state, state.heelDegrees)
	local events = BoatPhysics.updateFlooding(
		definition,
		state,
		delta,
		self.weatherService.storm,
		self.weatherService.rogue,
		self.random,
		workspace:GetServerTimeNow()
	)
	record.leakCooldown = math.max(record.leakCooldown - delta, 0)
	for _, event in ipairs(events) do
		if self.threatService and record.leakCooldown <= 0 then
			self.threatService:reportLeak(record.id, root.Position, event.severity)
			record.leakCooldown = 8
		end
	end
	self:_broadcast(record)
end

function BoatService.update(self: any, delta: number)
	if not self.started then
		return
	end
	self.accumulator += math.min(delta, 0.2)
	local time = self.weatherService:getSimulationTime()
	while self.accumulator >= self.fixedStep do
		for _, record in pairs(self.boats) do
			self:_stepBoat(record, self.fixedStep, time)
		end
		self.accumulator -= self.fixedStep
	end
end

function BoatService.start(self: any)
	self.started = true
	self:registerFromWorkspace()
	-- The composition root advances boats after weather in one fixed-step loop.
end

return BoatService
