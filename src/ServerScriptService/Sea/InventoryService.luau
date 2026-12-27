--!strict
-- Small authoritative salvage inventory used by BuildService. Physical cargo
-- can feed add() at the dock; clients never write these values.

local Players = game:GetService("Players")

local InventoryService = {}
InventoryService.__index = InventoryService

local DEFAULTS = { timber = 48, iron = 24, rope = 18, canvas = 12 }

function InventoryService.new()
	local self = setmetatable({}, InventoryService)
	return self
end

function InventoryService._folder(self: any, player: Player): Folder
	local folder = player:FindFirstChild("SeaInventory")
	if folder and folder:IsA("Folder") then
		return folder
	end
	folder = Instance.new("Folder")
	folder.Name = "SeaInventory"
	folder.Parent = player
	for name, amount in pairs(DEFAULTS) do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Value = amount
		value.Parent = folder
	end
	return folder
end

function InventoryService.canAfford(self: any, player: Player, cost: { [string]: number }): boolean
	local folder = self:_folder(player)
	for name, amount in pairs(cost) do
		local value = folder:FindFirstChild(name)
		if not value or not value:IsA("IntValue") or value.Value < amount then
			return false
		end
	end
	return true
end

function InventoryService.spend(self: any, player: Player, cost: { [string]: number }): boolean
	if not self:canAfford(player, cost) then
		return false
	end
	local folder = self:_folder(player)
	for name, amount in pairs(cost) do
		local value = folder:FindFirstChild(name)
		if value and value:IsA("IntValue") then
			value.Value -= amount
		end
	end
	return true
end

function InventoryService.add(self: any, player: Player, item: string, amount: number)
	local folder = self:_folder(player)
	local value = folder:FindFirstChild(item)
	if not value or not value:IsA("IntValue") then
		value = Instance.new("IntValue")
		value.Name = item
		value.Parent = folder
	end
	value.Value = math.max(value.Value + math.floor(amount), 0)
	return value.Value
end

function InventoryService.start(self: any)
	local function prepare(player: Player)
		self:_folder(player)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		prepare(player)
	end
	Players.PlayerAdded:Connect(prepare)
end

return InventoryService
