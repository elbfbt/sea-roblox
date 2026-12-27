-- Procedural starter-world construction. Every visible object in the first
-- playable slice is assembled from Roblox primitives, wedges, cylinders,
-- built-in PBR materials and constraints. No Studio-authored mesh, decal,
-- animation, model, or rbxassetid is required.
local LightingConfig = require(ReplicatedStorage:WaitForChild("Sea"):WaitForChild("Shared"):WaitForChild("LightingConfig"))
local PBRMaterialSlots = require(ReplicatedStorage:WaitForChild("Sea"):WaitForChild("Shared"):WaitForChild("PBRMaterialSlots"))
local CollectionService = game:GetService("CollectionService")

local WorldBuilder = {}
local PIER_DECK_Y = 4.0
local BOAT_POSITION = Vector3.new(14, 1.4, 0)
local SHARK_POSITION = Vector3.new(72, -1.2, 42)

local function tag(instance: Instance, ...names: string)
	for _, name in names do
		CollectionService:AddTag(instance, name)
	end
end

local function cf(position: Vector3): CFrame
	return CFrame.new(position.X, position.Y, position.Z)
end

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, material: Enum.Material, color: Color3?, anchored: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Material = material
	part.Color = color or Color3.fromRGB(150, 150, 150)
	part.Anchored = anchored == true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeWedge(parent: Instance, name: string, size: Vector3, cframe: CFrame, material: Enum.Material, color: Color3?, anchored: boolean?): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Material = material
	part.Color = color or Color3.fromRGB(150, 150, 150)
	part.Anchored = anchored == true
	part.CanCollide = true
	part.Parent = parent
	return part
end

local function makeCylinder(parent: Instance, name: string, size: Vector3, cframe: CFrame, material: Enum.Material, color: Color3?, anchored: boolean?): Part
	local part = makePart(parent, name, size, cframe, material, color, anchored)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function makeLamp(parent: Instance, name: string, cframe: CFrame, color: Color3, range: number, brightness: number): Part
	local cage = makePart(parent, name, Vector3.new(0.38, 0.62, 0.38), cframe, Enum.Material.Metal, Color3.fromRGB(43, 38, 31), true)
	cage.CanCollide = false
	local light = Instance.new("PointLight")
	light.Name = "WarmLampLight"
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Enabled = true
	light.Parent = cage
	return cage
end

local function makeLine(parent: Instance, name: string, start: Vector3, finish: Vector3, thickness: number, material: Enum.Material, color: Color3): Part
	local delta = finish - start
	local length = math.max(delta.Magnitude, 0.05)
	local part = makePart(parent, name, Vector3.new(thickness, thickness, length), CFrame.lookAt(start + delta * 0.5, finish), material, color, true)
	part.CanCollide = false
	return part
end

