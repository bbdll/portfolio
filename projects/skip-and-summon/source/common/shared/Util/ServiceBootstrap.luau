--!strict

local REPLICATION_TIMEOUT = 15

type Service = {
	init: () -> (),
	start: () -> (),
}

local ServiceBootstrap = {}

local initialized: { [Service]: boolean } = {}
local started: { [Service]: boolean } = {}

local function childModule(container: Instance, name: string, waitForReplication: boolean): ModuleScript
	local child: Instance? = if waitForReplication
		then container:WaitForChild(name, REPLICATION_TIMEOUT)
		else container:FindFirstChild(name)
	if child == nil or not child:IsA("ModuleScript") then
		error(`Missing ModuleScript {container:GetFullName()}.{name}`, 2)
	end
	return child
end

-- Requires `order`, then calls Init for each, then Start for each. Errors if a module is missing or ran before.
function ServiceBootstrap.run(container: Instance, order: { string }, waitForReplication: boolean)
	local loaded: { Service } = {}
	for _, name in order do
		local moduleScript = childModule(container, name, waitForReplication)
		local service = require(moduleScript) :: Service
		if initialized[service] or started[service] then
			error(`{container:GetFullName()}.{name} already bootstrapped`, 2)
		end
		for _, earlier in loaded do
			if earlier == service then
				error(`{container:GetFullName()}.{name} is listed twice`, 2)
			end
		end
		table.insert(loaded, service)
	end

	for _, service in loaded do
		service.init()
		initialized[service] = true
	end

	for index, service in loaded do
		local name = order[index]
		if started[service] then
			error(`{container:GetFullName()}.{name}.start already ran`, 2)
		end
		service.start()
		started[service] = true
	end
end

return ServiceBootstrap
