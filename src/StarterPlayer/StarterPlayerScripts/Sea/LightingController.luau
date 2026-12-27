--!strict
-- Client presentation only. The shared LightingConfig owns exact baseline
-- values and hard limits; this controller only interpolates inside those limits.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)
local LightingConfig = require(game:GetService("ReplicatedStorage").Sea.Shared.LightingConfig)

local LightingController = {}
LightingController.__index = LightingController

local function clamp(value: number, lower: number, upper: number): number
	return math.max(lower, math.min(upper, value))
end

local function daylightAt(timeOfDay: number): number
	local sunHeight = math.sin((timeOfDay - 6) / 24 * math.pi * 2)
	return SeaMath.smoothstep(-0.12, 0.28, sunHeight)
end

function LightingController.new(remote: RemoteEvent, presetName: string?, waveField: any?)
	local self = setmetatable({}, LightingController)
	self.remote = remote
	self.waveField = waveField
	self.presetName = LightingConfig.PRESETS[presetName or ""] and presetName or "Balanced"
	self.preset = LightingConfig.PRESETS[self.presetName]
	self.state = nil
	self.storm = 0
	self.rogue = 0
	self.daylight = daylightAt(LightingConfig.BASELINE.ClockTime)
	self.started = false
	return self
end

function LightingController.setPreset(self: any, presetName: string)
	self.presetName = LightingConfig.PRESETS[presetName] and presetName or "Balanced"
	self.preset = LightingConfig.PRESETS[self.presetName]
	if self.state then
		self:_render(self.state)
	else
		local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
		if dof then
			dof.Enabled = self.preset.DepthOfField
		end
	end
end

function LightingController._setup(self: any)
	-- Server bootstrap normally owns the replicated baseline. Applying it locally
	-- as well makes a standalone Studio open deterministic and idempotent.
	LightingConfig.applyBaseline(Lighting, nil)
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = self.preset.DepthOfField
	end
	Lighting.GlobalShadows = self.preset.Shadows
end

function LightingController.applyWeather(self: any, state: any)
	self.state = state
	if self.waveField then
		self.waveField:setStormIntensity(state.storm or 0)
		self.waveField:setRogueIntensity(state.rogue or 0)
	end
	self:_render(state)
end

function LightingController._render(self: any, state: any)
	local base = LightingConfig.BASELINE
	local limits = LightingConfig.LIMITS
	local post = LightingConfig.POST
	local sky = LightingConfig.SKY
	local storm = clamp(self.storm, 0, 1)
	local daylight = clamp(self.daylight, 0, 1)
	local night = 1 - daylight

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = clamp(0.34 + storm * 0.19, limits.AtmosphereDensity.Min, limits.AtmosphereDensity.Max)
		atmosphere.Offset = LightingConfig.ATMOSPHERE.Offset
		atmosphere.Glare = LightingConfig.ATMOSPHERE.Glare
		atmosphere.Haze = clamp(1.6 + storm * 0.8, limits.AtmosphereHaze.Min, limits.AtmosphereHaze.Max)
		atmosphere.Color = LightingConfig.ATMOSPHERE.Color:Lerp(sky.StormColor, storm):Lerp(sky.NightColor, night * 0.35)
		atmosphere.Decay = LightingConfig.ATMOSPHERE.Decay:Lerp(sky.StormDecay, storm):Lerp(sky.NightDecay, night * 0.35)
	end

	Lighting.Brightness = clamp(SeaMath.lerp(base.Brightness, 1.7, storm) * SeaMath.lerp(1, 0.82, night), limits.Brightness.Min, limits.Brightness.Max)
	Lighting.ExposureCompensation = clamp(base.ExposureCompensation - storm * 0.06 - night * 0.02, limits.ExposureCompensation.Min, limits.ExposureCompensation.Max)
	Lighting.EnvironmentDiffuseScale = clamp(SeaMath.lerp(base.EnvironmentDiffuseScale, 0.70, storm), limits.EnvironmentDiffuseScale.Min, limits.EnvironmentDiffuseScale.Max)
	Lighting.EnvironmentSpecularScale = clamp(SeaMath.lerp(base.EnvironmentSpecularScale, 0.78, storm), limits.EnvironmentSpecularScale.Min, limits.EnvironmentSpecularScale.Max)
	Lighting.Ambient = base.Ambient:Lerp(sky.NightAmbient, night * 0.35)
	Lighting.OutdoorAmbient = base.OutdoorAmbient:Lerp(sky.NightOutdoorAmbient, night * 0.35)
	Lighting.GlobalShadows = self.preset.Shadows

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Enabled = daylight > 0.02
		sunRays.Intensity = clamp(post.SunRays.Intensity * daylight * (1 - storm * 0.45), limits.SunRaysIntensity.Min, limits.SunRaysIntensity.Max)
		sunRays.Spread = post.SunRays.Spread
		sunRays.TSpread = post.SunRays.TSpread
	end

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = true
		bloom.Intensity = clamp(post.Bloom.Intensity * (1 - storm * 0.35), limits.BloomIntensity.Min, limits.BloomIntensity.Max)
		bloom.Size = post.Bloom.Size
		bloom.Threshold = clamp(post.Bloom.Threshold + storm * 0.2, limits.BloomThreshold.Min, limits.BloomThreshold.Max)
	end

	local correction = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if correction then
		correction.Enabled = true
		correction.Brightness = clamp(post.ColorCorrection.Brightness - storm * 0.015 - night * 0.005, limits.ColorCorrectionBrightness.Min, limits.ColorCorrectionBrightness.Max)
		correction.Contrast = clamp(post.ColorCorrection.Contrast + storm * 0.03, limits.ColorCorrectionContrast.Min, limits.ColorCorrectionContrast.Max)
		correction.Saturation = clamp(post.ColorCorrection.Saturation - storm * 0.04, limits.ColorCorrectionSaturation.Min, limits.ColorCorrectionSaturation.Max)
		correction.TintColor = post.ColorCorrection.TintColor:Lerp(sky.NightTint, night * 0.35)
	end

	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = self.preset.DepthOfField and storm < 0.85
		dof.FarIntensity = clamp(post.DepthOfField.FarIntensity, limits.DepthOfFieldFarIntensity.Min, limits.DepthOfFieldFarIntensity.Max)
		dof.FocusDistance = post.DepthOfField.FocusDistance
		dof.InFocusRadius = post.DepthOfField.InFocusRadius
		dof.NearIntensity = post.DepthOfField.NearIntensity
	end
end

function LightingController.start(self: any)
	if self.started then
		return
	end
	self.started = true
	self:_setup()
	self.remote.OnClientEvent:Connect(function(state)
		self:applyWeather(state)
	end)
	RunService.Heartbeat:Connect(function(_, delta)
		local state = self.state
		if not state then
			return
		end
		self.storm = SeaMath.damp(self.storm, state.storm or 0, 1.2, delta)
		self.rogue = SeaMath.damp(self.rogue, state.rogue or 0, 1.8, delta)
		local elapsed = math.max(workspace:GetServerTimeNow() - (state.serverTime or workspace:GetServerTimeNow()), 0)
		local timeOfDay = ((state.timeOfDay or 17.6) + elapsed / math.max(state.dayLength or 1200, 1) * 24) % 24
		Lighting.ClockTime = timeOfDay
		self.daylight = SeaMath.damp(self.daylight, daylightAt(timeOfDay), 2, delta)
		if self.waveField then
			self.waveField:setStormIntensity(self.storm)
			self.waveField:setRogueIntensity(self.rogue)
		end
		self:_render(state)
	end)
end

return LightingController
