--!strict

-- Description
local _ = [[
	A simple signal module that works like a bindable event.
]]

-----------------------------------
-- Module definition & state
-----------------------------------

local Signal = {}
Signal.__index = Signal

type Handler<T...> = (T...) -> ()

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = typeof(setmetatable(
	{} :: {
		_handlers: { [number]: Handler<T...> },
		_nextId: number,
	},
	Signal
))

-----------------------------------
-- Public functions
-----------------------------------

function Signal.new<T...>(): Signal<T...>
	return (setmetatable({ _handlers = {}, _nextId = 0 }, Signal) :: any) :: Signal<T...>
end

function Signal.Connect<T...>(self: Signal<T...>, fn: Handler<T...>): Connection
	self._nextId += 1
	local id = self._nextId
	self._handlers[id] = fn

	local connection: Connection
	connection = {
		Connected = true,
		Disconnect = function(_self: Connection)
			if not connection.Connected then
				return
			end
			connection.Connected = false
			self._handlers[id] = nil
		end,
	}
	return connection
end

function Signal.Once<T...>(self: Signal<T...>, fn: Handler<T...>): Connection
	local connection: Connection
	connection = self:Connect(function(...: T...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

function Signal.Fire<T...>(self: Signal<T...>, ...: T...)
	for id, fn in table.clone(self._handlers) do
		if self._handlers[id] then
			task.spawn(fn, ...)
		end
	end
end

function Signal.DisconnectAll<T...>(self: Signal<T...>)
	table.clear(self._handlers)
end

function Signal.Destroy<T...>(self: Signal<T...>)
	self:DisconnectAll()
end

return Signal
