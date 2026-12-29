local ctx = ...

local queue_on_teleport = queue_on_teleport or function() end

local cloneref = cloneref or function(obj)
	return obj
end

local playersService = cloneref(game:GetService('Players'))

local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))

local runService = cloneref(game:GetService('RunService'))

local inputService = cloneref(game:GetService('UserInputService'))

local tweenService = cloneref(game:GetService('TweenService'))

local lightingService = cloneref(game:GetService('Lighting'))

local marketplaceService = cloneref(game:GetService('MarketplaceService'))

local teleportService = cloneref(game:GetService('TeleportService'))

local httpService = cloneref(game:GetService('HttpService'))

local guiService = cloneref(game:GetService('GuiService'))

local groupService = cloneref(game:GetService('GroupService'))

local textChatService = cloneref(game:GetService('TextChatService'))

local contextService = cloneref(game:GetService('ContextActionService'))

local collectionService = cloneref(game:GetService('CollectionService'))

local coreGui = cloneref(game:GetService('CoreGui'))

local isnetworkowner = identifyexecutor and table.find({ 'AWP', 'Nihon' }, ({ identifyexecutor() })[1]) and isnetworkowner
	or function()
		return true
	end

ctx.gameCamera = workspace.CurrentCamera or workspace:FindFirstChildWhichIsA('Camera')

local lplr = playersService.LocalPlayer

local assetfunction = getcustomasset

local vape = shared.vape

ctx.assetfunction = assetfunction
ctx.cloneref = cloneref
ctx.collectionService = collectionService
ctx.contextService = contextService
ctx.coreGui = coreGui
ctx.groupService = groupService
ctx.guiService = guiService
ctx.httpService = httpService
ctx.inputService = inputService
ctx.isnetworkowner = isnetworkowner
ctx.lightingService = lightingService
ctx.lplr = lplr
ctx.marketplaceService = marketplaceService
ctx.playersService = playersService
ctx.queue_on_teleport = queue_on_teleport
ctx.replicatedStorage = replicatedStorage
ctx.runService = runService
ctx.teleportService = teleportService
ctx.textChatService = textChatService
ctx.tweenService = tweenService
ctx.vape = vape
