--!strict
-- Client bootstrap. Wave time is derived from the same server clock as the
-- server; no client physics or nutrition authority is introduced here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Sea = ReplicatedStorage:WaitForChild("Sea")
local Shared = Sea:WaitForChild("Shared")
local Remotes = Sea:WaitForChild("Remotes")
local WaveField = require(Shared:WaitForChild("WaveField"))
local LightingController = require(script:WaitForChild("LightingController"))
local EatingController = require(script:WaitForChild("EatingController"))
local SurfaceWetness = require(script:WaitForChild("SurfaceWetness"))
local VolumetricsController = require(script:WaitForChild("VolumetricsController"))
local OceanRenderer = require(script:WaitForChild("OceanRenderer"))
local FishingController = require(script:WaitForChild("FishingController"))

local worldState = Remotes:WaitForChild("WorldState") :: RemoteEvent
local eatAction = Remotes:WaitForChild("EatAction") :: RemoteEvent
local eatState = Remotes:WaitForChild("EatState") :: RemoteEvent
local boatState = Remotes:WaitForChild("BoatState") :: RemoteEvent
local fishingAction = Remotes:WaitForChild("FishingAction") :: RemoteEvent

local lighting = LightingController.new(worldState, "Balanced")
lighting:start()
local volumetrics = VolumetricsController.new({})
volumetrics:start()
local wetness = SurfaceWetness.new()
local function attachWetRoot(root: Instance?)
	if root then
		wetness:addRoot(root)
	end
end
attachWetRoot(workspace:FindFirstChild("SeaPlots"))
attachWetRoot(workspace:FindFirstChild("SeaBoats"))
workspace.ChildAdded:Connect(function(child)
	if child.Name == "SeaPlots" or child.Name == "SeaBoats" then
		attachWetRoot(child)
	end
end)
local eating = EatingController.new(eatAction, eatState)
eating:start()
local fishing = FishingController.new(fishingAction)
fishing:start()

local waveField = nil
local oceanRenderer = nil
local latestBoats = {}
worldState.OnClientEvent:Connect(function(state)
	if not waveField then
		waveField = WaveField.new(state.seed or 1965)
		lighting.waveField = waveField
		local ocean = workspace:FindFirstChild("SeaOcean")
		if ocean and ocean:IsA("MeshPart") then
			oceanRenderer = OceanRenderer.new(waveField, ocean, function()
				return workspace:GetServerTimeNow() - state.epoch
			end)
			oceanRenderer:start()
		end
	end
	lighting:applyWeather(state)
end)
boatState.OnClientEvent:Connect(function(snapshot)
	if type(snapshot) == "table" and type(snapshot.id) == "string" then
		latestBoats[snapshot.id] = snapshot
	end
end)

RunService.Heartbeat:Connect(function()
	volumetrics:setWeather(lighting.storm, lighting.daylight)
	wetness:setWetness(lighting.storm * 0.72)
	if waveField then
		local camera = workspace.CurrentCamera
		if camera then
			local time = workspace:GetServerTimeNow() - (lighting.state and lighting.state.epoch or workspace:GetServerTimeNow())
			local surface = waveField:heightAt(camera.Position.X, camera.Position.Z, time)
			volumetrics:setUnderwater(camera.Position.Y < surface - 0.15)
		end
	end
end)

-- Ask after listeners are connected, avoiding a join/replication race.
worldState:FireServer()
