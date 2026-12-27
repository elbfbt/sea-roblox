--!strict
-- Single source of truth for the golden-hour/overcast-storm lighting baseline.
-- All values are authored here, not in client code. applyBaseline is idempotent
-- and can run on the server and again locally after replication.

local LightingConfig = {}

LightingConfig.BASELINE = {
	-- Lighting.Technology is owned by project.json/default.project.json only.
	-- Runtime scripts must never assign it; Roblox rejects that restricted write.
	GlobalShadows = true,
	Brightness = 2.2,
	ExposureCompensation = -0.15,
	EnvironmentDiffuseScale = 0.85,
	EnvironmentSpecularScale = 0.95,
	Ambient = Color3.fromRGB(32, 38, 44),
	OutdoorAmbient = Color3.fromRGB(68, 76, 86),
	ClockTime = 17.6,
}

LightingConfig.PRESETS = {
	Ultra = { Shadows = true, DepthOfField = true },
	Balanced = { Shadows = true, DepthOfField = true },
	Mobile = { Shadows = true, DepthOfField = false },
}

LightingConfig.ATMOSPHERE = {
	Density = 0.34,
	Offset = 0.15,
	Glare = 0.18,
	Haze = 1.6,
	-- Muted overcast teal, never tropical neon.
	Color = Color3.fromRGB(104, 124, 128),
	-- Warm amber-gray at golden hour.
	Decay = Color3.fromRGB(150, 126, 103),
}

LightingConfig.POST = {
	Bloom = {
		Enabled = true,
		Intensity = 0.25,
		Size = 18,
		Threshold = 1.8,
	},
	SunRays = {
		Enabled = true,
		Intensity = 0.08,
		Spread = 0.65,
		TSpread = 0.65,
	},
	ColorCorrection = {
		Enabled = true,
		Brightness = -0.02,
		Contrast = 0.12,
		Saturation = -0.12,
		TintColor = Color3.fromRGB(232, 224, 214),
	},
	DepthOfField = {
		Enabled = true,
		FarIntensity = 0.12,
		FocusDistance = 65,
		InFocusRadius = 50,
		NearIntensity = 0.04,
	},
}

-- Weather animation may only move inside these bounds. In particular, bloom
-- can never exceed 0.25 or its threshold can never fall below 1.8.
LightingConfig.LIMITS = {
	Brightness = { Min = 1.5, Max = 2.8 },
	ExposureCompensation = { Min = -0.25, Max = -0.08 },
	EnvironmentDiffuseScale = { Min = 0.70, Max = 0.85 },
	EnvironmentSpecularScale = { Min = 0.75, Max = 0.95 },
	AtmosphereDensity = { Min = 0.34, Max = 0.58 },
	AtmosphereHaze = { Min = 1.6, Max = 2.6 },
	BloomIntensity = { Min = 0, Max = 0.25 },
	BloomThreshold = { Min = 1.8, Max = 2.4 },
	SunRaysIntensity = { Min = 0, Max = 0.08 },
	ColorCorrectionBrightness = { Min = -0.04, Max = -0.01 },
	ColorCorrectionContrast = { Min = 0.10, Max = 0.16 },
	ColorCorrectionSaturation = { Min = -0.18, Max = -0.06 },
	DepthOfFieldFarIntensity = { Min = 0, Max = 0.12 },
}

LightingConfig.SKY = {
	StormColor = Color3.fromRGB(76, 88, 92),
	NightColor = Color3.fromRGB(48, 60, 68),
	StormDecay = Color3.fromRGB(112, 105, 96),
	NightDecay = Color3.fromRGB(70, 72, 74),
	NightAmbient = Color3.fromRGB(25, 31, 38),
	NightOutdoorAmbient = Color3.fromRGB(48, 57, 67),
	NightTint = Color3.fromRGB(190, 198, 200),
}

LightingConfig.TERRAIN_WATER = {
	Color = Color3.fromRGB(18, 42, 48),
	Transparency = 0.35,
	Reflectance = 0.85,
	WaveSize = 0.45,
	WaveSpeed = 12,
}

-- Shadowed hero lanterns are intentionally scarce. Non-hero lamps remain
-- shadowless; over-budget lamps are disabled by LanternService.
LightingConfig.LANTERN_BUDGET = {
	PerBoat = 2,
	PerPlot = 4,
	Global = 12,
	AllowNeon = false,
}

