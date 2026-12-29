local ctx = ...
local isFrozen = ctx.isFrozen
local vape = ctx.vape
local NoSlowdown
local SophiaCheck
local modifier
local originalAdd
local patchedAdd
local savedSlow = setmetatable({}, { __mode = 'k' })

local function respectFrozen()
	return SophiaCheck and SophiaCheck.Enabled and isFrozen(nil, 10)
end

local function removeSlow(data)
	if type(data) ~= 'table' then
		return false
	end

	local speed = tonumber(data.moveSpeedMultiplier)
	if not speed or speed >= 1 then
		return false
	end

	if savedSlow[data] == nil then
		savedSlow[data] = data.moveSpeedMultiplier
	end

	data.moveSpeedMultiplier = 1
	return true
end

local function restoreSlow()
	for data, speed in savedSlow do
		data.moveSpeedMultiplier = speed
	end

	table.clear(savedSlow)

	if modifier and type(modifier.updateModifiers) == 'function' then
		pcall(modifier.updateModifiers, modifier)
	end
end

NoSlowdown = vape.Categories.Blatant:CreateModule({
	Name = 'NoSlowdown',
	Function = function(enabled)
		if enabled then
			local sprint = ctx.bedwars.SprintController
			if not sprint then
				return
			end

			modifier = sprint:getMovementStatusModifier()
			if not modifier or type(modifier.addModifier) ~= 'function' then
				return
			end

			originalAdd = modifier.addModifier
			local savedAdd = originalAdd

			patchedAdd = function(self, data)
				if not respectFrozen() then
					removeSlow(data)
				end
				return savedAdd(self, data)
			end

			modifier.addModifier = patchedAdd

			if not respectFrozen() then
				local changed = false

				for key, value in modifier.modifiers or {} do
					local data = type(value) == 'table' and value or (type(key) == 'table' and key or nil)

					if data and removeSlow(data) then
						changed = true
					end
				end

				if changed and type(modifier.updateModifiers) == 'function' then
					pcall(modifier.updateModifiers, modifier)
				end
			end
		else
			if modifier and modifier.addModifier == patchedAdd then
				modifier.addModifier = originalAdd
			end

			restoreSlow()
			modifier = nil
			originalAdd = nil
			patchedAdd = nil
		end
	end,
	Tooltip = 'prevents slowing down when using items.',
})

SophiaCheck = NoSlowdown:CreateToggle({
	Name = 'Sophia Check',
	Default = false,
})
