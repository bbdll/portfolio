--!strict

-- KeyCode names to actions. Gamepad names are the Roblox Enum.KeyCode names.

local MENUS: { [string]: string } = {
	DPadUp = "Aquarium",
	DPadRight = "Shop",
	DPadDown = "Lakes",
	DPadLeft = "Quests",
	One = "Aquarium",
	Two = "Shop",
	Three = "Lakes",
	Four = "Quests",
}

local LOCK: { [string]: boolean } = {
	ButtonA = true,
	ButtonR2 = true,
	Space = true,
}

local InputMap = {}

function InputMap.menu(key: string): string?
	return MENUS[key]
end

function InputMap.auto(key: string): boolean
	return key == "F" or key == "ButtonL1"
end

function InputMap.closeMenu(key: string): boolean
	return key == "ButtonB" or key == "Escape"
end

function InputMap.lock(key: string): boolean
	return LOCK[key] == true
end

function InputMap.reveal(key: string): string?
	if key == "ButtonX" or key == "E" then
		return "Place"
	end
	if key == "ButtonY" or key == "K" then
		return "Keep"
	end
	if key == "ButtonB" or key == "X" then
		return "Sell"
	end
	return nil
end

return InputMap
