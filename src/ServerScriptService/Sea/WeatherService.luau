--!strict
-- Server weather authority. Clients receive a small state packet, then evaluate
-- the same wave field from workspace:GetServerTimeNow(); no per-frame wave remote.

local RunService = game:GetService("RunService")
local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)

local WeatherService = {}
WeatherService.__index = WeatherService

function WeatherService.new(remote: RemoteEvent, waveField: any, seed: number, soloIntensity: number?)
	local self = setmetatable({}, WeatherService)
	self.remote = remote
	self.waveField = waveField
	self.seed = seed
	self.epoch = workspace:GetServerTimeNow()
	self.elapsed = 0
	self.dayLength = 1200
	self.timeOfDay = 17.5
	self.storm = 0
	self.targetStorm = 0
	self.rogue = 0
	self.wind = 0.12
	self.soloIntensity = soloIntensity or 1
	self.lastBroadcast = 0
	self.started = false
	return self
end

function WeatherService.getSimulationTime(self: any): number
	return workspace:GetServerTimeNow() - self.epoch
end

function WeatherService.setSoloIntensity(self: any, intensity: number)
	self.soloIntensity = SeaMath.clamp(intensity, 0, 2)
end

function WeatherService._evaluate(self: any, elapsed: number): (number, number, number)
	-- Smooth, deterministic weather fronts. The low-frequency term makes a
	-- squall last long enough to plan around; the high-frequency term adds gusts.
	local phase = elapsed / 190 + (self.seed % 1000) * 0.0007
	local front = 0.5 + 0.5 * math.sin(phase * math.pi * 2)
	local gust = 0.5 + 0.5 * math.sin(elapsed / 37 + 1.7)
	local raw = SeaMath.clamp((front * 0.78 + gust * 0.22 - 0.49) / 0.38, 0, 1)
	local storm = raw * self.soloIntensity
	local roguePulse = math.sin(elapsed / 13.5 + 0.8) * math.sin(elapsed / 41 + 2.2)
	local rogue = storm > 0.66 and SeaMath.smoothstep(0.58, 0.91, roguePulse) or 0
	local wind = SeaMath.clamp(0.08 + storm * 0.82 + rogue * 0.1, 0, 1)
	return storm, rogue, wind
end

function WeatherService.update(self: any, delta: number)
	if not self.started then
		return
	end
	self.elapsed += math.max(delta, 0)
	self.timeOfDay = (17.5 + self.elapsed / self.dayLength * 24) % 24
	local targetStorm, targetRogue, targetWind = self:_evaluate(self.elapsed)
	self.targetStorm = targetStorm
	self.storm = SeaMath.damp(self.storm, targetStorm, 0.7, delta)
	self.rogue = SeaMath.damp(self.rogue, targetRogue, 2.2, delta)
	self.wind = SeaMath.damp(self.wind, targetWind, 0.8, delta)
	self.waveField:setStormIntensity(self.storm)
	self.waveField:setRogueIntensity(self.rogue)
	local now = workspace:GetServerTimeNow()
	if now - self.lastBroadcast >= 0.25 then
		self:broadcast()
	end
end

function WeatherService.getState(self: any)
	return {
		epoch = self.epoch,
		serverTime = workspace:GetServerTimeNow(),
		timeOfDay = self.timeOfDay,
		dayLength = self.dayLength,
		storm = self.storm,
		targetStorm = self.targetStorm,
		rogue = self.rogue,
		wind = self.wind,
		seed = self.seed,
	}
end

function WeatherService.broadcast(self: any, targetPlayer: Player?)
	local state = self:getState()
	self.lastBroadcast = state.serverTime
	if targetPlayer then
		self.remote:FireClient(targetPlayer, state)
	else
		self.remote:FireAllClients(state)
	end
end

function WeatherService.start(self: any)
	self.started = true
	self:broadcast()
end

return WeatherService
