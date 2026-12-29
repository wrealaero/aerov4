local ctx = ...
local vape = ctx.vape
local interface = ctx.core.loader:require('libraries/interface.lua', 'interface')
local addBlur = interface.addBlur
local getTableSize = interface.getTableSize
local notif = interface.notif
local removeTags = interface.removeTags

if not vape.Clean then
	vape.Connections = vape.Connections or {}
	function vape:Clean(obj)
		table.insert(self.Connections, type(obj) == 'function' and { Disconnect = obj } or obj)
	end
end

if not vape.Remove then
	function vape:Remove() end
end

local function wrapModuleFunction(settings)
	local fn = type(settings) == 'table' and settings.Function
	if type(fn) ~= 'function' then
		return
	end
	local enableThread
	settings.Function = function(state, ...)
		local current = coroutine.running()
		if state and enableThread and enableThread ~= current and coroutine.status(enableThread) == 'suspended' then
			pcall(task.cancel, enableThread)
		end
		if state then
			enableThread = current
		end
		return fn(state, ...)
	end
end

for _, holder in { vape.Categories or {}, { vape.Legit } } do
	for _, category in holder do
		if type(category) == 'table' and type(category.CreateModule) == 'function' and not category.AeroWrapped then
			local createModule = category.CreateModule
			category.AeroWrapped = true
			category.CreateModule = function(self, settings, ...)
				wrapModuleFunction(settings)
				return createModule(self, settings, ...)
			end
		end
	end
end

local entitylib = vape.Libraries.entity

local targetinfo = vape.Libraries.targetinfo

local sessioninfo = vape.Libraries.sessioninfo

local uipallet = vape.Libraries.uipallet

local color = vape.Libraries.color

local whitelist = {
	get = function()
		return nil, true
	end,
	tag = function()
		return ''
	end,
	customtags = {},
}

local prediction = vape.Libraries.prediction

local getfontsize = vape.Libraries.getfontsize

local getcustomasset = vape.Libraries.getcustomasset

ctx.addBlur = addBlur
ctx.color = color
ctx.entitylib = entitylib
ctx.getcustomasset = getcustomasset
ctx.getTableSize = getTableSize
ctx.getfontsize = getfontsize
ctx.notif = notif
ctx.prediction = prediction
ctx.removeTags = removeTags
ctx.sessioninfo = sessioninfo
ctx.targetinfo = targetinfo
ctx.uipallet = uipallet
ctx.whitelist = whitelist
