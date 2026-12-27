--!strict
-- Only these server-side templates can be placed. Sizes are used for server
-- clearance tests; visual meshes must remain inside their declared bounds.

local BuildCatalog = {}

export type BuildDefinition = {
	id: string,
	template: string,
	size: Vector3,
	grid: number,
	reach: number,
	cost: { [string]: number },
	support: "water" | "surface",
	anchored: boolean,
	maxPerPlot: number?,
}

local definitions: { [string]: BuildDefinition } = {
	foundation = {
		id = "foundation",
		template = "SaltDeckFoundation",
		size = Vector3.new(12, 0.8, 12),
		grid = 12,
		reach = 34,
		cost = { timber = 8, rope = 1 },
		support = "water",
		anchored = true,
	},
	stilt = {
		id = "stilt",
		template = "BarnacleStilt",
		size = Vector3.new(1.2, 18, 1.2),
		grid = 12,
		reach = 30,
		cost = { timber = 4, iron = 2 },
		support = "surface",
		anchored = true,
	},
	cabin_wall = {
		id = "cabin_wall",
		template = "DampCabinWall",
		size = Vector3.new(12, 8, 0.6),
		grid = 12,
		reach = 30,
		cost = { timber = 6, iron = 1 },
		support = "surface",
		anchored = true,
	},
	rain_catcher = {
		id = "rain_catcher",
		template = "CanvasRainCatcher",
		size = Vector3.new(5, 2, 5),
		grid = 12,
		reach = 28,
		cost = { canvas = 4, rope = 2 },
		support = "surface",
		anchored = true,
	},
}

function BuildCatalog.get(id: string): BuildDefinition?
	return definitions[id]
end

function BuildCatalog.getAll(): { BuildDefinition }
	local result = {}
	for _, definition in pairs(definitions) do
		table.insert(result, definition)
	end
	return result
end

return BuildCatalog
