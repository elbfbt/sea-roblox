--!strict
-- Local wet-surface illusion. SurfaceAppearance.Color is script-writable;
-- texture-map properties are plugin-security gated. Smooth tint/reflectance is
-- therefore combined with optional pre-authored dry/wet SurfaceAppearance
-- variants moved between the MeshPart and a hidden Folder, never by assigning
-- RoughnessMap at runtime.

local SeaMath = require(game:GetService("ReplicatedStorage").Sea.Shared.SeaMath)

local SurfaceWetness = {}
SurfaceWetness.__index = SurfaceWetness

function SurfaceWetness.new()
	local self = setmetatable({}, SurfaceWetness)
	self.entries = {}
	self.wetness = 0
	self.spray = 0
	return self
end

function SurfaceWetness._register(self: any, part: BasePart)
	local dryAppearance = part:FindFirstChildOfClass("SurfaceAppearance")
	if not dryAppearance then
		return
	end
	local storage = part:FindFirstChild("SeaAppearanceStorage")
	local wetCandidate = storage and storage:FindFirstChild("WetAppearance")
	local wetAppearance: SurfaceAppearance?
	if wetCandidate and wetCandidate:IsA("SurfaceAppearance") then
		wetAppearance = wetCandidate
	end
	local dryColorAttribute = part:GetAttribute("SeaDryAlbedo")
	local wetColorAttribute = part:GetAttribute("SeaWetAlbedo")
	local dryColor = typeof(dryColorAttribute) == "Color3" and dryColorAttribute or dryAppearance.Color
	local wetColor = typeof(wetColorAttribute) == "Color3" and wetColorAttribute
		or (wetAppearance and wetAppearance.Color)
		or Color3.new(dryColor.R * 0.72, dryColor.G * 0.72, dryColor.B * 0.72)
	self.entries[part] = {
		dryAppearance = dryAppearance,
		wetAppearance = wetAppearance,
		activeAppearance = dryAppearance,
		storage = storage,
		dryColor = dryColor,
		wetColor = wetColor,
		dryReflectance = part:GetAttribute("SeaDryReflectance") or 0,
		wetReflectance = part:GetAttribute("SeaWetReflectance") or 0.08,
		wetVariantActive = false,
	}
end

function SurfaceWetness.addRoot(self: any, root: Instance)
	for _, descendant in ipairs(root:GetDescendants()) do
		if descendant:IsA("BasePart") then
			self:_register(descendant)
		end
	end
	root.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") then
			self:_register(descendant)
		end
	end)
end

function SurfaceWetness.setRoot(self: any, root: Instance)
	self.entries = {}
	self:addRoot(root)
end

function SurfaceWetness.setSpray(self: any, amount: number)
	self.spray = SeaMath.clamp(amount, 0, 1)
end

function SurfaceWetness.setWetness(self: any, rain: number)
	local target = SeaMath.clamp(math.max(rain, self.spray), 0, 1)
	if math.abs(target - self.wetness) < 0.005 then
		return
	end
	self.wetness = target
	for part, entry in pairs(self.entries) do
		if not part.Parent then
			self.entries[part] = nil
			continue
		end
		local appearance = entry.activeAppearance
		appearance.Color = Color3.new(
			SeaMath.lerp(entry.dryColor.R, entry.wetColor.R, target),
			SeaMath.lerp(entry.dryColor.G, entry.wetColor.G, target),
			SeaMath.lerp(entry.dryColor.B, entry.wetColor.B, target)
		)
		part.Reflectance = SeaMath.lerp(entry.dryReflectance, entry.wetReflectance, target)
		if entry.wetAppearance and entry.storage then
			local shouldBeWet = entry.wetVariantActive and target > 0.42 or not entry.wetVariantActive and target > 0.62
			if shouldBeWet ~= entry.wetVariantActive then
				local nextAppearance = shouldBeWet and entry.wetAppearance or entry.dryAppearance
				appearance.Parent = entry.storage
				nextAppearance.Parent = part
				entry.activeAppearance = nextAppearance
				entry.wetVariantActive = shouldBeWet
			end
		end
		entry.activeAppearance.Color = color
	end
end

return SurfaceWetness
