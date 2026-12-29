local ctx = ...
local notif = ctx.notif
local vape = ctx.vape
local KnockbackDisplace
local KnockbackDisplaceMode
local KnockbackChance
local UpPower
local originalApplyKnockback
local hookedUtil
local installedHook
local hooked = false

local _cachedKnockbackUtil = nil
local function findKnockbackUtil()
	if _cachedKnockbackUtil and rawget(_cachedKnockbackUtil, 'applyKnockback') then
		return _cachedKnockbackUtil
	end
	if type(getgc) ~= 'function' then
		return nil
	end
	for _, v in getgc(true) do
		if type(v) == 'table' and rawget(v, 'applyKnockback') and rawget(v, 'getDirection') and rawget(v, 'applyKnockbackDirection') then
			_cachedKnockbackUtil = v
			return v
		end
	end
end

local function unhookKnockback()
	if hookedUtil and originalApplyKnockback then
		pcall(function()
			if rawget(hookedUtil, 'applyKnockback') == installedHook then
				hookedUtil.applyKnockback = originalApplyKnockback
			end
		end)
	end
	hookedUtil = nil
	installedHook = nil
	originalApplyKnockback = nil
	hooked = false
end

KnockbackDisplace = vape.Categories.Combat:CreateModule({
	Name = 'KnockbackDisplace',
	Function = function(callback)
		if callback then
			if hooked then
				return
			end
			local util = findKnockbackUtil()
			if not util then
				notif('KnockbackDisplace', 'Failed to hook knockback!', 3)
				KnockbackDisplace:Toggle()
				return
			end
			originalApplyKnockback = util.applyKnockback
			local capturedOriginal = originalApplyKnockback
			local hookFn = function(hrp, mass, sourcePos, modifier)
				if not capturedOriginal then
					return
				end
				if not KnockbackDisplace.Enabled then
					return capturedOriginal(hrp, mass, sourcePos, modifier)
				end
				if math.random(1, 100) > KnockbackChance.Value then
					return capturedOriginal(hrp, mass, sourcePos, modifier)
				end
				local dir = KnockbackDisplaceMode.Value
				if dir == 'Void' then
					hrp:ApplyImpulse(Vector3.new(0, -mass * 60, 0))
					return
				elseif dir == 'Up' then
					hrp:ApplyImpulse(Vector3.new(0, mass * UpPower.Value, 0))
					return
				else
					local hrpPos = hrp.Position
					local cf = hrp.CFrame
					local fakeSource
					if dir == 'Left' then
						fakeSource = hrpPos + cf.RightVector * 10
					elseif dir == 'Right' then
						fakeSource = hrpPos - cf.RightVector * 10
					elseif dir == 'Reverse' then
						if sourcePos then
							fakeSource = Vector3.new(2 * hrpPos.X - sourcePos.X, sourcePos.Y, 2 * hrpPos.Z - sourcePos.Z)
						end
					end
					return capturedOriginal(hrp, mass, fakeSource or sourcePos, modifier)
				end
			end
			util.applyKnockback = hookFn
			hookedUtil = util
			installedHook = hookFn
			hooked = true
		else
			unhookKnockback()
		end
	end,
	Tooltip = 'changes your knockback direction',
})

vape:Clean(unhookKnockback)

KnockbackDisplaceMode = KnockbackDisplace:CreateDropdown({
	Name = 'KnockbackDisplace',
	List = { 'Up', 'Left', 'Right', 'Reverse' },
	Default = 'Reverse',
	Tooltip = 'pick where ur knockback sends u gng',
	Function = function(val)
		if UpPower and UpPower.Object then
			UpPower.Object.Visible = val == 'Up'
		end
	end,
})
UpPower = KnockbackDisplace:CreateSlider({
	Name = 'up power',
	Min = 10,
	Max = 120,
	Default = 48,
	Visible = false,
	Tooltip = 'how hard u get launched up, higher means u go higher',
})
KnockbackChance = KnockbackDisplace:CreateSlider({
	Name = 'chance',
	Min = 0,
	Max = 100,
	Default = 100,
	Suffix = '%',
	Tooltip = 'how often it actually changes ur knockback, 100 means every hit',
})
task.defer(function()
	if UpPower and UpPower.Object then
		UpPower.Object.Visible = KnockbackDisplaceMode.Value == 'Up'
	end
end)
