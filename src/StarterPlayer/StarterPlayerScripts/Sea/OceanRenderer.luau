--!strict
-- Client skinned-mesh ocean driver. The authored MeshPart contains Bone objects
-- whose SeaGridX/SeaGridZ attributes (or Grid_X_Z names) identify undisplaced
-- grid coordinates. This is the render counterpart to WaveField:surfaceAtBase;
-- gameplay must always query WaveField:heightAt on a world X/Z position.

local RunService = game:GetService("RunService")

local OceanRenderer = {}
OceanRenderer.__index = OceanRenderer

function OceanRenderer.new(waveField: any, mesh: MeshPart, getTime: () -> number, origin: Vector2?)
	local self = setmetatable({}, OceanRenderer)
	self.waveField = waveField
	self.mesh = mesh
	self.getTime = getTime
	self.origin = origin or Vector2.new(mesh.Position.X, mesh.Position.Z)
	self.bones = {}
	self.interval = 1 / 30
	self.accumulator = 0
	self.connection = nil
	for _, descendant in ipairs(mesh:GetDescendants()) do
		if descendant:IsA("Bone") then
			local x = tonumber(descendant:GetAttribute("SeaGridX"))
			local z = tonumber(descendant:GetAttribute("SeaGridZ"))
			if not x or not z then
				local xs, zs = string.match(descendant.Name, "^Grid_([-+]?%d+)_([-+]?%d+)$")
				x = x or tonumber(xs)
				z = z or tonumber(zs)
			end
			if x and z then
				local reference = descendant.CFrame
				local initialTransform = descendant.Transform
				table.insert(self.bones, {
					bone = descendant,
					x = x,
					z = z,
					reference = reference,
					initialTransform = initialTransform,
					restTransformed = initialTransform * reference,
				})
			end
		end
	end
	if #self.bones == 0 then
		warn("[Sea] Ocean MeshPart has no tagged Bone grid; no vertices will be driven.")
	end
	return self
end

function OceanRenderer.setInterval(self: any, interval: number)
	self.interval = math.max(interval, 1 / 60)
end

-- Call this when the camera crosses a tile boundary. The mesh and its local
-- bone coordinates move together; wave phase remains world-space and seamless.
function OceanRenderer.setTileOrigin(self: any, origin: Vector2)
	local delta = Vector3.new(origin.X - self.origin.X, 0, origin.Y - self.origin.Y)
	self.mesh:PivotTo(CFrame.new(delta) * self.mesh.CFrame)
	self.origin = origin
	self:update()
end

function OceanRenderer.update(self: any)
	local time = self.getTime()
	for _, entry in ipairs(self.bones) do
		local world = self.waveField:surfaceAtBase(self.origin.X + entry.x, self.origin.Y + entry.z, time)
		local localPosition = self.mesh.CFrame:PointToObjectSpace(world)
		-- Bone.Transform is an animated offset relative to Bone.CFrame, not an
		-- absolute local pose. Convert the desired pose back into that offset.
		local desired = CFrame.new(localPosition) * entry.reference.Rotation
		entry.bone.Transform = desired * entry.restTransformed:Inverse() * entry.initialTransform
	end
end

function OceanRenderer.start(self: any)
	if self.connection then
		return
	end
	self.connection = RunService.Heartbeat:Connect(function(_, delta)
		self.accumulator += delta
		if self.accumulator >= self.interval then
			self.accumulator = 0
			self:update()
		end
	end)
end

function OceanRenderer.stop(self: any)
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
end

return OceanRenderer
