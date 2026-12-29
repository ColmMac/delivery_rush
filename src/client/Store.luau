--!strict
-- Last known server state by topic, with listeners. Everything on screen derives from this.
local Store = {}

local values: { [string]: any } = {}
local listeners: { [string]: { (any) -> () } } = {}

function Store.get(topic: string): any
	return values[topic]
end

function Store.set(topic: string, value: any)
	values[topic] = value
	for _, listener in listeners[topic] or {} do
		task.spawn(listener, value)
	end
end

-- The opening scene, a race or a trailer has the player's attention: no windows and no prompts
function Store.busy(): boolean
	return not not (values.Cutscene or values.Race or values.Filming)
end

-- Calls back immediately when a value is already known
function Store.on(topic: string, listener: (any) -> ())
	listeners[topic] = listeners[topic] or {}
	table.insert(listeners[topic], listener)
	if values[topic] ~= nil then
		task.spawn(listener, values[topic])
	end
end

return Store
