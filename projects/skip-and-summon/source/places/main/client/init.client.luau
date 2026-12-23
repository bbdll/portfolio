--!strict

type Controller = {
	init: () -> (),
	start: () -> (),
	step: ((number) -> ())?,
}

local function collect(folder: Instance): { ModuleScript }
	local modules: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a: ModuleScript, b: ModuleScript)
		return a.Name < b.Name
	end)
	return modules
end

local REQUIRED = {
	"CameraController",
	"RevealController",
	"SkipController",
	"StoneRenderer",
}

local function boot(folder: Instance)
	local modules = collect(folder)
	local have: { [string]: boolean } = {}
	for _, moduleScript in modules do
		have[moduleScript.Name] = true
	end
	for _, name in REQUIRED do
		if have[name] ~= true then
			error(`Missing controller {folder:GetFullName()}.{name}`)
		end
	end
	table.sort(modules, function(a: ModuleScript, b: ModuleScript)
		local aLast = a.Name == "SkipController"
		local bLast = b.Name == "SkipController"
		if aLast ~= bLast then
			return not aLast
		end
		return a.Name < b.Name
	end)
	local loaded: { Controller } = {}
	for _, moduleScript in modules do
		local controller = require(moduleScript) :: Controller
		if type(controller.init) ~= "function" or type(controller.start) ~= "function" then
			error(`{moduleScript:GetFullName()} must export init() and start()`)
		end
		table.insert(loaded, controller)
	end
	for _, controller in loaded do
		controller.init()
	end
	local steps: { [string]: (number) -> () } = {}
	for index, controller in loaded do
		controller.start()
		if controller.step then
			steps[modules[index].Name] = controller.step
		end
	end
	-- Night supplies the blend to Zone, then Event applies weather and Aquarium moves its glints.
	local updates: { (number) -> () } = {}
	for _, name in
		{
			"NightController",
			"ZoneController",
			"EventController",
			"AquariumController",
			"PetController",
			"FunController",
			"HUDController",
		}
	do
		local step = assert(steps[name], name)
		table.insert(updates, step)
	end
	-- One clock for followers, tanks, plants, targets and ambient effects.
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		for _, step in updates do
			step(dt)
		end
	end)
end

local controllers = script:FindFirstChild("Controllers")
if controllers ~= nil then
	boot(controllers)
end
