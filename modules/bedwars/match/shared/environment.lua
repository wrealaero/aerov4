local ctx = ...

task.wait()

local vapeEvents = setmetatable({}, {
	__index = function(self, index)
		self[index] = Instance.new('BindableEvent')
		return self[index]
	end,
})

getgenv().vapeEvents = vapeEvents

local cloneref = cloneref or function(obj)
	return obj
end

local playersService = cloneref(game:GetService('Players'))

local collectionService = cloneref(game:GetService('CollectionService'))

local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))

local runService = cloneref(game:GetService('RunService'))

local inputService = cloneref(game:GetService('UserInputService'))

local tweenService = cloneref(game:GetService('TweenService'))

local httpService = cloneref(game:GetService('HttpService'))

local contextActionService = cloneref(game:GetService('ContextActionService'))

local guiService = cloneref(game:GetService('GuiService'))

local coreGui = cloneref(game:GetService('CoreGui'))

local VirtualInputManager = cloneref(game:GetService('VirtualInputManager'))

local isnetworkowner = identifyexecutor and table.find({ 'Delta', 'Volt' }, ({ identifyexecutor() })[1]) and isnetworkowner
	or function()
		return true
	end

ctx.gameCamera = workspace.CurrentCamera

local lplr = playersService.LocalPlayer

local vape = shared.vape

ctx.VirtualInputManager = VirtualInputManager
ctx.cloneref = cloneref
ctx.collectionService = collectionService
ctx.contextActionService = contextActionService
ctx.coreGui = coreGui
ctx.guiService = guiService
ctx.httpService = httpService
ctx.inputService = inputService
ctx.isnetworkowner = isnetworkowner
ctx.lplr = lplr
ctx.playersService = playersService
ctx.replicatedStorage = replicatedStorage
ctx.runService = runService
ctx.tweenService = tweenService
ctx.vape = vape
ctx.vapeEvents = vapeEvents
