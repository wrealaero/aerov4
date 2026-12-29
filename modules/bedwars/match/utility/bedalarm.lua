local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local lplr = ctx.lplr
local newRun = ctx.newRun
local notif = ctx.notif
local vape = ctx.vape
local BedAlarm
local Types
local Distance
local SoundVolume
local HighlightEnemies
local PearlAlert
local ShowAlarm
local highlights = {}
local ownsModel = false
local lastModel = 0
local lastSound = 0
local nearState = { active = false, at = 0 }
local pearlState = { active = false, at = 0 }
local REPEAT = 10
local MODEL_EVERY = 3

local function identity(fn)
	local old
	if vape.ThreadFix and getthreadidentity and setthreadidentity then
		old = getthreadidentity()
		setthreadidentity(8)
	end
	local ok, res = pcall(fn)
	if old then
		setthreadidentity(old)
	end
	return ok, res
end

local function teamId()
	local ok, team = pcall(function()
		return ctx.bedwars.TeamController:getPlayerTeam(lplr)
	end)
	if ok and team and team.id then
		return team.id
	end
	return tonumber(lplr:GetAttribute('Team'))
end

local function getBed()
	local myTeam = lplr:GetAttribute('Team')
	if not myTeam then
		return nil
	end
	for _, bed in collectionService:GetTagged('bed') do
		if bed.Parent then
			local bedTeam = bed:GetAttribute('TeamID') or bed:GetAttribute('Team') or bed:GetAttribute('TeamId')
			if bed:GetAttribute('Team' .. myTeam .. 'NoBreak') or (bedTeam and tonumber(bedTeam) == tonumber(myTeam)) then
				return bed
			end
		end
	end
	return nil
end

local function modelMap()
	local controller = ctx.bedwars.BedAlarmController
	return controller and controller.bedAlarmModelMap
end

local function modelOn()
	return ShowAlarm.Enabled and Types.Value == 'Bedwars'
end

local function showModel(bedPos)
	local controller = ctx.bedwars.BedAlarmController
	local map = modelMap()
	local team = teamId()
	if not (controller and map and team) then
		return
	end
	if map[team] then
		return
	end
	local ok = identity(function()
		controller:getOrCreateBedAlarmModel(team, bedPos)
	end)
	ownsModel = ok and map[team] ~= nil
end

local function triggerModel(bedPos)
	local controller = ctx.bedwars.BedAlarmController
	local team = teamId()
	if not (controller and team) then
		return
	end
	pcall(function()
		controller:triggerBedAlarmModel({ bedPosition = bedPos, teamId = team })
	end)
end

local function hideModel()
	local map = modelMap()
	local team = teamId()
	if ownsModel and map and team and map[team] then
		map[team]:Destroy()
		map[team] = nil
	end
	ownsModel = false
end

local function setHighlight(ent)
	local char = ent.Character
	local current = highlights[ent]
	if current and current.Parent == char then
		return
	end
	if current then
		current:Destroy()
	end
	if not char then
		return
	end
	local highlight = Instance.new('Highlight')
	highlight.Name = 'BedAlarmHighlight'
	highlight.Adornee = char
	highlight.FillColor = Color3.fromRGB(255, 80, 80)
	highlight.OutlineColor = Color3.fromRGB(255, 100, 100)
	highlight.FillTransparency = 0.6
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = char
	highlights[ent] = highlight
end

local function clearHighlights(keep)
	for ent, highlight in highlights do
		if not (keep and keep[ent]) then
			highlight:Destroy()
			highlights[ent] = nil
		end
	end
end

local function holdsPearl(char)
	local held = char:FindFirstChild('PublicHandInvItem')
	if held and held:IsA('ObjectValue') and held.Value and held.Value.Name == 'telepearl' then
		return true
	end
	return char:FindFirstChild('telepearl') ~= nil
end

local function notify(text)
	if Types.Value == 'Vape' then
		notif('BedAlarm', text, 5, 'alert')
	else
		pcall(function()
			ctx.bedwars.NotificationController:sendInfoNotification({ message = '[Bed Alarm]: ' .. text })
		end)
	end
end

local function track(state, present, now, first, again)
	if not present then
		state.active = false
		return
	end
	if not state.active then
		state.active = true
		state.at = now
		notify(first)
	elseif now - state.at >= REPEAT then
		state.at = now
		notify(again)
	end
end

