--!strict
-- Authoring-only PBR slots. Runtime gameplay must not request these placeholder
-- IDs. Replace each string with a real numeric rbxassetid in Studio using a
-- PluginSecurity authoring tool after exporting Blender/Substance maps.
-- Empty strings are used for new assets until a real map is available.

local PBRMaterialSlots = {}

PBRMaterialSlots.PLACEHOLDER_PREFIX = "rbxassetid://REPLACE_WITH_"

PBRMaterialSlots.SLOTS = {
	-- PLACEHOLDER rbxassetid:// slots: do not assign at runtime.
	Albedo = "rbxassetid://REPLACE_WITH_ALBEDO",
	Normal = "rbxassetid://REPLACE_WITH_NORMAL",
	Roughness = "rbxassetid://REPLACE_WITH_ROUGHNESS",
	Metalness = "rbxassetid://REPLACE_WITH_METALNESS",
}

PBRMaterialSlots.SURFACE_PROPERTIES = {
	Albedo = "ColorMap",
	Normal = "NormalMap",
	Roughness = "RoughnessMap",
	Metalness = "MetalnessMap",
}

PBRMaterialSlots.SURFACES = {
	-- Named wet/dry variants are populated only when real exported maps are
	-- available. The procedural starter world intentionally leaves these empty
	-- so it never depends on an external asset.
	weatheredWoodWet = {},
	weatheredWoodDry = {},
	rustedMetalWet = {},
	rustedMetalDry = {},
	fabricWet = {},
	fabricDry = {},
}

function PBRMaterialSlots.isPlaceholder(assetId: string): boolean
	return string.find(assetId, "REPLACE_WITH_", 1, true) ~= nil
end

-- Returns SurfaceAppearance property values for a named surface, or nil when
-- any required map is still an authoring placeholder. Runtime callers must
-- tolerate nil and fall back to the built-in Roblox material.
function PBRMaterialSlots.resolve(surfaceName: string): { [string]: string }?
	local surface = PBRMaterialSlots.SURFACES[surfaceName]
	if not surface then
		return nil
	end
	local resolved: { [string]: string } = {}
	for slot, property in PBRMaterialSlots.SURFACE_PROPERTIES do
		local assetId = surface[slot]
		if type(assetId) ~= "string" or assetId == "" or PBRMaterialSlots.isPlaceholder(assetId) then
			return nil
		end
		resolved[property] = assetId
	end
	return resolved
end

function PBRMaterialSlots.validate(slot: string, assetId: string): (boolean, string?)
	local property = PBRMaterialSlots.SURFACE_PROPERTIES[slot]
	if not property then
		return false, "Unknown PBR slot"
	end
	if assetId == "" then
		return false, "Empty " .. slot .. " slot; export a real map before authoring"
	end
	if PBRMaterialSlots.isPlaceholder(assetId) then
		return false, "Placeholder " .. slot .. " slot; replace it in Studio"
	end
	if not string.match(assetId, "^rbxassetid://%d+$") then
		return false, "Expected rbxassetid://<numeric-id> for " .. slot
	end
	return true, nil
end

return PBRMaterialSlots
