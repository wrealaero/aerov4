local Loop = {}

local generations = {}

local DEFAULT_INTERVAL = 0.5
local DEFAULT_ERROR_INTERVAL = 5

function Loop.stop(key)
	generations[key] = (generations[key] or 0) + 1
end

function Loop.start(options)
	local key = options.key
	local body = options.body
	local isActive = options.isActive
	local spawn = options.spawn
	local wait = options.wait
	local report = options.report
	local interval = options.interval or DEFAULT_INTERVAL
	local errorInterval = options.errorInterval or DEFAULT_ERROR_INTERVAL

	generations[key] = (generations[key] or 0) + 1
	local mine = generations[key]

	local state = {
		iterations = 0,
		errors = 0,
		stopped = false,
	}

	spawn(function()
		repeat
			local ok, err = pcall(body, state)
			state.iterations += 1
			if not ok then
				state.errors += 1
				if report then
					report(err)
				end
			end
			wait(ok and interval or errorInterval)
			if generations[key] ~= mine then
				state.stopped = true
			end
		until state.stopped or not isActive()
		state.stopped = true
	end)

	return state
end

return Loop
