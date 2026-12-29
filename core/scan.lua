local Scan = {}

local DEFAULT_BUDGET = 700
local MAX_CONSECUTIVE_ERRORS = 25

local function defaultChildren(node)
	return node:GetChildren()
end

local function defaultInside(root, node)
	return root:IsAncestorOf(node)
end

function Scan.run(options)
	local root = options.root
	local visit = options.visit
	local spawn = options.spawn
	local wait = options.wait
	local budgetLimit = options.budget or DEFAULT_BUDGET
	local getChildren = options.children or defaultChildren
	local isInside = options.isInside or defaultInside
	local report = options.report
	local state = {
		cancelled = false,
		done = false,
		visited = 0,
		skipped = 0,
		frames = 0,
		errors = 0,
		aborted = false,
	}

	if options.module then
		options.module:Clean(function()
			state.cancelled = true
		end)
	end

	local function finish()
		state.done = true
		if options.onDone then
			options.onDone(state)
		end
	end

	spawn(function()
		local stack = { root }
		local stamps = { 0 }
		local epoch = 0
		local budget = 0
		local consecutive = 0
		while #stack > 0 do
			if state.cancelled then
				return
			end
			local top = #stack
			local node = stack[top]
			local stamp = stamps[top]
			stack[top] = nil
			stamps[top] = nil
			if stamp ~= epoch and node ~= root and not isInside(root, node) then
				state.skipped += 1
			else
				local kids = getChildren(node)
				for index = 1, #kids do
					local child = kids[index]
					stack[#stack + 1] = child
					stamps[#stamps + 1] = epoch
					local ok, err = pcall(visit, child)
					state.visited += 1
					if ok then
						consecutive = 0
					else
						state.errors += 1
						consecutive += 1
						if report and state.errors == 1 then
							report(err)
						end
						if consecutive >= MAX_CONSECUTIVE_ERRORS then
							state.aborted = true
							if report then
								report('scan aborted after ' .. consecutive .. ' consecutive visit errors: ' .. tostring(err))
							end
							finish()
							return
						end
					end
				end
				budget += #kids
				if budget >= budgetLimit then
					budget = 0
					state.frames += 1
					wait()
					epoch += 1
					if state.cancelled then
						return
					end
				end
			end
		end
		finish()
	end)
	return state
end

return Scan
