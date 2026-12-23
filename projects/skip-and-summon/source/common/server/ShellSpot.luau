--!strict

-- Shell distance from a position the server wrote (GDD §4.6). A client-moved root does not count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social = require(ReplicatedStorage.Shared.Config.Social)

export type Vec = {
	x: number,
	y: number,
	z: number,
}

local ShellSpot = {}

function ShellSpot.studs(a: Vec, b: Vec): number
	local dx = a.x - b.x
	local dy = a.y - b.y
	local dz = a.z - b.z
	local reach = math.sqrt(dx * dx + dy * dy + dz * dz)
	if reach ~= reach or reach == math.huge then
		return math.huge
	end
	return reach
end

-- Adopts the client root when the move fits the shell limit.
-- With `dt`, that limit is the stud budget for the elapsed second, so a one-frame teleport does not stick.
function ShellSpot.follow(serverPos: Vec, clientPos: Vec, dt: number?): (Vec, boolean)
	local moved = ShellSpot.studs(serverPos, clientPos)
	local window = Social.shellDistanceStuds
	if type(dt) == "number" and dt == dt and dt >= 0 and dt ~= math.huge then
		window = Social.shellDistanceStuds * dt
	end
	if moved > window then
		return serverPos, false
	end
	return clientPos, true
end

-- Distance from the server position to the tank. A client root past the limit fails closed.
function ShellSpot.shellDistance(serverPos: Vec, clientPos: Vec, tankPos: Vec): number
	if ShellSpot.studs(serverPos, clientPos) > Social.shellDistanceStuds then
		return math.huge
	end
	return ShellSpot.studs(serverPos, tankPos)
end

return ShellSpot