local function ring(bedPos, now)
	if now >= lastModel then
		lastModel = now + MODEL_EVERY
		if modelOn() then
			triggerModel(bedPos)
		end
	end
	if now >= lastSound then
		lastSound = now + 1.2
		local away = entitylib.isAlive and (entitylib.character.RootPart.Position - bedPos).Magnitude or 0
		local sound = away >= 30 and ctx.bedwars.SoundList.BED_ALARM_TRIGGERED_FAR or ctx.bedwars.SoundList.BED_ALARM
		if not pcall(ctx.bedwars.SoundManager.playSound, ctx.bedwars.SoundManager, sound, { volumeMultiplier = SoundVolume.Value }) then
			pcall(ctx.bedwars.SoundManager.playSound, ctx.bedwars.SoundManager, sound)
		end
	end
end

BedAlarm = vape.Categories.Utility:CreateModule({
	Name = 'BedAlarm',
	Function = function(callback)
		local alive = newRun(BedAlarm)
		if callback then
			lastModel, lastSound = 0, 0
			nearState.active, pearlState.active = false, false
			task.spawn(function()
				local bed
				local function step()
					if not (bed and bed.Parent) then
						bed = getBed()
					end
					if bed and entitylib.isAlive then
						local bedPos = bed:GetPivot().Position
						if modelOn() then
							showModel(bedPos)
						end
						local found = entitylib.AllPosition({ Origin = bedPos, Range = Distance.Value, Part = 'RootPart', Players = true })
						local now = os.clock()
						local pearls = false
						if PearlAlert.Enabled then
							for _, ent in found do
								if ent.Character and holdsPearl(ent.Character) then
									pearls = true
									break
								end
							end
						end
						track(nearState, #found > 0, now, 'someone is at ur bed gng', 'theyre still at ur bed gng')
						track(
							pearlState,
							pearls,
							now,
							'someone is holding a pearl near ur bed gng',
							'theyre still holding a pearl near ur bed gng'
						)
						if #found > 0 then
							ring(bedPos, now)
						end
						if HighlightEnemies.Enabled then
							local keep = {}
							for _, ent in found do
								keep[ent] = true
								setHighlight(ent)
							end
							clearHighlights(keep)
						else
							clearHighlights()
						end
					else
						nearState.active, pearlState.active = false, false
						clearHighlights()
					end
					task.wait(0.2)
				end
				while alive() do
					local ok, err = pcall(step)
					if not ok then
						ctx.core.diagnostics:report('module', 'BedAlarm', tostring(err))
						task.wait(1)
					end
				end
			end)
		else
			clearHighlights()
			hideModel()
		end
	end,
	Tooltip = 'tells u when someone gets close to ur bed',
})
Types = BedAlarm:CreateDropdown({
	Name = 'Notification Type',
	List = { 'Vape', 'Bedwars' },
	Default = 'Bedwars',
	Function = function()
		if ShowAlarm and ShowAlarm.Object then
			ShowAlarm.Object.Visible = Types.Value == 'Bedwars'
		end
		if BedAlarm.Enabled then
			if modelOn() then
				local bed = getBed()
				if bed then
					showModel(bed:GetPivot().Position)
				end
			else
				hideModel()
			end
		end
	end,
})
Distance = BedAlarm:CreateSlider({
	Name = 'Distance',
	Min = 10,
	Max = 100,
	Default = 64,
	Suffix = function(val)
		return val == 1 and 'stud' or 'studs'
	end,
})
SoundVolume = BedAlarm:CreateSlider({
	Name = 'Volume',
	Min = 0.1,
	Max = 3,
	Decimal = 10,
	Default = 1.5,
})
HighlightEnemies = BedAlarm:CreateToggle({
	Name = 'Highlight Enemies',
	Default = true,
	Tooltip = 'outlines everyone thats close to ur bed',
	Function = function(callback)
		if not callback then
			clearHighlights()
		end
	end,
})
PearlAlert = BedAlarm:CreateToggle({
	Name = 'Pearl Alert',
	Default = true,
	Tooltip = 'tells u when someone holds a pearl near ur bed',
})
ShowAlarm = BedAlarm:CreateToggle({
	Name = 'Show Alarm',
	Tooltip = 'shows the spinning alarm over ur bed',
	Function = function(callback)
		if not BedAlarm.Enabled then
			return
		end
		if callback and modelOn() then
			local bed = getBed()
			if bed then
				showModel(bed:GetPivot().Position)
			end
		else
			hideModel()
		end
	end,
})

task.defer(function()
	if ShowAlarm and ShowAlarm.Object then
		ShowAlarm.Object.Visible = Types.Value == 'Bedwars'
	end
end)
