--!strict
-- Pure 6-DOF hull sampling and flooding model. Roblox's physics solver owns the
-- rigid body; this module turns wave/submersion samples into forces. No client
-- input or client CFrame is accepted here.

local SeaMath = require(script.Parent.SeaMath)

local BoatPhysics = {}

export type HullSample = {
	localPosition: Vector3,
	area: number,
	maxSubmersion: number,
}

export type CompartmentDefinition = {
	name: string,
	capacity: number,
	integrity: number?,
	leakRate: number?,
	pumpRate: number?,
}

export type BoatDefinition = {
	name: string,
	dryMass: number,
	waterDensity: number?,
	gravity: number?,
	waterplaneArea: number,
	originToWaterline: number,
	maxDraft: number,
	buoyancyScale: number?,
	verticalDamping: number?,
	linearDrag: number?,
	quadraticDrag: number?,
	angularDamping: number?,
	engineForce: number?,
	reverseFactor: number?,
	steerTorque: number?,
	stormLeakThreshold: number?,
	stormDamage: number?,
	rogueDamage: number?,
	floodWeightScale: number?,
	samples: { HullSample },
	compartments: { CompartmentDefinition },
}

export type CompartmentState = {
	name: string,
	capacity: number,
	water: number,
	integrity: number,
	leakRate: number,
	pumpRate: number,
	leaking: boolean,
}

export type BoatState = {
	draft: number,
	heelDegrees: number,
	trimDegrees: number,
	floodRatio: number,
	stress: number,
	speed: number,
	throttle: number,
	steer: number,
	pumpActive: boolean,
	capsized: boolean,
	compartments: { CompartmentState },
	lastDamageAt: number,
}

export type SampleResult = {
	worldPosition: Vector3,
	pointVelocity: Vector3,
	submersion: number,
	force: number,
}

function BoatPhysics.newState(definition: BoatDefinition): BoatState
	local compartments: { CompartmentState } = {}
	for _, compartment in ipairs(definition.compartments) do
		table.insert(compartments, {
			name = compartment.name,
			capacity = math.max(compartment.capacity, 1),
			water = 0,
			integrity = SeaMath.clamp(compartment.integrity or 1, 0, 1),
			leakRate = math.max(compartment.leakRate or 0, 0),
			pumpRate = math.max(compartment.pumpRate or 0, 0),
			leaking = false,
		})
	end
	return {
		draft = 0,
		heelDegrees = 0,
		trimDegrees = 0,
		floodRatio = 0,
		stress = 0,
		speed = 0,
		throttle = 0,
		steer = 0,
		pumpActive = false,
		capsized = false,
		compartments = compartments,
		lastDamageAt = 0,
	}
end

function BoatPhysics.getFloodMass(state: BoatState): number
	local mass = 0
	for _, compartment in ipairs(state.compartments) do
		mass += compartment.water
	end
	return mass
end

function BoatPhysics.getFloodRatio(state: BoatState): number
	local water, capacity = 0, 0
	for _, compartment in ipairs(state.compartments) do
		water += compartment.water
		capacity += compartment.capacity
	end
	return capacity > 0 and SeaMath.clamp(water / capacity, 0, 1) or 0
end

function BoatPhysics.getDraft(definition: BoatDefinition, rootY: number, waveHeight: number): number
	return SeaMath.clamp(waveHeight - rootY + definition.originToWaterline, 0, definition.maxDraft)
end

function BoatPhysics.getHeelAndTrim(cframe: CFrame): (number, number)
	local pitch, _, roll = cframe:ToEulerAngles()
	return math.deg(roll), math.deg(pitch)
end

