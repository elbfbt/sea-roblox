-- Server-built starter tools. Handles and attachments are ordinary Roblox
-- parts so the tools work without a Studio-authored mesh or rbxassetid.
local ToolBuilder = {}

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, material: Enum.Material, color: Color3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Material = material
	part.Color = color
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = parent
	return part
end

local function weld(handle: BasePart, part: BasePart)
	local weld = Instance.new("Weld")
	weld.Name = "ToolWeld"
	weld.Part0 = handle
	weld.Part1 = part
	weld.C0 = handle.CFrame:Inverse() * part.CFrame
	weld.Parent = part
end

local function makeServerOnly(tool: Tool): Folder
	local folder = Instance.new("Folder")
	folder.Name = "ServerOnly"
	folder.Parent = tool
	return folder
end

function ToolBuilder.createFishingRod(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "FishingRod"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.GripForward = CFrame.new(0, 0, 1)
	tool.GripPos = CFrame.new(0, 0, 0)
	tool.ToolTip = "Cast, wait for the bite, and reel in a meal."
	tool.Parent = nil
	tool:SetAttribute("ToolKind", "FishingRod")
	tool:SetAttribute("UsesRemaining", 8)
	tool:SetAttribute("BiteTime", 3)
	tool:SetAttribute("Rarity", "Common")

	local handle = makePart(tool, "Handle", Vector3.new(0.24, 0.24, 1.0), CFrame.new(0, 0, 0), Enum.Material.WoodPlanks, Color3.fromRGB(86, 61, 39))
	handle.CanCollide = false
	handle.Massless = true

	local shaft = makePart(tool, "RodShaft", Vector3.new(0.09, 0.09, 3.5), CFrame.new(0, 0, 1.9), Enum.Material.WoodPlanks, Color3.fromRGB(112, 79, 48))
	shaft.CanCollide = false
	weld(handle, shaft)
	local grip = makePart(tool, "RodGrip", Vector3.new(0.3, 0.3, 0.7), CFrame.new(0, 0, 0.2), Enum.Material.Fabric, Color3.fromRGB(67, 58, 45))
	grip.CanCollide = false
	weld(handle, grip)
	local reel = makePart(tool, "RodReel", Vector3.new(0.35, 0.35, 0.28), CFrame.new(0, -0.22, 0.55), Enum.Material.Metal, Color3.fromRGB(91, 88, 80), Enum.PartType.Cylinder)
	reel.CanCollide = false
	weld(handle, reel)
	local line = makePart(tool, "FishingLine", Vector3.new(0.025, 0.025, 2.2), CFrame.new(0, -0.1, 3.2), Enum.Material.Fabric, Color3.fromRGB(190, 188, 170))
	line.CanCollide = false
	weld(handle, line)

	local serverOnly = makeServerOnly(tool)
	local uses = Instance.new("IntValue")
	uses.Name = "UsesRemaining"
	uses.Value = 8
	uses.Parent = serverOnly
	return tool
end

function ToolBuilder.createCookedFish(bites: number?): Tool
	local tool = Instance.new("Tool")
	tool.Name = "CookedFish"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.GripForward = CFrame.new(0, 0, 1)
	tool.GripPos = CFrame.new(0, 0, 0)
	tool.ToolTip = "A small cooked fish. Eat it one bite at a time."
	tool.Parent = nil
	tool:SetAttribute("FoodId", "cooked_fish")
	tool:SetAttribute("ToolKind", "Food")
	tool:SetAttribute("InitialBites", bites or 3)
	tool:SetAttribute("BitesRemaining", bites or 3)
	tool:SetAttribute("Rarity", "Common")

	-- A tiny invisible handle keeps Tool.RequiresHandle valid while the visible
	-- fish body is the FoodVisual that EatingController shrinks after each bite.
	local handle = makePart(tool, "Handle", Vector3.new(0.16, 0.16, 0.16), CFrame.new(0, 0, 0), Enum.Material.Metal, Color3.fromRGB(80, 80, 80))
	handle.CanCollide = false
	handle.Massless = true
	handle.Transparency = 1
	local foodVisual = makePart(tool, "FoodVisual", Vector3.new(0.55, 0.32, 1.05), CFrame.new(0, 0, 0), Enum.Material.Slate, Color3.fromRGB(151, 103, 66))
	foodVisual.CanCollide = false
	foodVisual.Massless = true
	weld(handle, foodVisual)
	local head = makePart(tool, "FishHead", Vector3.new(0.58, 0.36, 0.5), CFrame.new(0, 0, -0.65), Enum.Material.Slate, Color3.fromRGB(160, 112, 73))
	head.CanCollide = false
	weld(foodVisual, head)
	local tail = makePart(tool, "FishTail", Vector3.new(0.42, 0.18, 0.55), CFrame.new(0, 0, 0.75), Enum.Material.Slate, Color3.fromRGB(136, 91, 61))
	tail.CanCollide = false
	weld(foodVisual, tail)
	local steamCatcher = makePart(tool, "SteamCatcher", Vector3.new(0.12, 0.12, 0.12), CFrame.new(0, 0.25, -0.2), Enum.Material.SmoothPlastic, Color3.fromRGB(200, 200, 200))
	steamCatcher.CanCollide = false
	steamCatcher.Transparency = 1
	weld(foodVisual, steamCatcher)

	-- Built-in Roblox particle texture; no external rbxassetid dependency.
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "SteamEmitter"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Rate = 0
	steam.Lifetime = NumberRange.new(0.7, 1.1)
	steam.Speed = NumberRange.new(0.3, 0.7)
	steam.Size = NumberSequence.new(0.22)
	steam.Transparency = NumberSequence.new(0.55, 1)
	steam.Color = ColorSequence.new(Color3.fromRGB(232, 232, 222))
	steam.LightEmission = 0.15
	steam.Enabled = true
	steam.Parent = steamCatcher
	local crumbs = Instance.new("ParticleEmitter")
	crumbs.Name = "CrumbsEmitter"
	crumbs.Texture = "rbxasset://textures/particles/smoke_main.dds"
	crumbs.Rate = 0
	crumbs.Lifetime = NumberRange.new(0.35, 0.65)
	crumbs.Speed = NumberRange.new(1.0, 1.8)
	crumbs.Size = NumberSequence.new(0.08)
	crumbs.Transparency = NumberSequence.new(0.35, 1)
	crumbs.Color = ColorSequence.new(Color3.fromRGB(151, 103, 66))
	crumbs.Enabled = true
	crumbs.Parent = steamCatcher

	local serverOnly = makeServerOnly(tool)
	local remaining = Instance.new("IntValue")
	remaining.Name = "BitesRemaining"
	remaining.Value = bites or 3
	remaining.Parent = serverOnly
	return tool
end

return ToolBuilder
