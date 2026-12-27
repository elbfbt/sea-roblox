--!strict
-- Deterministic, server/client Gerstner spectrum.
--
-- Rendering uses surfaceAtBase() on an undisplaced ocean mesh grid. Gameplay
-- uses heightAt() with a world-space X/Z query. heightAt() solves the horizontal
-- Gerstner displacement with three fixed-point iterations, so boats, bobbers,
-- predators and the visible ocean all use the same surface rather than drifting
-- apart when a wave folds horizontally.

local SeaMath = require(script.Parent.SeaMath)

local WaveField = {}
WaveField.__index = WaveField

export type WaveDefinition = {
	direction: Vector2,
	wavelength: number,
	amplitude: number,
	steepness: number?,
	speed: number?,
	phase: number?,
}

export type CompiledWave = {
	direction: Vector2,
	wavenumber: number,
	amplitude: number,
	steepness: number,
	angularSpeed: number,
	phase: number,
}

export type WaveSample = {
	base: Vector2,
	position: Vector3,
	height: number,
}

local TAU = math.pi * 2
local DEFAULT_SPECTRUM: { WaveDefinition } = {
	{ direction = Vector2.new(1, 0.22), wavelength = 104, amplitude = 1.05, steepness = 0.62, speed = 13, phase = 0.2 },
	{ direction = Vector2.new(-0.38, 1), wavelength = 61, amplitude = 0.62, steepness = 0.48, speed = 9.5, phase = 1.7 },
	{ direction = Vector2.new(0.82, -0.57), wavelength = 34, amplitude = 0.29, steepness = 0.38, speed = 7, phase = 4.1 },
	{ direction = Vector2.new(-0.94, -0.18), wavelength = 19, amplitude = 0.13, steepness = 0.24, speed = 5.2, phase = 2.8 },
}

local function compileWave(definition: WaveDefinition, index: number, seed: number): CompiledWave
	local direction = definition.direction
	local magnitude = direction.Magnitude
	if magnitude < 1e-5 then
		direction = Vector2.new(1, 0)
	else
		direction = direction / magnitude
	end
	local wavelength = math.max(definition.wavelength, 4)
	local speed = math.max(definition.speed or 8, 0.1)
	local phase = definition.phase or ((seed + index * 7919) % 997) / 997 * TAU
	return {
		direction = direction,
		wavenumber = TAU / wavelength,
		amplitude = math.max(definition.amplitude, 0),
		steepness = SeaMath.clamp(definition.steepness or 0.45, 0, 0.9),
		angularSpeed = speed * TAU / wavelength,
		phase = phase,
	}
end

function WaveField.new(seed: number?, spectrum: { WaveDefinition }?): any
	local self = setmetatable({}, WaveField)
	self.seed = seed or 1965
	self.waves = {}
	self.storm = 0
	self.rogue = 0
	local source = spectrum or DEFAULT_SPECTRUM
	for index, definition in ipairs(source) do
		table.insert(self.waves, compileWave(definition, index, self.seed))
	end
	-- Keep the total horizontal Gerstner slope below one even at the maximum
	-- storm scale. Without this normalisation, inverse height queries can fold
	-- over themselves and produce non-physical boat/bobber spikes.
	local horizontalSum = 0
	for _, wave in ipairs(self.waves) do
		horizontalSum += wave.steepness * wave.amplitude
	end
	local horizontalScale = math.min(1, 0.62 / math.max(horizontalSum, 1e-5))
	for _, wave in ipairs(self.waves) do
		wave.steepness *= horizontalScale
	end
	return self
end

function WaveField.setStormIntensity(self: any, intensity: number)
	self.storm = SeaMath.clamp(SeaMath.isFiniteNumber(intensity) and intensity or 0, 0, 1)
end

function WaveField.setRogueIntensity(self: any, intensity: number)
	self.rogue = SeaMath.clamp(SeaMath.isFiniteNumber(intensity) and intensity or 0, 0, 1)
end

function WaveField.getStormIntensity(self: any): number
	return self.storm
end

-- Amplitude is deliberately separate from steepness. Storm raises the sea
-- state without changing the wavelength or phase, so existing objects remain
-- continuous instead of teleporting when weather changes.
function WaveField._waveAmplitude(self: any, wave: CompiledWave): number
	return wave.amplitude * (1 + self.storm * 1.65 + self.rogue * 0.55)
