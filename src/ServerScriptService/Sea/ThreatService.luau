--!strict
-- Server threat director. Noise, blood and leaking hulls are evidence sources;
-- safe-zone checks happen at spawn, and all predator forces/damage are server
-- authoritative. The folder must contain authored models named Shark/Stalker.

local CollectionService = game:GetService("CollectionService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)
local PredatorAgent = require(script.Parent.PredatorAgent)

local ThreatService = {}
ThreatService.__index = ThreatService

function ThreatService.new(context: any)
	local self = setmetatable({}, ThreatService)
	self.waveField = context.waveField
	self.predatorFolder = context.predatorFolder
	self.remote = context.remote
	self.safeZones = context.safeZones or {}
	self.random = context.random or Random.new(context.seed or 1965)
	self.sources = {}
	self.agents = {}
	self.nextSourceId = 0
	self.nextAgentId = 0
	self.maxAgents = context.maxAgents or 6
	self.spawnCooldown = 0
	self.lastCleanup = 0
	self.lastLeakScan = 0
	return self
end

function ThreatService._addSource(self: any, kind: string, position: Vector3, strength: number, duration: number, source: string)
	if not SeaMath.isFiniteVector3(position) or not SeaMath.isFiniteNumber(strength) then
		return
	end
	if #self.sources >= 128 then
		table.remove(self.sources, 1)
	end
	self.nextSourceId += 1
	table.insert(self.sources, {
		id = self.nextSourceId,
		kind = kind,
		position = position,
		strength = SeaMath.clamp(strength, 0, 20),
		expires = workspace:GetServerTimeNow() + math.max(duration, 0.5),
		source = source,
	})
end

function ThreatService.reportNoise(self: any, position: Vector3, loudness: number, duration: number, source: string?)
	self:_addSource("noise", position, loudness, duration, source or "engine")
end

function ThreatService.reportBlood(self: any, position: Vector3, amount: number, duration: number?)
	self:_addSource("blood", position, amount, duration or 20, "fish cleaning")
end

function ThreatService.reportLeak(self: any, boatId: string, position: Vector3, severity: number)
	self:_addSource("leak", position, severity * 8, 18, boatId)
end

function ThreatService.isInSafeZone(self: any, position: Vector3): boolean
	for _, zone in ipairs(self.safeZones) do
		if zone.center and zone.radius then
			local delta = position - zone.center
			if Vector3.new(delta.X, 0, delta.Z).Magnitude <= zone.radius then
				return true
			end
		elseif zone.min and zone.max then
			if position.X >= zone.min.X and position.X <= zone.max.X
				and position.Y >= zone.min.Y and position.Y <= zone.max.Y
				and position.Z >= zone.min.Z and position.Z <= zone.max.Z then
				return true
			end
		end
	end
	return false
end

function ThreatService._findSpawn(self: any, target: Vector3): Vector3?
	local angle = self.random:NextNumber(0, math.pi * 2)
	local distance = self.random:NextNumber(80, 135)
	local candidate = target + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	if self:isInSafeZone(candidate) then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local result = workspace:Raycast(candidate + Vector3.new(0, 30, 0), Vector3.new(0, -300, 0), params)
	local seabed = result and result.Position.Y or -70
	local depth = seabed - candidate.Y
	if depth < 25 then
		return nil
	end
	return Vector3.new(candidate.X, seabed + math.min(18, depth * 0.35), candidate.Z)
end

function ThreatService._spawn(self: any, source: any)
	if #self.agents >= self.maxAgents or self.spawnCooldown > 0 then
		return
	end
	local templateName = source.kind == "blood" and "Stalker" or "Shark"
	local template = self.predatorFolder:FindFirstChild(templateName) or self.predatorFolder:FindFirstChild("Shark")
	if not template then
		return
	end
	local spawn = self:_findSpawn(source.position)
	if not spawn then
		return
	end
	local model = template:Clone()
	model.Parent = workspace
	local selfRef = self
	local agent = PredatorAgent.new(model, source.position, {
		kind = string.lower(template.Name),
		speed = source.kind == "blood" and 22 or 18,
		onBump = function(_, targetPosition)
			if selfRef.boatService then
				local nearestBoat, nearestDistance = nil, math.huge
				for _, boat in pairs(selfRef.boatService.boats) do
					local distance = (boat.root.Position - targetPosition).Magnitude
					if distance < nearestDistance then
						nearestBoat, nearestDistance = boat, distance
					end
				end
				if nearestBoat and nearestDistance < 18 then
					selfRef.boatService:damageHull(nearestBoat.id, 0.12, "Cabin bilge")
				end
			end
			selfRef.remote:FireAllClients({ type = "predatorBump", position = targetPosition })
		end,
	})
	if not agent then
		return
	end
	self.nextAgentId += 1
	agent.id = "predator-" .. tostring(self.nextAgentId)
	table.insert(self.agents, agent)
	self.spawnCooldown = 18
	self.remote:FireAllClients({
		type = "predatorSpawn",
		kind = agent.kind,
		position = spawn,
		source = source.kind,
	})
end

function ThreatService.update(self: any, delta: number, time: number, boats: any?)
	local now = workspace:GetServerTimeNow()
	self.spawnCooldown = math.max(self.spawnCooldown - delta, 0)
	if now - self.lastCleanup > 1 then
		self.lastCleanup = now
		local liveSources = {}
		for _, source in ipairs(self.sources) do
			if source.expires > now then
				table.insert(liveSources, source)
			end
		end
		self.sources = liveSources
	end
	-- Storm/leak detection is deliberately in the same director as predator
	-- attraction: a damaged boat is both a survival problem and a noise/blood cue.
	if boats and now - self.lastLeakScan >= 1 then
		self.lastLeakScan = now
		for _, boat in pairs(boats.boats or boats) do
			for _, leak in ipairs(boats.getLeaks and boats.getLeaks(boats, boat) or {}) do
				if leak.severity > 0.25 then
					self:reportLeak(boat.id, leak.position, leak.severity)
				end
			end
		end
	end
	local liveAgents = {}
	for _, agent in ipairs(self.agents) do
		local nearestSource, nearestScore = nil, -math.huge
		for _, source in ipairs(self.sources) do
			local distance = (source.position - agent.root.Position).Magnitude
			local score = source.strength * (source.kind == "blood" and 1.7 or 1) - distance * 0.025
			if score > nearestScore then
				nearestSource, nearestScore = source, score
			end
		end
		if nearestSource and now >= agent.fleeUntil then
			-- While fleeing, keep the away-from-flare destination instead of
			-- immediately retargeting the predator back onto the evidence source.
			agent:setTarget(nearestSource.position)
		end
		if agent:update(delta, self.waveField, time) then
			table.insert(liveAgents, agent)
		else
			agent:destroy()
		end
	end
	self.agents = liveAgents
	table.sort(self.sources, function(a, b)
		return a.strength > b.strength
	end)
	if #self.sources > 0 then
		self:_spawn(self.sources[1])
	end
end

-- Register the procedural starter shark that WorldBuilder tagged as
-- PredatorAgent. This is separate from the template-driven spawn director so
-- the published place always has a visible patrolling threat on join.
function ThreatService.spawnShark(self: any): any
	for _, model in CollectionService:GetTagged("PredatorAgent") do
		if model:IsA("Model") and model.PrimaryPart then
			for _, existing in ipairs(self.agents) do
				if existing.root == model.PrimaryPart then
					return existing
				end
			end
			local selfRef = self
			local agent = PredatorAgent.new(model, model.PrimaryPart.Position + Vector3.new(-6, 3, -4), {
				kind = "shark",
				speed = 16,
				onBump = function(_, targetPosition)
					if selfRef.boatService then
						local nearestBoat, nearestDistance = nil, math.huge
						for _, boat in pairs(selfRef.boatService.boats) do
							local distance = (boat.root.Position - targetPosition).Magnitude
							if distance < nearestDistance then
								nearestBoat, nearestDistance = boat, distance
							end
						end
						if nearestBoat and nearestDistance < 18 then
							selfRef.boatService:damageHull(nearestBoat.id, 0.08, "Cabin bilge")
						end
					end
					selfRef.remote:FireAllClients({ type = "predatorBump", position = targetPosition })
				end,
			})
			if agent then
				self.nextAgentId += 1
				agent.id = "predator-" .. tostring(self.nextAgentId)
				table.insert(self.agents, agent)
				self.remote:FireAllClients({
					type = "predatorSpawn",
					kind = "shark",
					position = model.PrimaryPart.Position,
					source = "starter",
				})
				return agent
			end
		end
	end
	warn("[Sea] No tagged PredatorAgent model was found for the starter shark.")
	return nil
end

function ThreatService.applyFlare(self: any, position: Vector3, radius: number?, duration: number?)
	if not SeaMath.isFiniteVector3(position) then
		return
	end
	radius = radius or 90
	for _, agent in ipairs(self.agents) do
		if (agent.root.Position - position).Magnitude <= radius then
			agent:flee(position, duration or 9)
		end
	end
end

function ThreatService.clearForPlayer(self: any, player: Player)
	-- Called by a crew-safe-zone or solo reset flow. Existing agents are removed;
	-- future noise still follows the normal safe-zone rules.
	for _, agent in ipairs(self.agents) do
		agent:destroy()
	end
	self.agents = {}
	self.sources = {}
end

return ThreatService
