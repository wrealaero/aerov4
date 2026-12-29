local ctx = ...
local collection = ctx.collection
local entitylib = ctx.entitylib
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape
local ChestSteal
local Range
local Open
local Skywars
local TeamFilter
local Delays = setmetatable({}, { __mode = 'k' })

local function isTeamChest(chest)
	store.getChestTeam(chest)
	if not TeamFilter.Enabled then
		return false
	end
	return store.isMyTeamChest(chest)
end

local function lootChest(chest)
	chest = chest and chest.Value or nil
	if not chest then
		return
	end

	local chestitems = chest and chest:GetChildren() or {}
	if #chestitems > 1 and (Delays[chest] or 0) < tick() then
		Delays[chest] = tick() + 0.2
		ctx.bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(chest)

		for _, v in chestitems do
			if v:IsA('Accessory') then
				task.spawn(function()
					pcall(function()
						ctx.bedwars.Client:GetNamespace('Inventory'):Get('ChestGetItem'):CallServer(chest, v)
					end)
				end)
			end
		end

		ctx.bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(nil)
	end
end

local chestRun = 0
ChestSteal = vape.Categories.World:CreateModule({
	Name = 'ChestSteal',
	Function = function(callback)
		chestRun += 1
		local myRun = chestRun
		if callback then
			local chests = collection('chest', ChestSteal)
			repeat
				task.wait()
			until store.queueType ~= 'bedwars_test' or not ChestSteal.Enabled or myRun ~= chestRun
			if not ChestSteal.Enabled or myRun ~= chestRun then
				return
			end
			if (not Skywars.Enabled) or store.queueType:find('skywars') then
				local function step()
					if entitylib.isAlive and store.matchState ~= 2 then
						if Open.Enabled then
							if ctx.bedwars.AppController:isAppOpen('ChestApp') then
								lootChest(lplr.Character:FindFirstChild('ObservedChestFolder'))
							end
						else
							local localPosition = entitylib.character.RootPart.Position
							for _, v in chests do
								if (localPosition - v.Position).Magnitude <= Range.Value then
									if isTeamChest(v) then
										continue
									end
									lootChest(v:FindFirstChild('ChestFolderValue'))
								end
							end
						end
					end
					task.wait(0.1)
				end
				repeat
					local ok, err = pcall(step)
					if not ok then
						ctx.core.diagnostics:report('module', 'ChestSteal', tostring(err))
						task.wait(1)
					end
				until not ChestSteal.Enabled or myRun ~= chestRun
			end
		end
	end,
	Tooltip = 'takes items from near chests',
})
Range = ChestSteal:CreateSlider({
	Name = 'Range',
	Min = 0,
	Max = 18,
	Default = 18,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
Open = ChestSteal:CreateToggle({ Name = 'GUI Check' })
Skywars = ChestSteal:CreateToggle({
	Name = 'Only Skywars',
	Function = function()
		if ChestSteal.Enabled then
			ChestSteal:Toggle()
			ChestSteal:Toggle()
		end
	end,
})
TeamFilter = ChestSteal:CreateToggle({
	Name = 'Team Check',
	Default = false,
})