local function getOrCreate(parent: Instance, className: string, name: string): any
	local existing = parent:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local instance: any = Instance.new(className)
	instance.Name = name
	instance.Parent = parent
	return instance
end

local function safeSet(instance: Instance, property: string, value: any): boolean
	-- Restricted properties (including any future lighting security changes)
	-- must never abort world construction. Technology is deliberately absent
	-- from this function and from all runtime scripts.
	local ok = pcall(function()
		local target: any = instance
		target[property] = value
	end)
	if not ok then
		warn("[Sea] Could not set " .. instance:GetFullName() .. "." .. property)
	end
	return ok
end
LightingConfig.safeSet = safeSet

function LightingConfig.applyBaseline(lighting: Lighting, terrain: Terrain?)
	local base = LightingConfig.BASELINE
	-- Do not assign Lighting.Technology here. It is set only by the Rojo
	-- project property file, which is the supported publication path.
	safeSet(lighting, "GlobalShadows", base.GlobalShadows)
	safeSet(lighting, "Brightness", base.Brightness)
	safeSet(lighting, "ExposureCompensation", base.ExposureCompensation)
	safeSet(lighting, "EnvironmentDiffuseScale", base.EnvironmentDiffuseScale)
	safeSet(lighting, "EnvironmentSpecularScale", base.EnvironmentSpecularScale)
	safeSet(lighting, "Ambient", base.Ambient)
	safeSet(lighting, "OutdoorAmbient", base.OutdoorAmbient)
	safeSet(lighting, "ClockTime", base.ClockTime)

	local atmosphere = getOrCreate(lighting, "Atmosphere", "SeaAtmosphere")
	local sky = LightingConfig.ATMOSPHERE
	safeSet(atmosphere, "Density", sky.Density)
	safeSet(atmosphere, "Offset", sky.Offset)
	safeSet(atmosphere, "Glare", sky.Glare)
	safeSet(atmosphere, "Haze", sky.Haze)
	safeSet(atmosphere, "Color", sky.Color)
	safeSet(atmosphere, "Decay", sky.Decay)

	local post = LightingConfig.POST
	local bloom = getOrCreate(lighting, "BloomEffect", "SeaBloom")
	safeSet(bloom, "Enabled", post.Bloom.Enabled)
	safeSet(bloom, "Intensity", post.Bloom.Intensity)
	safeSet(bloom, "Size", post.Bloom.Size)
	safeSet(bloom, "Threshold", post.Bloom.Threshold)
	local sunRays = getOrCreate(lighting, "SunRaysEffect", "SeaSunRays")
	safeSet(sunRays, "Enabled", post.SunRays.Enabled)
	safeSet(sunRays, "Intensity", post.SunRays.Intensity)
	safeSet(sunRays, "Spread", post.SunRays.Spread)
	safeSet(sunRays, "TSpread", post.SunRays.TSpread)
	local correction = getOrCreate(lighting, "ColorCorrectionEffect", "SeaColorGrade")
	safeSet(correction, "Enabled", post.ColorCorrection.Enabled)
	safeSet(correction, "Brightness", post.ColorCorrection.Brightness)
	safeSet(correction, "Contrast", post.ColorCorrection.Contrast)
	safeSet(correction, "Saturation", post.ColorCorrection.Saturation)
	safeSet(correction, "TintColor", post.ColorCorrection.TintColor)
	local dof = getOrCreate(lighting, "DepthOfFieldEffect", "SeaDepthOfField")
	safeSet(dof, "Enabled", post.DepthOfField.Enabled)
	safeSet(dof, "FarIntensity", post.DepthOfField.FarIntensity)
	safeSet(dof, "FocusDistance", post.DepthOfField.FocusDistance)
	safeSet(dof, "InFocusRadius", post.DepthOfField.InFocusRadius)
	safeSet(dof, "NearIntensity", post.DepthOfField.NearIntensity)

	if terrain then
		local water = LightingConfig.TERRAIN_WATER
		safeSet(terrain, "WaterColor", water.Color)
		safeSet(terrain, "WaterTransparency", water.Transparency)
		safeSet(terrain, "WaterReflectance", water.Reflectance)
		safeSet(terrain, "WaterWaveSize", water.WaveSize)
		safeSet(terrain, "WaterWaveSpeed", water.WaveSpeed)
	end
end

return LightingConfig