end

-- Horizontal displacement grows more slowly than vertical amplitude. This is a
-- deliberate stability constraint for the iterative inverse query, not a second
-- visual spectrum: every gameplay/render query uses this same function.
function WaveField._horizontalAmplitude(self: any, wave: CompiledWave): number
	return wave.amplitude * (1 + self.storm * 0.35 + self.rogue * 0.15)
end

function WaveField._theta(self: any, wave: CompiledWave, x: number, z: number, time: number): number
	return wave.wavenumber * (wave.direction.X * x + wave.direction.Y * z) - wave.angularSpeed * time + wave.phase
end

-- The render grid calls this. It returns the displaced world position for an
-- undisplaced grid coordinate. The mesh grid should be roughly 4--8 studs per
-- vertex near the camera and coarsen with distance; do not rebuild it per frame.
function WaveField.surfaceAtBase(self: any, baseX: number, baseZ: number, time: number): Vector3
	local x, z = baseX, baseZ
	local height = 0
	for _, wave in ipairs(self.waves) do
		local theta = self:_theta(wave, baseX, baseZ, time)
		local amplitude = self:_waveAmplitude(wave)
		local horizontal = wave.steepness * self:_horizontalAmplitude(wave) * math.cos(theta)
		x += wave.direction.X * horizontal
		z += wave.direction.Y * horizontal
		height += amplitude * math.sin(theta)
	end
	return Vector3.new(x, height, z)
end

function WaveField.heightAtBase(self: any, baseX: number, baseZ: number, time: number): number
	local height = 0
	for _, wave in ipairs(self.waves) do
		local theta = self:_theta(wave, baseX, baseZ, time)
		height += self:_waveAmplitude(wave) * math.sin(theta)
	end
	return height
end

-- Invert P.xz(world) to obtain the base coordinate, then evaluate y. Three
-- iterations are sufficient for the clamped steepness used by this spectrum.
-- The returned base is useful for debug rendering and deterministic foam.
function WaveField.sample(self: any, worldX: number, worldZ: number, time: number): WaveSample
	local baseX, baseZ = worldX, worldZ
	for _ = 1, 3 do
		local dx, dz = 0, 0
		for _, wave in ipairs(self.waves) do
			local theta = self:_theta(wave, baseX, baseZ, time)
			local horizontal = wave.steepness * self:_horizontalAmplitude(wave) * math.cos(theta)
			dx += wave.direction.X * horizontal
			dz += wave.direction.Y * horizontal
		end
		baseX = worldX - dx
		baseZ = worldZ - dz
	end
	local height = self:heightAtBase(baseX, baseZ, time)
	return {
		base = Vector2.new(baseX, baseZ),
		position = Vector3.new(worldX, height, worldZ),
		height = height,
	}
end

function WaveField.heightAt(self: any, worldX: number, worldZ: number, time: number): number
	local baseX, baseZ = worldX, worldZ
	for _ = 1, 3 do
		local dx, dz = 0, 0
		for _, wave in ipairs(self.waves) do
			local theta = self:_theta(wave, baseX, baseZ, time)
			local horizontal = wave.steepness * self:_horizontalAmplitude(wave) * math.cos(theta)
			dx += wave.direction.X * horizontal
			dz += wave.direction.Y * horizontal
		end
		baseX = worldX - dx
		baseZ = worldZ - dz
	end
	return self:heightAtBase(baseX, baseZ, time)
end

-- Used by splash rings, camera spray and optional foam decals. The epsilon is
-- intentionally larger than a single vertex to avoid high-frequency normals.
function WaveField.normalAt(self: any, worldX: number, worldZ: number, time: number): Vector3
	local epsilon = 0.65
	local left = self:heightAt(worldX - epsilon, worldZ, time)
	local right = self:heightAt(worldX + epsilon, worldZ, time)
	local back = self:heightAt(worldX, worldZ - epsilon, time)
	local front = self:heightAt(worldX, worldZ + epsilon, time)
	return Vector3.new(left - right, 2 * epsilon, back - front).Unit
end

function WaveField.getSpectrum(self: any): { CompiledWave }
	return self.waves
end

return WaveField
