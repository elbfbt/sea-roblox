--!strict
-- Single source of truth for the golden-hour/overcast-storm lighting baseline.
-- All values are authored here, not in client code. applyBaseline is idempotent
-- and can run on the server and again locally after replication.

local LightingConfig = {}

LightingConfig.BASELINE = {
	Technology = Enum.Technology.Future,
	GlobalShadows = true,
	Brightness = 2.2,
	ExposureCompensation = -0.15,
	EnvironmentDiffuseScale = 0.85,
	EnvironmentSpecularScale = 0.95,
	Ambient = Color3.fromRGB(32, 38, 44),
	OutdoorAmbient = Color3.fromRGB(68, 76, 86),
	ClockTime = 17.5,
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
	Transparency = 0.62,
	Reflectance = 0.06,
	WaveSize = 12,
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

function LightingConfig.applyBaseline(lighting: Lighting, terrain: Terrain?)
	local base = LightingConfig.BASELINE
	-- Technology is normally owned by the server bootstrap. Do not let a
	-- client-side replication restriction prevent the rest of the local preset
	-- from being applied.
	local technologyOk = pcall(function()
		lighting.Technology = base.Technology
	end)
	if not technologyOk then
		warn("[Sea] Lighting.Technology is not writable locally; server baseline remains authoritative.")
	end
	lighting.GlobalShadows = base.GlobalShadows
	lighting.Brightness = base.Brightness
	lighting.ExposureCompensation = base.ExposureCompensation
	lighting.EnvironmentDiffuseScale = base.EnvironmentDiffuseScale
	lighting.EnvironmentSpecularScale = base.EnvironmentSpecularScale
	lighting.Ambient = base.Ambient
	lighting.OutdoorAmbient = base.OutdoorAmbient
	lighting.ClockTime = base.ClockTime

	local atmosphere = getOrCreate(lighting, "Atmosphere", "SeaAtmosphere")
	local sky = LightingConfig.ATMOSPHERE
	atmosphere.Density = sky.Density
	atmosphere.Offset = sky.Offset
	atmosphere.Glare = sky.Glare
	atmosphere.Haze = sky.Haze
	atmosphere.Color = sky.Color
	atmosphere.Decay = sky.Decay

	local post = LightingConfig.POST
	local bloom = getOrCreate(lighting, "BloomEffect", "SeaBloom")
	bloom.Enabled = post.Bloom.Enabled
	bloom.Intensity = post.Bloom.Intensity
	bloom.Size = post.Bloom.Size
	bloom.Threshold = post.Bloom.Threshold
	local sunRays = getOrCreate(lighting, "SunRaysEffect", "SeaSunRays")
	sunRays.Enabled = post.SunRays.Enabled
	sunRays.Intensity = post.SunRays.Intensity
	sunRays.Spread = post.SunRays.Spread
	sunRays.TSpread = post.SunRays.TSpread
	local correction = getOrCreate(lighting, "ColorCorrectionEffect", "SeaColorGrade")
	correction.Enabled = post.ColorCorrection.Enabled
	correction.Brightness = post.ColorCorrection.Brightness
	correction.Contrast = post.ColorCorrection.Contrast
	correction.Saturation = post.ColorCorrection.Saturation
	correction.TintColor = post.ColorCorrection.TintColor
	local dof = getOrCreate(lighting, "DepthOfFieldEffect", "SeaDepthOfField")
	dof.Enabled = post.DepthOfField.Enabled
	dof.FarIntensity = post.DepthOfField.FarIntensity
	dof.FocusDistance = post.DepthOfField.FocusDistance
	dof.InFocusRadius = post.DepthOfField.InFocusRadius
	dof.NearIntensity = post.DepthOfField.NearIntensity

	if terrain then
		local water = LightingConfig.TERRAIN_WATER
		terrain.WaterColor = water.Color
		terrain.WaterTransparency = water.Transparency
		terrain.WaterReflectance = water.Reflectance
		terrain.WaterWaveSize = water.WaveSize
		terrain.WaterWaveSpeed = water.WaveSpeed
	end
end

return LightingConfig
