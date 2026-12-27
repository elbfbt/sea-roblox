--!strict
-- Shared, allocation-light math used by the authoritative ocean and boat simulation.

local SeaMath = {}

function SeaMath.clamp(value: number, lower: number, upper: number): number
	return math.max(lower, math.min(upper, value))
end

function SeaMath.lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

function SeaMath.invLerp(a: number, b: number, value: number): number
	if math.abs(b - a) < 1e-6 then
		return 0
	end
	return SeaMath.clamp((value - a) / (b - a), 0, 1)
end

function SeaMath.smoothstep(edge0: number, edge1: number, value: number): number
	local t = SeaMath.invLerp(edge0, edge1, value)
	return t * t * (3 - 2 * t)
end

-- Frame-rate independent exponential damping. lambda is the fraction of the
-- remaining error removed per second, not a hard-coded delta-time multiplier.
function SeaMath.damp(current: number, target: number, lambda: number, delta: number): number
	return SeaMath.lerp(current, target, 1 - math.exp(-lambda * math.max(delta, 0)))
end

function SeaMath.snap(value: number, grid: number): number
	if grid <= 0 then
		return value
	end
	return math.floor(value / grid + 0.5) * grid
end

function SeaMath.snapAngle(angle: number, grid: number): number
	if grid <= 0 then
		return angle
	end
	return math.floor(angle / grid + 0.5) * grid
end

function SeaMath.isFiniteNumber(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

function SeaMath.isFiniteVector3(value: Vector3): boolean
	return SeaMath.isFiniteNumber(value.X)
		and SeaMath.isFiniteNumber(value.Y)
		and SeaMath.isFiniteNumber(value.Z)
end

function SeaMath.isFiniteCFrame(value: CFrame): boolean
	local x, y, z = value.Position.X, value.Position.Y, value.Position.Z
	return SeaMath.isFiniteNumber(x)
		and SeaMath.isFiniteNumber(y)
		and SeaMath.isFiniteNumber(z)
		and SeaMath.isFiniteVector3(value.LookVector)
end

function SeaMath.clampMagnitude(value: Vector3, maximum: number): Vector3
	if value.Magnitude <= maximum then
		return value
	end
	return value.Unit * maximum
end

function SeaMath.degrees(value: number): number
	return math.deg(value)
end

return SeaMath
