--!strict

-- Server-owned setting values. Wire keys match net.zap SettingKey (GDD §11.3).

export type Entitlements = {
	turbo: boolean,
	autoSkip: boolean,
}

local SLIDERS = {
	Shake = true,
	Music = true,
	SFX = true,
	UI = true,
}

local TOGGLES = {
	Flashes = true,
	Numbers = true,
	AutoPlace = true,
	ShowStones = true,
	Announcements = true,
	Spooky = true,
}

local DEFAULTS: { [string]: number } = {
	Shake = 60,
	Music = 60,
	SFX = 80,
	UI = 70,
	Flashes = 0,
	Numbers = 1,
	ClipCam = 1,
	SkipSpeed = 1,
	AutoPlace = 0,
	AutoSell = 1,
	AutoSkip = 0,
	ShowStones = 1,
	Announcements = 1,
	Spooky = 0,
}

local Settings = {
	defaults = DEFAULTS,
}

local function whole(value: unknown): number?
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value < 0 or value > 100 then
		return nil
	end
	return value
end

-- Accepts a client choice. SkipSpeed 2 needs Turbo. AutoSkip 1 needs the Auto Skip pass.
function Settings.accept(key: string, value: unknown, entitlements: Entitlements): number?
	local n = whole(value)
	if n == nil then
		return nil
	end
	if SLIDERS[key] == true then
		return n
	end
	if TOGGLES[key] == true then
		if n > 1 then
			return nil
		end
		return n
	end
	if key == "AutoSkip" then
		if n > 1 then
			return nil
		end
		if n == 1 and not entitlements.autoSkip then
			return nil
		end
		return n
	end
	if key == "ClipCam" or key == "AutoSell" or key == "SkipSpeed" then
		if n > 2 then
			return nil
		end
		if key == "SkipSpeed" and n == 2 and not entitlements.turbo then
			return nil
		end
		return n
	end
	return nil
end

-- Stored selection for the owner snapshot. Out-of-range values fall back to the default.
function Settings.read(stored: { [string]: number }?, key: string): number
	local fallback = DEFAULTS[key] or 0
	if stored == nil then
		return fallback
	end
	local accepted = Settings.accept(key, stored[key], { turbo = true, autoSkip = true })
	if accepted == nil then
		return fallback
	end
	return accepted
end

return Settings
