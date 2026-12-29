local ctx = ...
local isFriend = ctx.isFriend
local isTarget = ctx.isTarget
local lplr = ctx.lplr
local playersService = ctx.playersService
local updateVelocity = ctx.updateVelocity
local vape = ctx.vape

ctx.entitylib.getUpdateConnections = function(ent)
	local hum = ent.Humanoid
	return {
		hum:GetPropertyChangedSignal('Health'),
		hum:GetPropertyChangedSignal('MaxHealth'),
		{
			Connect = function()
				ent.Friend = ent.Player and isFriend(ent.Player) or nil
				ent.Target = ent.Player and isTarget(ent.Player) or nil
				return {
					Disconnect = function() end,
				}
			end,
		},
	}
end

ctx.entitylib.targetCheck = function(ent)
	if ent.TeamCheck then
		return ent:TeamCheck()
	end
	if ent.NPC then
		return true
	end
	if isFriend(ent.Player) then
		return false
	end
	if vape.Categories.Main.Options['Teams by server'].Enabled then
		if not lplr.Team then
			return true
		end
		if not ent.Player.Team then
			return true
		end
		if ent.Player.Team ~= lplr.Team then
			return true
		end
		return #ent.Player.Team:GetPlayers() == #playersService:GetPlayers()
	end
	return true
end

ctx.entitylib.getEntityColor = function(ent)
	ent = ent.Player
	if not (ent and vape.Categories.Main.Options['Use team color'].Enabled) then
		return
	end
	if isFriend(ent, true) then
		return Color3.fromHSV(
			vape.Categories.Friends.Options['Friends color'].Hue,
			vape.Categories.Friends.Options['Friends color'].Sat,
			vape.Categories.Friends.Options['Friends color'].Value
		)
	end
	return tostring(ent.TeamColor) ~= 'White' and ent.TeamColor.Color or nil
end

vape:Clean(function()
	ctx.entitylib.kill()
	ctx.entitylib = nil
end)

vape:Clean(vape.Categories.Friends.Update.Event:Connect(function()
	ctx.entitylib.refresh()
end))

vape:Clean(vape.Categories.Targets.Update.Event:Connect(function()
	ctx.entitylib.refresh()
end))

vape:Clean(ctx.entitylib.Events.LocalAdded:Connect(updateVelocity))

vape:Clean(workspace:GetPropertyChangedSignal('CurrentCamera'):Connect(function()
	ctx.gameCamera = workspace.CurrentCamera or workspace:FindFirstChildWhichIsA('Camera')
end))

ctx.entitylib.start()
