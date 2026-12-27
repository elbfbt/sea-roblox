--!strict
-- Server-owned underwater steering for an authored shark/stalker model. The
-- model's PrimaryPart must be unanchored and its mesh/rig must face local -Z.

local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)

local PredatorAgent = {}
PredatorAgent.__index = PredatorAgent

function PredatorAgent.new(model: Model, targetPosition: Vector3, options: any?)
	local root = model.PrimaryPart
	if not root then
		model:Destroy()
		return nil
	end
	local settings = options or {}
	root.Anchored = false
	root.Massless = false
	root.CanCollide = true
	root.CanTouch = true
	root.CanQuery = true
	root:SetNetworkOwner(nil)
	local attachment = Instance.new("Attachment")
	attachment.Name = "SeaPredatorControl"
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = root
	local orientation = Instance.new("AlignOrientation")
	orientation.Attachment0 = attachment
	orientation.Mode = Enum.OrientationAlignmentMode.PrimaryAxisAligned
	orientation.PrimaryAxis = Vector3.new(0, 0, -1)
	orientation.SecondaryAxis = Vector3.new(0, 1, 0)
	orientation.Responsiveness = 18
	orientation.MaxTorque = math.max(root.AssemblyMass * 900, 1000)
	orientation.RigidityEnabled = false
	orientation.CFrame = root.CFrame
	orientation.Parent = root
	local self = setmetatable({}, PredatorAgent)
	self.model = model
	self.root = root
	self.force = force
	self.orientation = orientation
	self.attachment = attachment
	self.targetPosition = targetPosition
	self.kind = settings.kind or "shark"
	self.speed = settings.speed or 18
	self.turnSpeed = settings.turnSpeed or 0.7
	self.circleRadius = settings.circleRadius or 28
	self.depth = settings.depth or 8
	self.attackRange = settings.attackRange or 7
	self.nextBumpAt = 0
	self.fleeUntil = 0
	self.createdAt = workspace:GetServerTimeNow()
	self.lifetime = settings.lifetime or 150
	self.onBump = settings.onBump
	self.state = "circle"
	self.dead = false
	return self
end

function PredatorAgent.setTarget(self: any, position: Vector3)
	if SeaMath.isFiniteVector3(position) then
		self.targetPosition = position
	end
end

function PredatorAgent.flee(self: any, fromPosition: Vector3, duration: number?)
	local now = workspace:GetServerTimeNow()
	local away = (self.root.Position - fromPosition)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	self.targetPosition = self.root.Position + away.Unit * 120
	self.fleeUntil = now + (duration or 9)
	self.state = "flee"
end

function PredatorAgent.update(self: any, delta: number, waveField: any, time: number)
	if self.dead or not self.root.Parent then
		return false
	end
	local now = workspace:GetServerTimeNow()
	if now - self.createdAt > self.lifetime then
		return false
	end
	local toTarget = self.targetPosition - self.root.Position
	local distance = toTarget.Magnitude
	local desiredDirection = toTarget.Magnitude > 0.01 and toTarget.Unit or Vector3.new(0, 0, -1)
	if now < self.fleeUntil then
		-- setTarget stores the point away from the flare, so move toward it.
		local away = self.targetPosition - self.root.Position
		if away.Magnitude > 0.01 then
			desiredDirection = away.Unit
		end
		self.state = "flee"
	elseif distance < 45 and now >= self.nextBumpAt then
		self.state = "attack"
	elseif distance < self.circleRadius * 1.6 then
		self.state = "circle"
		local tangent = Vector3.new(-desiredDirection.Z, 0, desiredDirection.X)
		local radial = desiredDirection * SeaMath.clamp((distance - self.circleRadius) / self.circleRadius, -1, 1)
		desiredDirection = (tangent * 0.8 + radial).Unit
	else
		self.state = "approach"
	end
	if desiredDirection.Magnitude < 0.01 then
		desiredDirection = self.root.CFrame.LookVector
	end
	local waveHeight = waveField:heightAt(self.root.Position.X, self.root.Position.Z, time)
	local targetY = waveHeight - self.depth
	-- Keep the predator below the surface even while circling a shallow target.
	desiredDirection = Vector3.new(desiredDirection.X, SeaMath.clamp((targetY - self.root.Position.Y) * 0.08, -0.45, 0.45), desiredDirection.Z).Unit
	local desiredVelocity = desiredDirection * self.speed
	local velocityError = desiredVelocity - self.root.AssemblyLinearVelocity
	local mass = math.max(self.root.AssemblyMass, 1)
	self.force.Force = SeaMath.clampMagnitude(velocityError * mass * 3.5, mass * 85)
	local lookTarget = self.root.Position + desiredDirection * 10
	self.orientation.CFrame = CFrame.lookAt(self.root.Position, lookTarget)
	if self.state == "attack" and distance < self.attackRange then
		self.nextBumpAt = now + 9
		self.state = "retreat"
		if self.onBump then
			self.onBump(self, self.targetPosition)
		end
	end
	return true
end

function PredatorAgent.destroy(self: any)
	if self.dead then
		return
	end
	self.dead = true
	if self.force then
		self.force:Destroy()
	end
	if self.orientation then
		self.orientation:Destroy()
	end
	if self.model then
		self.model:Destroy()
	end
end

return PredatorAgent
