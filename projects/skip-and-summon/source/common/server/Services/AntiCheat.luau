--!strict

-- Violation window and the rolling throw log (GDD §14.5). Perfect play is not a violation.

local Players = game:GetService("Players")

local Thresholds = require(script.Parent.Parent.Config.AntiCheat)
local WarnGate = require(script.Parent.Parent.Util.WarnGate)

export type ThrowStat = {
	perfectPower: boolean,
	perfectAngle: boolean,
}

local violations: { [Player]: { number } } = {}
local floodGate: WarnGate.Gate = {}
local throws: { [Player]: { ThrowStat } } = {}

local AntiCheat = {}

function AntiCheat.init() end

function AntiCheat.clear(player: Player)
	violations[player] = nil
	throws[player] = nil
	WarnGate.clearPrefix(floodGate, `{player.UserId}:`)
end

-- Logs the reason with the user id. Five protocol violations inside 10 minutes kick.
function AntiCheat.flag(player: Player, reason: string)
	warn(`AntiCheat user {player.UserId}: {reason}`)
	local now = os.clock()
	local kept: { number } = {}
	local previous = violations[player]
	if previous ~= nil then
		for _, at in previous do
			if now - at <= Thresholds.violationWindowSec then
				table.insert(kept, at)
			end
		end
	end
	table.insert(kept, now)
	violations[player] = kept
	if #kept >= Thresholds.kickAfterViolations and player.Parent == Players then
		player:Kick("Please rejoin.")
	end
end

-- Rate-limit hits. Warn through the gate. They are not protocol violations and do not kick.
function AntiCheat.noteFlood(player: Player)
	local count = WarnGate.note(floodGate, `{player.UserId}:flood`, os.clock(), Thresholds.floodWindowSec)
	if count == nil then
		return
	end
	if count == 1 then
		warn(`AntiCheat user {player.UserId}: remote flood`)
	else
		warn(`AntiCheat user {player.UserId}: remote flood repeated {count}`)
	end
end

-- Keeps the last 100 throws. The window is for review; it does not kick.
function AntiCheat.recordThrow(player: Player, stat: ThrowStat)
	local list = throws[player]
	if list == nil then
		list = {}
		throws[player] = list
	end
	table.insert(list, stat)
	local cap = Thresholds.violationWindowThrows
	while #list > cap do
		table.remove(list, 1)
	end
end

function AntiCheat.start()
	Players.PlayerRemoving:Connect(AntiCheat.clear)
end

return AntiCheat
