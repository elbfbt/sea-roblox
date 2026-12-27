--!strict
-- Cheap local light shafts and optional authored particle textures. Beams are
-- camera-relative, so they do not consume shadow casters or require a second
-- ocean simulation. World-space cabin/mast shafts can use createGodRay().

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local VolumetricsController = {}
VolumetricsController.__index = VolumetricsController

local function makeAttachment(parent: Instance, name: string, position: Vector3): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = position
	attachment.Parent = parent
	return attachment
end

function VolumetricsController.createGodRay(attachment0: Attachment, attachment1: Attachment, assets: any?)
	local beam = Instance.new("Beam")
	beam.Attachment0 = attachment0
	beam.Attachment1 = attachment1
	beam.Width0 = 0.65
	beam.Width1 = 4.5
	beam.FaceCamera = true
	beam.LightEmission = 0.22
	beam.LightInfluence = 0
	beam.Segments = 12
	beam.Color = ColorSequence.new(Color3.fromRGB(150, 170, 174))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.92),
		NumberSequenceKeypoint.new(0.45, 0.72),
		NumberSequenceKeypoint.new(1, 0.98),
	})
	if assets and assets.BeamTexture then
		beam.Texture = assets.BeamTexture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureSpeed = 0.08
	end
	beam.Parent = attachment0.Parent
	return beam
end

function VolumetricsController.new(assets: any?)
	local self = setmetatable({}, VolumetricsController)
	self.assets = assets or {}
	self.underwater = false
	self.storm = 0
	self.daylight = 1
	self.started = false
	return self
end

function VolumetricsController._buildCameraRig(self: any, camera: Camera)
	local rig = Instance.new("Part")
	rig.Name = "SeaVolumetricRig"
	rig.Size = Vector3.new(1, 1, 1)
	rig.Transparency = 1
	rig.Anchored = true
	rig.CanCollide = false
	rig.CanTouch = false
	rig.CanQuery = false
	rig.CastShadow = false
	rig.Massless = true
	rig.Parent = camera
	local beams = {}
	for index, offset in ipairs({
		Vector3.new(-10, 10, -14),
		Vector3.new(4, 13, -24),
		Vector3.new(15, 8, -38),
	}) do
		local a = makeAttachment(rig, "RayA" .. index, offset)
		local b = makeAttachment(rig, "RayB" .. index, offset + Vector3.new(-3, -18, -5))
		table.insert(beams, self.createGodRay(a, b, self.assets))
	end
	self.rig = rig
	self.beams = beams
	if self.assets.MistTexture then
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "SeaMist"
		mist.Texture = self.assets.MistTexture
		mist.Rate = 2
		mist.Lifetime = NumberRange.new(5, 9)
		mist.Speed = NumberRange.new(0.2, 0.8)
		mist.SpreadAngle = Vector2.new(180, 180)
		mist.Size = NumberSequence.new(12)
		mist.Transparency = NumberSequence.new(0.88)
		mist.LightEmission = 0.15
		mist.Parent = rig
		self.mist = mist
	end
	if self.assets.MarineSnowTexture then
		local snow = Instance.new("ParticleEmitter")
		snow.Name = "SeaMarineSnow"
		snow.Texture = self.assets.MarineSnowTexture
		snow.Rate = 5
		snow.Lifetime = NumberRange.new(8, 14)
		snow.Speed = NumberRange.new(-0.8, -0.3)
		snow.SpreadAngle = Vector2.new(180, 180)
		snow.Size = NumberSequence.new(0.12)
		snow.Transparency = NumberSequence.new(0.62)
		snow.Enabled = false
		snow.Parent = rig
		self.snow = snow
	end
end

function VolumetricsController.setUnderwater(self: any, underwater: boolean)
	if self.underwater == underwater then
		return
	end
	self.underwater = underwater
	for _, beam in ipairs(self.beams or {}) do
		beam.Color = ColorSequence.new(underwater and Color3.fromRGB(58, 102, 112) or Color3.fromRGB(150, 170, 174))
		beam.LightEmission = underwater and 0.12 or 0.22
		beam.Enabled = not underwater or self.daylight > 0.04
	end
	if self.snow then
		self.snow.Enabled = underwater
	end
	if self.mist then
		self.mist.Enabled = not underwater
	end
end

function VolumetricsController.setWeather(self: any, storm: number, daylight: number)
	self.storm = storm
	self.daylight = daylight
	for _, beam in ipairs(self.beams or {}) do
		beam.LightEmission = (self.underwater and 0.1 or 0.16) + daylight * (self.underwater and 0.12 or 0.24) * (1 - storm * 0.45)
		beam.Enabled = daylight > 0.025 or self.underwater
	end
	if self.mist then
		self.mist.Rate = 1 + storm * 4
	end
end

function VolumetricsController.start(self: any)
	if self.started then
		return
	end
	self.started = true
	local camera = workspace.CurrentCamera
	if camera then
		self:_buildCameraRig(camera)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if self.rig then
			self.rig:Destroy()
		end
		local camera = workspace.CurrentCamera
		if camera then
			self:_buildCameraRig(camera)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera and self.rig then
			self.rig.CFrame = camera.CFrame * CFrame.new(0, 0, -1)
		end
	end)
end

function VolumetricsController.destroy(self: any)
	if self.rig then
		self.rig:Destroy()
		self.rig = nil
	end
	self.started = false
end

return VolumetricsController
