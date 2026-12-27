--!strict
-- Starter hull numbers are in Roblox studs and game-calibrated mass units.
-- Calibrate waterDensity/area against the actual welded model's AssemblyMass
-- before shipping; do not tune by changing client-side visual scale.

return {
	skiff = {
		name = "Rough Timber Skiff",
		dryMass = 420,
		waterDensity = 10,
		gravity = 196.2,
		waterplaneArea = 72,
		originToWaterline = 1.35,
		maxDraft = 5.5,
		buoyancyScale = 1,
		verticalDamping = 28,
		linearDrag = 0.22,
		quadraticDrag = 0.004,
		angularDamping = 12,
		engineForce = 10500,
		reverseFactor = 0.42,
		steerTorque = 5200,
		stormLeakThreshold = 0.66,
		stormDamage = 0.012,
		rogueDamage = 0.095,
		floodWeightScale = 0.85,
		samples = {
			{ localPosition = Vector3.new(0, 0, -4), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(-2.2, 0, -2), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(2.2, 0, -2), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(0, 0, 0), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(-2.2, 0, 2), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(2.2, 0, 2), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(-1.8, 0, 4), area = 9, maxSubmersion = 2.6 },
			{ localPosition = Vector3.new(1.8, 0, 4), area = 9, maxSubmersion = 2.6 },
		},
		compartments = {
			{ name = "Fore peak", capacity = 150, integrity = 0.96, leakRate = 0, pumpRate = 18 },
			{ name = "Cabin bilge", capacity = 220, integrity = 0.9, leakRate = 0, pumpRate = 24 },
			{ name = "Stern locker", capacity = 170, integrity = 0.94, leakRate = 0, pumpRate = 16 },
		},
	},
}
