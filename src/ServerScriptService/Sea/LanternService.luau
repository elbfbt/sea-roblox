--!strict
-- Server-side lantern budget audit. Lights must live inside an authored lamp
-- mesh tagged SeaLamp=true. Neon is forbidden; only a bounded number of hero
-- lanterns may cast shadows. This never converts a lamp to plastic.

local RunService = game:GetService("RunService")
local LightingConfig = require(game:GetService("ReplicatedStorage").Sea.Shared.LightingConfig)

local LanternService = {}
LanternService.__index = LanternService

function LanternService.new(boatsFolder: Instance, plotsFolder: Instance)
	local self = setmetatable({}, LanternService)
	self.boatsFolder = boatsFolder
	self.plotsFolder = plotsFolder
	self.accumulator = 0
	self.started = false
	return self
end

function LanternService._auditRoot(self: any, root: Instance, limit: number, globalBudget: { count: number }): number
	local heroCount = 0
	for _, descendant in ipairs(root:GetDescendants()) do
		if descendant:IsA("PointLight") or descendant:IsA("SpotLight") then
			local light = descendant
			local parent = light.Parent
			local lampPart = parent and parent:IsA("BasePart") and parent or nil
			local validLamp = lampPart ~= nil and lampPart:GetAttribute("SeaLamp") == true
			local neon = lampPart ~= nil and lampPart.Material == Enum.Material.Neon
			local hero = lampPart ~= nil and lampPart:GetAttribute("SeaHeroLantern") == true
			if not validLamp or neon or (hero and (heroCount >= limit or globalBudget.count >= LightingConfig.LANTERN_BUDGET.Global)) then
				light:SetAttribute("SeaBudgetDisabled", true)
				light.Enabled = false
				light.Shadows = false
			else
				light.Shadows = hero == true
				-- Restore only lights disabled by this audit; fuel switches and
				-- intentional authored-off lamps stay off.
				if light:GetAttribute("SeaBudgetDisabled") == true then
					light.Enabled = true
					light:SetAttribute("SeaBudgetDisabled", nil)
				end
				if hero then
					heroCount += 1
					globalBudget.count += 1
				end
			end
		end
	end
	return heroCount
end

function LanternService.audit(self: any)
	local globalBudget = { count = 0 }
	for _, boat in ipairs(self.boatsFolder:GetChildren()) do
		self:_auditRoot(boat, LightingConfig.LANTERN_BUDGET.PerBoat, globalBudget)
	end
	for _, plot in ipairs(self.plotsFolder:GetChildren()) do
		self:_auditRoot(plot, LightingConfig.LANTERN_BUDGET.PerPlot, globalBudget)
	end
end

function LanternService.start(self: any)
	if self.started then
		return
	end
	self.started = true
	RunService.Heartbeat:Connect(function(_, delta)
		self.accumulator += delta
		if self.accumulator >= 2 then
			self.accumulator = 0
			self:audit()
		end
	end)
end

return LanternService