-- Each sample is an attachment on the physical hull root. The force is returned
-- in world coordinates and includes vertical surface damping. The caller applies
-- it with VectorForce at the corresponding attachment, preserving torque from
-- off-centre loading and therefore the boat's draft, heel and trim.
function BoatPhysics.computeSample(
	definition: BoatDefinition,
	sample: HullSample,
	rootCFrame: CFrame,
	linearVelocity: Vector3,
	angularVelocity: Vector3,
	waveField: any,
	time: number
): SampleResult
	local worldPosition = rootCFrame:PointToWorldSpace(sample.localPosition)
	local waveHeight = waveField:heightAt(worldPosition.X, worldPosition.Z, time)
	local submersion = SeaMath.clamp(waveHeight - worldPosition.Y, 0, sample.maxSubmersion)
	local pointVelocity = linearVelocity + angularVelocity:Cross(worldPosition - rootCFrame.Position)
	local density = definition.waterDensity or 10
	local gravity = definition.gravity or 196.2
	local buoyancy = density * gravity * sample.area * submersion * (definition.buoyancyScale or 1)
	local damping = -(definition.verticalDamping or 24) * sample.area * pointVelocity.Y
	return {
		worldPosition = worldPosition,
		pointVelocity = pointVelocity,
		submersion = submersion,
		force = math.max(buoyancy + damping, 0),
	}
end

-- Flooding is a mass source, not a cosmetic alpha change. A compartment with a
-- hole takes water until patched or pumped; excess water also reduces freeboard
-- through the flood mass force applied by BoatService.
function BoatPhysics.updateFlooding(
	definition: BoatDefinition,
	state: BoatState,
	delta: number,
	storm: number,
	rogue: number,
	random: Random,
	now: number
): { { name: string, severity: number, position: Vector3? } }
	local events: { { name: string, severity: number, position: Vector3? } } = {}
	local threshold = definition.stormLeakThreshold or 0.68
	local stormExcess = math.max(storm - threshold, 0)
	for _, compartment in ipairs(state.compartments) do
		local wasLeaking = compartment.leaking
		local stormStress = stormExcess * stormExcess * (definition.stormDamage or 0.018) * delta
		local rogueStress = rogue * rogue * (definition.rogueDamage or 0.12) * delta
		local integrityBefore = compartment.integrity
		compartment.integrity = SeaMath.clamp(compartment.integrity - stormStress - rogueStress, 0, 1)
		if compartment.integrity < 0.82 and random:NextNumber() < delta * (0.025 + storm * 0.07) then
			compartment.leakRate = math.max(compartment.leakRate, 1.5 + storm * 7)
		end
		local activeLeak = compartment.leakRate * delta
		compartment.water = SeaMath.clamp(compartment.water + activeLeak, 0, compartment.capacity)
		compartment.leaking = compartment.leakRate > 0.01 and compartment.water < compartment.capacity
		if state.pumpActive and compartment.pumpRate > 0 then
			compartment.water = math.max(compartment.water - compartment.pumpRate * delta, 0)
			if compartment.water <= 0.01 then
				compartment.leakRate = math.max(compartment.leakRate - delta * 2.5, 0)
			end
		end
		if not wasLeaking and compartment.leaking then
			table.insert(events, {
				name = "hullLeak",
				severity = SeaMath.clamp(1 - compartment.integrity + storm * 0.25, 0, 1),
			})
		end
		if integrityBefore > 0.2 and compartment.integrity <= 0.2 then
			table.insert(events, { name = "hullCritical", severity = 1 - compartment.integrity })
		end
	end
	state.floodRatio = BoatPhysics.getFloodRatio(state)
	state.capsized = state.floodRatio > 0.94 or math.abs(state.heelDegrees) > 72
	state.lastDamageAt = now
	return events
end

function BoatPhysics.calculateStress(definition: BoatDefinition, state: BoatState, heelDegrees: number): number
	local draftStress = SeaMath.clamp((state.draft - definition.maxDraft * 0.55) / (definition.maxDraft * 0.45), 0, 1)
	local heelStress = SeaMath.smoothstep(12, 55, math.abs(heelDegrees))
	return SeaMath.clamp(draftStress * 0.42 + state.floodRatio * 0.5 + heelStress * 0.38, 0, 1)
end

return BoatPhysics
