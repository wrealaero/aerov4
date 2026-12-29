local ctx = ...

local run = function(func)
	local ok, err = xpcall(func, function(e)
		return tostring(e) .. '\n' .. debug.traceback()
	end)
	if not ok then
		ctx.core.diagnostics:report('runtime', 'lobby', err)
	end
end

local cloneref = cloneref or function(obj)
	return obj
end

local playersService = cloneref(game:GetService('Players'))

local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))

local inputService = cloneref(game:GetService('UserInputService'))

local tweenService = cloneref(game:GetService('TweenService'))

local runService = cloneref(game:GetService('RunService'))

local lplr = playersService.LocalPlayer

local vape = shared.vape

local entitylib = vape.Libraries.entity

local notif = ctx.core.loader:require('libraries/interface.lua', 'interface').notif

ctx.bedwars = {}

local function formatNumber(n)
	local text = tostring(math.floor(n)):reverse():gsub('(%d%d%d)', '%1,'):reverse()
	return (text:gsub('^,', ''))
end

local function tryRequire(func)
	local ok, res = pcall(func)
	return ok and res or nil
end

ctx.cloneref = cloneref
ctx.entitylib = entitylib
ctx.formatNumber = formatNumber
ctx.inputService = inputService
ctx.lplr = lplr
ctx.notif = notif
ctx.playersService = playersService
ctx.replicatedStorage = replicatedStorage
ctx.run = run
ctx.runService = runService
ctx.tryRequire = tryRequire
ctx.tweenService = tweenService
ctx.vape = vape
