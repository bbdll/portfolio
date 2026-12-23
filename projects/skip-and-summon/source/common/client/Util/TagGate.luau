--!strict

-- CanQuery is armed once per model. Later heartbeats skip the descendant walk.

export type Mark = {
	plot: number,
	slot: number,
	creatureId: number,
}

local TagGate = {}

function TagGate.changed(prev: Mark?, item: Mark): boolean
	if prev == nil then
		return true
	end
	return prev.plot ~= item.plot or prev.slot ~= item.slot or prev.creatureId ~= item.creatureId
end

-- One walk when a model is taken, none when the same roster is still on screen.
function TagGate.heartbeat(
	live: { [string]: Mark },
	roster: { { key: string, plot: number, slot: number, creatureId: number } }
): number
	local walks = 0
	for _, item in roster do
		local prev = live[item.key]
		if TagGate.changed(prev, item) then
			walks += 1
			live[item.key] = {
				plot = item.plot,
				slot = item.slot,
				creatureId = item.creatureId,
			}
		end
	end
	return walks
end

return TagGate
