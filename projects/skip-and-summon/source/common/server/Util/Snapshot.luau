--!strict

-- Deep copy of profile-shaped tables. A failed mutation restores the copy in place.

local Snapshot = {}

local function cloneAny(value: unknown): unknown
	if type(value) ~= "table" then
		return value
	end
	local copy: { [unknown]: unknown } = {}
	for key, child in value :: { [unknown]: unknown } do
		copy[key] = cloneAny(child)
	end
	return copy
end

-- Independent copy. Nested tables are not shared with `value`.
function Snapshot.clone<T>(value: T): T
	return cloneAny(value) :: T
end

-- Replaces `target`'s keys with `source`. The table identity of `target` stays.
function Snapshot.restore(target: { [unknown]: unknown }, source: { [unknown]: unknown })
	for key in target do
		target[key] = nil
	end
	for key, value in source do
		target[key] = value
	end
end

-- Runs `work` on `target`. On error the previous contents are put back and the error is returned.
function Snapshot.apply<T>(target: T, work: (T) -> any): (boolean, any)
	local saved = cloneAny(target) :: { [unknown]: unknown }
	local ok, result = pcall(work, target)
	if not ok then
		-- any: restore accepts the generic target as a plain table.
		Snapshot.restore(target :: any, saved)
		return false, result
	end
	return true, result
end

return Snapshot
