--!strict
-- Server composition root. No gameplay module is allowed to create its own
-- remote namespace or trust a client-supplied physical state.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Sea = ReplicatedStorage:WaitForChild("Sea")
local Shared = Sea:WaitForChild("Shared")
local Remotes = Sea:WaitForChild("Remotes")
local WaveField = require(Shared:WaitForChild("WaveField"))
local BoatSpecs = require(Shared:WaitForChild("BoatSpecs"))
local WeatherService = require(script:WaitForChild("WeatherService"))
local BoatService = require(script:WaitForChild("BoatService"))
local ThreatService = require(script:WaitForChild("ThreatService"))
local SurvivalService = require(script:WaitForChild("SurvivalService"))
local EatingService = require(script:WaitForChild("EatingService"))
local BuildService = require(script:WaitForChild("BuildService"))
local InventoryService = require(script:WaitForChild("InventoryService"))
local EnvironmentService = require(script:WaitForChild("EnvironmentService"))
local LanternService = require(script:WaitForChild("LanternService"))
local WorldBuilder = require(script:WaitForChild("WorldBuilder"))
local ToolGrantService = require(script:WaitForChild("ToolGrantService"))
local FishingService = require(script:WaitForChild("FishingService"))

print("[BOOT] World builder started")

local SEED = 1965
local function ensureFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function ensureRemote(name: string, className: string): Instance
	local existing = Remotes:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = Remotes
	return remote
end

local worldState = ensureRemote("WorldState", "RemoteEvent")
local boatState = ensureRemote("BoatState", "RemoteEvent")
local eatAction = ensureRemote("EatAction", "RemoteEvent")
local eatState = ensureRemote("EatState", "RemoteEvent")
local buildAction = ensureRemote("BuildAction", "RemoteEvent")
local buildResult = ensureRemote("BuildResult", "RemoteEvent")
local threatEvent = ensureRemote("ThreatEvent", "RemoteEvent")
local fishingAction = ensureRemote("FishingAction", "RemoteEvent")
local boatsFolder = ensureFolder(workspace, "SeaBoats")
local plotsFolder = ensureFolder(workspace, "SeaPlots")
local buildingFolder = ensureFolder(ServerStorage, "SeaBuilding")
local foodToolsFolder = ensureFolder(ServerStorage, "SeaFoodTools")
local predatorFolder = ensureFolder(ServerStorage, "SeaPredators")

EnvironmentService.apply()
local lanterns = LanternService.new(boatsFolder, plotsFolder)

local waveField = WaveField.new(SEED)
local weather = WeatherService.new(worldState :: RemoteEvent, waveField, SEED, 1)
local survival = SurvivalService.new()
local inventory = InventoryService.new()
local eating = EatingService.new(eatAction :: RemoteEvent, eatState :: RemoteEvent, survival)
local boats = BoatService.new({
	waveField = waveField,
	weatherService = weather,
	remote = boatState :: RemoteEvent,
	specs = BoatSpecs,
	boatsFolder = boatsFolder,
	seed = SEED,
})
local threats = ThreatService.new({
	waveField = waveField,
	predatorFolder = predatorFolder,
	remote = threatEvent :: RemoteEvent,
	safeZones = { { center = Vector3.new(0, 0, 0), radius = 180 } },
	seed = SEED,
	maxAgents = 6,
})
boats.threatService = threats
threats.boatService = boats
local building = BuildService.new({
	remote = buildAction :: RemoteEvent,
	resultRemote = buildResult :: RemoteEvent,
	plotsFolder = plotsFolder,
	templatesFolder = buildingFolder,
	resourceService = inventory,
	waveField = waveField,
	getSimulationTime = function()
		return weather:getSimulationTime()
	end,
	crewService = nil, -- install the crew permission adapter before enabling shared plots
	maxPartsPerPlot = 400,
})

-- Build the actual first-playable world before any boat registration or shark
-- spawn can look for its contract.
print("[BOOT] Building procedural terrain, pier, boat, and shark")
local world = WorldBuilder.buildAll(workspace)
local starterBoat = boats:create("starter-boat", world.boatModel, BoatSpecs)
threats:spawnShark()
local fishing = FishingService.new(fishingAction :: RemoteEvent)
fishing:start()
survival:start()
inventory:start()
eating:start()
building:start()
boats:start()
weather:start()
lanterns:start()
ToolGrantService.start()

local lastWorldRequest = {}
worldState.OnServerEvent:Connect(function(player: Player)
	local now = workspace:GetServerTimeNow()
	if now - (lastWorldRequest[player] or 0) < 0.25 then
		return
	end
	lastWorldRequest[player] = now
	weather:broadcast(player)
end)
Players.PlayerRemoving:Connect(function(player)
	lastWorldRequest[player] = nil
end)
boatsFolder.ChildAdded:Connect(function(child)
	if child:IsA("Model") then
		task.defer(function()
			if child.Parent == boatsFolder and child.PrimaryPart then
				boats:registerBoat(child)
			end
		end)
	end
end)
RunService.Heartbeat:Connect(function(_, delta)
	weather:update(delta)
	boats:update(delta)
	threats:update(delta, weather:getSimulationTime(), boats)
end)

workspace:SetAttribute("SeaServerReady", true)
print("[BOOT] Complete")
