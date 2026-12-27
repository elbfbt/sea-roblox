--!strict
-- Server-owned food definitions. A physical food tool must carry FoodId and
-- BitesRemaining attributes; its Handle and optional FoodVisual/BiteN meshes
-- are authored in ServerStorage.SeaFoodTools, never supplied by a client.

local FoodCatalog = {}

export type BuffDefinition = {
	id: string,
	duration: number,
	warmth: number?,
	stamina: number?,
}

export type FoodDefinition = {
	id: string,
	displayName: string,
	bites: number,
	firstBiteDelay: number,
	biteInterval: number,
	digestion: number,
	nutrition: {
		hunger: number,
		hydration: number,
		health: number,
	},
	buff: BuffDefinition?,
	comfortDigestionMultiplier: number?,
}

local foods: { [string]: FoodDefinition } = {
	cooked_fish = {
		id = "cooked_fish",
		displayName = "Cooked fish",
		bites = 3,
		firstBiteDelay = 1.0,
		biteInterval = 1.0,
		digestion = 7,
		nutrition = { hunger = 40, hydration = 8, health = 12 },
		buff = { id = "Warm meal", duration = 180, warmth = 0.12, stamina = 0.08 },
		comfortDigestionMultiplier = 1.15,
	},
	cooked_mackerel = {
		id = "cooked_mackerel",
		displayName = "Seared mackerel",
		bites = 4,
		firstBiteDelay = 1.15,
		biteInterval = 1.05,
		digestion = 7,
		nutrition = { hunger = 42, hydration = 9, health = 14 },
		buff = { id = "Warm meal", duration = 180, warmth = 0.12, stamina = 0.08 },
		comfortDigestionMultiplier = 1.2,
	},
	smoked_fish = {
		id = "smoked_fish",
		displayName = "Smoked sea fish",
		bites = 4,
		firstBiteDelay = 1.05,
		biteInterval = 1.1,
		digestion = 9,
		nutrition = { hunger = 48, hydration = 4, health = 10 },
		buff = { id = "Ration", duration = 240, stamina = 0.12 },
		comfortDigestionMultiplier = 1.15,
	},
	burnt_fish = {
		id = "burnt_fish",
		displayName = "Charred fish",
		bites = 3,
		firstBiteDelay = 1,
		biteInterval = 0.9,
		digestion = 5,
		nutrition = { hunger = 22, hydration = 2, health = 0 },
		comfortDigestionMultiplier = 1,
	},
}

function FoodCatalog.get(id: string): FoodDefinition?
	return foods[id]
end

function FoodCatalog.getAll(): { FoodDefinition }
	local result = {}
	for _, food in pairs(foods) do
		table.insert(result, food)
	end
	return result
end

return FoodCatalog