local function attachWetSurface(part: BasePart, wetSlot: string, drySlot: string)
	local wet = PBRMaterialSlots.resolve(wetSlot)
	local dry = PBRMaterialSlots.resolve(drySlot)
	if not wet or not dry then
		return
	end
	local appearance = Instance.new("SurfaceAppearance")
	appearance.Name = "SeaWetDrySurface"
	for _, key in { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" } do
		LightingConfig.safeSet(appearance, key, (wet :: any)[key])
	end
	appearance.Parent = part
	part:SetAttribute("WetAppearanceName", appearance.Name)
	part:SetAttribute("DryAppearanceName", appearance.Name)
	tag(part, "WettableSurface")
end

local function hero(part: BasePart): BasePart
	tag(part, "HeroSurface")
	return part
end

local function weldTo(root: BasePart, part: BasePart)
	if part == root then
		return
	end
	part.Anchored = false
	local weld = Instance.new("Weld")
	weld.Name = "ProceduralWeld"
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = root.CFrame:Inverse() * part.CFrame
	weld.Parent = part
end

local function fillOcean(workspace: any): Terrain
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		terrain = Instance.new("Terrain")
		terrain.Parent = workspace
	end
	-- Required first-playable water volume. The block top is y=0 and the
	-- volume extends down to y=-70, matching the WaveField waterline used by
	-- BoatService and the predator patrol.
	terrain:FillBlock(CFrame.new(0, -35, 0), Vector3.new(2048, 70, 2048), Enum.Material.Water)
	LightingConfig.applyBaseline(game:GetService("Lighting"), terrain)
	return terrain
end

local function buildPier(workspace: any): (Model, SpawnLocation)
	local pier = Instance.new("Model")
	pier.Name = "WeatheredStiltPier"
	pier.Parent = workspace
	tag(pier, "SeaWorldObject", "HeroSurface")

	local wood = Enum.Material.WoodPlanks
	local timber = Color3.fromRGB(104, 76, 47)
	local darkTimber = Color3.fromRGB(66, 47, 31)
	local deck = makePart(pier, "Deck", Vector3.new(18, 0.5, 10), CFrame.new(0, PIER_DECK_Y, 0), wood, timber, true)
	hero(deck)
	attachWetSurface(deck, "weatheredWoodWet", "weatheredWoodDry")

	-- Individual weathered plank seams read as repair work rather than a
	-- single clean platform. They are non-colliding surface detail.
	for index = -4, 4 do
		local seam = makePart(pier, "PlankSeam" .. index, Vector3.new(17.4, 0.03, 0.055), CFrame.new(0, PIER_DECK_Y + 0.27, index * 1.05), Enum.Material.Slate, Color3.fromRGB(47, 35, 24), true)
		seam.CanCollide = false
	end

	local pilingPositions = {
		Vector3.new(-8, -13, -4), Vector3.new(0, -13, -4), Vector3.new(8, -13, -4),
		Vector3.new(-8, -13, 4), Vector3.new(0, -13, 4), Vector3.new(8, -13, 4),
		Vector3.new(-8, -13, 0), Vector3.new(8, -13, 0),
	}
	for index, position in pilingPositions do
		local piling = makePart(pier, "Piling" .. index, Vector3.new(1.15, 34, 1.15), cf(position), wood, if index % 2 == 0 then darkTimber else timber, true)
		hero(piling)
	end
	for _, z in { -4, 4 } do
		makePart(pier, "CrossBrace", Vector3.new(16, 0.42, 0.42), CFrame.new(0, -2, z), wood, darkTimber, true)
		makePart(pier, "LowerCrossBrace", Vector3.new(16, 0.35, 0.35), CFrame.new(0, -10, z), wood, darkTimber, true)
	end

	-- Safety rails leave the boat-facing east side open.
	for x = -8, 8, 2 do
		makePart(pier, "RailPost", Vector3.new(0.22, 1.25, 0.22), CFrame.new(x, PIER_DECK_Y + 0.85, 4.55), wood, darkTimber, true)
	end
	for z = -4, 4, 2 do
		makePart(pier, "RailPost", Vector3.new(0.22, 1.25, 0.22), CFrame.new(-8.55, PIER_DECK_Y + 0.85, z), wood, darkTimber, true)
	end
	makePart(pier, "NorthRail", Vector3.new(17.4, 0.18, 0.18), CFrame.new(0, PIER_DECK_Y + 1.5, 4.55), wood, darkTimber, true)
	makePart(pier, "WestRail", Vector3.new(0.18, 0.18, 8.6), CFrame.new(-8.55, PIER_DECK_Y + 1.5, 0), wood, darkTimber, true)

	-- Small weathered shelter over the work area.
	for _, x in { -4.6, 4.6 } do
		makePart(pier, "ShelterPost", Vector3.new(0.35, 3.2, 0.35), CFrame.new(x, PIER_DECK_Y + 1.85, -3.8), wood, darkTimber, true)
	end
	local roof = makePart(pier, "ShelterRoof", Vector3.new(10.6, 0.3, 3.4), CFrame.new(0, PIER_DECK_Y + 3.55, -3.8) * CFrame.Angles(math.rad(-7), 0, 0), wood, darkTimber, true)
	hero(roof)
	attachWetSurface(roof, "weatheredWoodWet", "weatheredWoodDry")
	makePart(pier, "RoofRidge", Vector3.new(10.8, 0.22, 0.22), CFrame.new(0, PIER_DECK_Y + 3.8, -3.8), Enum.Material.CorrodedMetal, Color3.fromRGB(76, 55, 42), true)

	-- Enclosed work cabin. The front stays open as a doorway; the back and side
	-- walls are riveted CorrodedMetal, not bright plastic.
	makePart(pier, "CabinBackWall", Vector3.new(8.0, 2.8, 0.2), CFrame.new(0, PIER_DECK_Y + 1.7, -5.2), Enum.Material.CorrodedMetal, Color3.fromRGB(55, 52, 47), true)
	makePart(pier, "CabinSideWallLeft", Vector3.new(0.2, 2.8, 3.2), CFrame.new(-4.1, PIER_DECK_Y + 1.7, -3.6), Enum.Material.CorrodedMetal, Color3.fromRGB(58, 54, 48), true)
	makePart(pier, "CabinSideWallRight", Vector3.new(0.2, 2.8, 3.2), CFrame.new(4.1, PIER_DECK_Y + 1.7, -3.6), Enum.Material.CorrodedMetal, Color3.fromRGB(58, 54, 48), true)
	for _, x in { -3.9, 3.9 } do
		makePart(pier, "CabinDoorPost", Vector3.new(0.22, 2.8, 0.22), CFrame.new(x, PIER_DECK_Y + 1.7, -2.0), wood, darkTimber, true)
	end
	makeLamp(pier, "CabinLantern", CFrame.new(2.4, PIER_DECK_Y + 2.35, -4.3), Color3.fromRGB(255, 176, 94), 9, 1.25)

	-- Drying rack: a timber frame and hanging fabric strips. The cloth is
	-- geometry, not a transparent image plane, so it survives in every client.
	for _, x in { 2.9, 5.2 } do
		makePart(pier, "DryingPost", Vector3.new(0.18, 2.7, 0.18), CFrame.new(x, PIER_DECK_Y + 1.6, -3.4), wood, darkTimber, true)
	end
	makePart(pier, "DryingBeam", Vector3.new(2.6, 0.16, 0.16), CFrame.new(4.05, PIER_DECK_Y + 2.9, -3.4), wood, darkTimber, true)
	for index = 1, 5 do
		local cloth = makePart(pier, "DryingCloth" .. index, Vector3.new(0.34, 1.25, 0.06), CFrame.new(3.15 + index * 0.42, PIER_DECK_Y + 2.2, -3.4), Enum.Material.Fabric, Color3.fromRGB(91, 99, 83), true)
		cloth.CanCollide = false
		tag(cloth, "HeroSurface")
	end

	-- Stove, skillet and pipe are assembled from primitives and a cylinder.
	makePart(pier, "StoveBody", Vector3.new(2.0, 1.0, 1.55), CFrame.new(-5.1, PIER_DECK_Y + 0.75, -3.2), Enum.Material.Slate, Color3.fromRGB(51, 47, 42), true)
	makePart(pier, "StoveTop", Vector3.new(2.2, 0.12, 1.7), CFrame.new(-5.1, PIER_DECK_Y + 1.3, -3.2), Enum.Material.CorrodedMetal, Color3.fromRGB(70, 57, 46), true)
	local skillet = makeCylinder(pier, "Skillet", Vector3.new(0.12, 1.15, 1.15), CFrame.new(-5.0, PIER_DECK_Y + 1.43, -3.15) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.CorrodedMetal, Color3.fromRGB(42, 38, 34), true)
	skillet.CanCollide = false
	makePart(pier, "SkilletHandle", Vector3.new(1.15, 0.08, 0.08), CFrame.new(-3.85, PIER_DECK_Y + 1.43, -3.15), Enum.Material.Metal, Color3.fromRGB(48, 43, 38), true)
	makeCylinder(pier, "StovePipe", Vector3.new(2.2, 0.32, 0.32), CFrame.new(-5.1, PIER_DECK_Y + 2.3, -3.65) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.CorrodedMetal, Color3.fromRGB(62, 52, 44), true)

	makeLamp(pier, "ShelterLantern", CFrame.new(-3.2, PIER_DECK_Y + 3.0, -3.2), Color3.fromRGB(255, 184, 104), 10, 1.35)
	makeLamp(pier, "DockLantern", CFrame.new(6.7, PIER_DECK_Y + 2.0, 3.6), Color3.fromRGB(255, 176, 94), 8, 1.1)
	makePart(pier, "LanternChain", Vector3.new(0.08, 0.65, 0.08), CFrame.new(-3.2, PIER_DECK_Y + 3.35, -3.2), Enum.Material.Metal, Color3.fromRGB(55, 49, 42), true).CanCollide = false
	makePart(pier, "DockLampPost", Vector3.new(0.18, 2.0, 0.18), CFrame.new(6.7, PIER_DECK_Y + 1.0, 3.6), wood, darkTimber, true)

	-- Mooring bollards and a visible bow line to the starter boat.
	for _, z in { -2.5, 2.5 } do
		makePart(pier, "MooringPost", Vector3.new(0.5, 2.4, 0.5), CFrame.new(8.9, PIER_DECK_Y + 1.2, z), wood, darkTimber, true)
	end
	makeLine(pier, "MooringLine", Vector3.new(13.2, 2.4, -2.8), Vector3.new(8.9, PIER_DECK_Y + 2.1, -2.5), 0.08, Enum.Material.Fabric, Color3.fromRGB(94, 78, 55))

	-- Crates, barrel and rope coil make the pier feel worked-in.
	local crate = makePart(pier, "SupplyCrate", Vector3.new(1.5, 1.2, 1.3), CFrame.new(5.6, PIER_DECK_Y + 0.85, 1.4), wood, timber, true)
	hero(crate)
	attachWetSurface(crate, "weatheredWoodWet", "weatheredWoodDry")
	makePart(pier, "CrateBand", Vector3.new(1.58, 0.12, 1.38), CFrame.new(5.6, PIER_DECK_Y + 0.95, 1.4), Enum.Material.CorrodedMetal, Color3.fromRGB(75, 56, 43), true)
	local barrel = makeCylinder(pier, "WaterBarrel", Vector3.new(1.7, 1.15, 1.15), CFrame.new(4.3, PIER_DECK_Y + 0.85, 2.5) * CFrame.Angles(0, 0, math.rad(90)), wood, darkTimber, true)
	hero(barrel)
	local rope = makeCylinder(pier, "RopeCoil", Vector3.new(0.24, 1.25, 1.25), CFrame.new(-1.5, PIER_DECK_Y + 0.38, 3.2) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Fabric, Color3.fromRGB(104, 87, 60), true)
	rope.CanCollide = false
	makePart(pier, "FoldedNet", Vector3.new(2.1, 0.08, 1.5), CFrame.new(1.2, PIER_DECK_Y + 0.31, 3.5), Enum.Material.Fabric, Color3.fromRGB(71, 78, 67), true).CanCollide = false

	-- Raised safe spawn pad at the exact required coordinate. The platform and
	-- legs make the SpawnLocation physically supported instead of floating.
	makePart(pier, "SpawnPlatform", Vector3.new(4, 0.5, 4), CFrame.new(0, 5.25, 0), wood, timber, true)
	for _, x in { -1.7, 1.7 } do
		for _, z in { -1.7, 1.7 } do
			makePart(pier, "SpawnLeg", Vector3.new(0.25, 0.75, 0.25), CFrame.new(x, 4.625, z), wood, darkTimber, true)
		end
	end
	local spawn = workspace:FindFirstChild("SafeSpawn")
	if not spawn or not spawn:IsA("SpawnLocation") then
		spawn = Instance.new("SpawnLocation")
		spawn.Name = "SafeSpawn"
		spawn.Size = Vector3.new(4, 1, 4)
		spawn.CFrame = CFrame.new(0, 6, 0)
		spawn.Anchored = true
		spawn.CanCollide = true
		spawn.Material = Enum.Material.Slate
		spawn.Color = Color3.fromRGB(74, 78, 76)
		spawn.Neutral = true
		spawn.Enabled = true
		spawn.Duration = 0
		spawn.Parent = pier
	else
		spawn.Size = Vector3.new(4, 1, 4)
		spawn.CFrame = CFrame.new(0, 6, 0)
		spawn.Anchored = true
		spawn.CanCollide = true
		spawn.Neutral = true
		spawn.Enabled = true
		spawn.Parent = pier
	end
	spawn:SetAttribute("SafeSpawn", true)

	-- East-side ladder down to the waterline, built as repeating rungs.
	for index = 0, 6 do
		makePart(pier, "LadderRung" .. index, Vector3.new(1.0, 0.12, 0.18), CFrame.new(8.7, PIER_DECK_Y - 0.4 - index * 0.55, 0), Enum.Material.CorrodedMetal, Color3.fromRGB(74, 61, 50), true).CanCollide = false
	end

	pier.PrimaryPart = deck
	pier:SetAttribute("SeaStarterPier", true)
	return pier, spawn
end

local function buildBoat(workspace: any): Model
	local boat = Instance.new("Model")
	boat.Name = "DilapidatedFishingBoat"
	boat.Parent = workspace
	tag(boat, "HeroSurface")

	local root = makePart(boat, "HullRoot", Vector3.new(2.8, 1.2, 7.4), cf(BOAT_POSITION), Enum.Material.WoodPlanks, Color3.fromRGB(91, 67, 43), false)
	local deck = makePart(boat, "Deck", Vector3.new(2.6, 0.18, 6.8), cf(BOAT_POSITION + Vector3.new(0, 0.66, 0)), Enum.Material.WoodPlanks, Color3.fromRGB(111, 84, 55), false)
	hero(deck)
	attachWetSurface(deck, "weatheredWoodWet", "weatheredWoodDry")

	-- Bow taper, gunwales, and rusted repair plates.
	makeWedge(boat, "BowTaper", Vector3.new(2.8, 1.2, 2.1), cf(BOAT_POSITION + Vector3.new(0, 0, -3.7)) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.WoodPlanks, Color3.fromRGB(83, 61, 40), false)
	for _, side in { -1, 1 } do
		makePart(boat, "Gunwale", Vector3.new(0.14, 0.36, 7.1), cf(BOAT_POSITION + Vector3.new(side * 1.37, 0.82, 0)), Enum.Material.CorrodedMetal, Color3.fromRGB(74, 56, 43), false)
		makePart(boat, "RustPlate", Vector3.new(0.07, 0.72, 1.5), cf(BOAT_POSITION + Vector3.new(side * 1.42, 0.05, 1.2)), Enum.Material.CorrodedMetal, Color3.fromRGB(105, 66, 45), false)
	end
	for index, z in { -1.8, 0.2, 2.2 } do
		local plate = makePart(boat, "RustedDeckPlate" .. index, Vector3.new(1.0, 0.07, 1.25), cf(BOAT_POSITION + Vector3.new(0.5, 0.78, z)), Enum.Material.CorrodedMetal, Color3.fromRGB(99, 65, 47), false)
		plate.CanCollide = false
		hero(plate)
		attachWetSurface(plate, "rustedMetalWet", "rustedMetalDry")
	end

	-- Small shelter, mast and furled sail.
	for _, x in { -1.0, 1.0 } do
		makePart(boat, "CabinPost", Vector3.new(0.18, 1.7, 0.18), cf(BOAT_POSITION + Vector3.new(x, 1.65, 2.4)), Enum.Material.WoodPlanks, Color3.fromRGB(72, 52, 35), false)
	end
	makePart(boat, "CabinRoof", Vector3.new(2.3, 0.16, 1.8), cf(BOAT_POSITION + Vector3.new(0, 2.55, 2.4)), Enum.Material.CorrodedMetal, Color3.fromRGB(64, 52, 43), false)
	makePart(boat, "Mast", Vector3.new(0.22, 4.0, 0.22), cf(BOAT_POSITION + Vector3.new(0, 2.7, 0.6)), Enum.Material.WoodPlanks, Color3.fromRGB(81, 59, 39), false)
	makePart(boat, "MastYard", Vector3.new(2.6, 0.14, 0.14), cf(BOAT_POSITION + Vector3.new(0, 4.3, 0.6)), Enum.Material.WoodPlanks, Color3.fromRGB(74, 54, 36), false)
	makeCylinder(boat, "FurledSail", Vector3.new(2.4, 0.32, 0.32), cf(BOAT_POSITION + Vector3.new(0, 4.0, 0.6)), Enum.Material.Fabric, Color3.fromRGB(108, 107, 91), false)

	-- Harpoon stand and oil lantern are physical props, not UI icons.
	local harpoonBase = makePart(boat, "HarpoonStand", Vector3.new(0.55, 0.45, 0.55), cf(BOAT_POSITION + Vector3.new(-0.9, 1.1, -1.9)), Enum.Material.WoodPlanks, Color3.fromRGB(70, 50, 34), false)
	harpoonBase.CanCollide = true
	makePart(boat, "HarpoonShaft", Vector3.new(0.1, 0.1, 2.4), cf(BOAT_POSITION + Vector3.new(-0.9, 1.55, -1.5)) * CFrame.Angles(math.rad(12), 0, 0), Enum.Material.Metal, Color3.fromRGB(92, 91, 84), false)
	makeWedge(boat, "HarpoonTip", Vector3.new(0.28, 0.18, 0.55), cf(BOAT_POSITION + Vector3.new(-0.9, 1.7, -2.7)), Enum.Material.Metal, Color3.fromRGB(126, 125, 117), false)
	makeLamp(boat, "OilLantern", cf(BOAT_POSITION + Vector3.new(0.95, 2.25, 2.2)), Color3.fromRGB(255, 172, 86), 9, 1.2)

	-- Invisible ballast brings the procedural assembly into the same mass range
	-- as the calibrated skiff specification. It is welded, non-colliding and
	-- fully transparent; it exists only so buoyancy and damping remain stable.
	local ballast = makePart(boat, "Ballast", Vector3.new(1, 1, 1), cf(BOAT_POSITION + Vector3.new(0, -0.2, 0)), Enum.Material.Metal, Color3.fromRGB(40, 40, 40), false)
	ballast.Transparency = 1
	ballast.CanCollide = false
	ballast.CastShadow = false
	ballast.CustomPhysicalProperties = PhysicalProperties.new(360, 0.3, 0, 1, 1)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "HelmSeat"
	seat.Size = Vector3.new(1.35, 0.5, 1.35)
	seat.CFrame = cf(BOAT_POSITION + Vector3.new(0, 0.9, 0.6))
	seat.Anchored = false
	seat.CanCollide = true
	seat.Material = Enum.Material.Metal
	seat.Color = Color3.fromRGB(68, 62, 54)
	seat.Parent = boat

	-- Weld the whole playable assembly before BoatService adds its buoyancy
	-- attachments. The root remains unanchored and server-owned.
	for _, descendant in boat:GetDescendants() do
		if descendant:IsA("BasePart") then
			weldTo(root, descendant)
		end
	end
	boat.PrimaryPart = root
	boat:SetAttribute("SeaStarterBoat", true)
	return boat
end

local function buildShark(workspace: any): Model
	local shark = Instance.new("Model")
	shark.Name = "CoastalShark"
	shark.Parent = workspace
	local root = makePart(shark, "SharkRoot", Vector3.new(2.2, 1.2, 5.2), cf(SHARK_POSITION), Enum.Material.Slate, Color3.fromRGB(75, 83, 86), false)
	root.CanCollide = true
	makePart(shark, "SharkBelly", Vector3.new(1.9, 0.35, 4.4), cf(SHARK_POSITION + Vector3.new(0, -0.55, 0)), Enum.Material.Slate, Color3.fromRGB(133, 137, 132), false)
	makeWedge(shark, "SharkNose", Vector3.new(1.8, 1.0, 1.8), cf(SHARK_POSITION + Vector3.new(0, 0, -3.2)) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Slate, Color3.fromRGB(70, 78, 81), false)
	makeWedge(shark, "DorsalFin", Vector3.new(0.18, 1.2, 1.15), cf(SHARK_POSITION + Vector3.new(0, 0.85, 0.2)), Enum.Material.Slate, Color3.fromRGB(68, 76, 79), false)
	makeWedge(shark, "TailFin", Vector3.new(0.18, 1.5, 1.35), cf(SHARK_POSITION + Vector3.new(0, 0.2, 2.9)) * CFrame.Angles(0, math.rad(90), 0), Enum.Material.Slate, Color3.fromRGB(68, 76, 79), false)
	for _, side in { -1, 1 } do
		local fin = makeWedge(shark, "PectoralFin", Vector3.new(1.4, 0.14, 0.9), cf(SHARK_POSITION + Vector3.new(side * 1.3, -0.2, 0.3)) * CFrame.Angles(0, side * math.rad(18), 0), Enum.Material.Slate, Color3.fromRGB(72, 80, 83), false)
		fin.CanCollide = false
		local eye = makePart(shark, "SharkEye", Vector3.new(0.16, 0.16, 0.16), cf(SHARK_POSITION + Vector3.new(side * 1.02, 0.18, -1.4)), Enum.Material.Glass, Color3.fromRGB(10, 12, 13), false)
		eye.Shape = Enum.PartType.Ball
		eye.CanCollide = false
	end
	for index = 1, 3 do
		local gill = makePart(shark, "Gill" .. index, Vector3.new(0.04, 0.45, 0.08), cf(SHARK_POSITION + Vector3.new(1.08, -0.05, -0.7 + index * 0.28)), Enum.Material.Slate, Color3.fromRGB(43, 48, 50), false)
		gill.CanCollide = false
	end
	for _, descendant in shark:GetDescendants() do
		if descendant:IsA("BasePart") then
			weldTo(root, descendant)
		end
	end
	shark.PrimaryPart = root
	shark:SetAttribute("Health", 180)
	tag(shark, "PredatorAgent", "Shark")
	return shark
end

local function findModel(workspace: any, name: string): Model?
	local model = workspace:FindFirstChild(name)
	if model and model:IsA("Model") then
		return model
	end
	local boats = workspace:FindFirstChild("SeaBoats")
	if boats then
		local boat = boats:FindFirstChild(name)
		if boat and boat:IsA("Model") then
			return boat
		end
	end
	return nil
end

function WorldBuilder.buildAll(workspace: any)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	local pier = findModel(workspace, "WeatheredStiltPier")
	local boatModel = findModel(workspace, "DilapidatedFishingBoat")
	local sharkModel = findModel(workspace, "CoastalShark")
	if workspace:GetAttribute("SeaWorldReady") and pier and boatModel and sharkModel then
		local spawn = pier:FindFirstChild("SafeSpawn")
		if not spawn or not spawn:IsA("SpawnLocation") then
			spawn = pier:FindFirstChildWhichIsA("SpawnLocation", true)
		end
		return {
			terrain = terrain,
			pier = pier,
			spawn = spawn,
			boatModel = boatModel,
			sharkModel = sharkModel,
		}
	end

	terrain = fillOcean(workspace)
	pier, spawn = buildPier(workspace)
	boatModel = buildBoat(workspace)
	sharkModel = buildShark(workspace)
	workspace:SetAttribute("SeaWorldReady", true)
	workspace:SetAttribute("SeaWorldBuild", "procedural-v2")
	return {
		terrain = terrain,
		pier = pier,
		spawn = spawn,
		boatModel = boatModel,
		sharkModel = sharkModel,
	}
end

return WorldBuilder
