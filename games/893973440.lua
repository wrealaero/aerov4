-- flee the facility

local run = function(func)
	func()
end
local cloneref = cloneref or function(obj)
	return obj
end
local vapeEvents = setmetatable({}, {
	__index = function(self, index)
		self[index] = Instance.new('BindableEvent')
		return self[index]
	end
})

local playersService = cloneref(game:GetService('Players'))
local inputService = cloneref(game:GetService('UserInputService'))
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local replicatedFirst = cloneref(game:GetService('ReplicatedFirst'))
local collectionService = cloneref(game:GetService('CollectionService'))
local runService = cloneref(game:GetService('RunService'))
local coreGui = cloneref(game:GetService('CoreGui'))
local gameCamera = workspace.CurrentCamera
local lplr = playersService.LocalPlayer
local vape = shared.vape
local entitylib = vape.Libraries.entity
local targetinfo = vape.Libraries.targetinfo
local mapobj
local lstats

local function isFriend(plr, recolor)
	if vape.Categories.Friends.Options['Use friends'].Enabled then
		local friend = table.find(vape.Categories.Friends.ListEnabled, plr.Name) and true
		if recolor then
			friend = friend and vape.Categories.Friends.Options['Recolor visuals'].Enabled
		end
		return friend
	end
	return nil
end

local function notif(...)
	return vape:CreateNotification(...)
end

local function waitForChildOfType(obj, name, timeout, prop)
	local checktick = tick() + timeout
	local returned
	repeat
		returned = prop and obj[name] or obj:FindFirstChildOfClass(name)
		if returned or checktick < tick() then break end
		task.wait()
	until false
	return returned
end

run(function()
	lstats = lplr:FindFirstChild('TempPlayerStatsModule')
	if not lstats then
		repeat
			lstats = lplr:FindFirstChild('TempPlayerStatsModule')
			task.wait()
		until lstats or vape.Loaded == nil

		if vape.Loaded == nil then
			return
		end
	end

	local mapval = replicatedStorage.CurrentMap
	local function updateMap()
		if mapval.Value then
			mapobj = mapval.Value
			vapeEvents.MapAdded:Fire(mapobj)
		elseif mapboj then
			vapeEvents.MapRemoved:Fire(mapboj)
			mapobj = nil
		end
	end

	vape:Clean(mapval:GetPropertyChangedSignal('Value'):Connect(updateMap))
	if mapval.Value then
		updateMap()
	end
end)

run(function()
	entitylib.addEntity = function(char, plr, teamfunc)
		if not char then return end
		entitylib.EntityThreads[char] = task.spawn(function()
			local hum = waitForChildOfType(char, 'Humanoid', 10)
			local humrootpart = hum and waitForChildOfType(hum, 'RootPart', workspace.StreamingEnabled and 9e9 or 10, true)
			local head = char:WaitForChild('Head', 10) or humrootpart
			local plrstats = plr:WaitForChild('TempPlayerStatsModule', 10) or {IsBeast = {GetPropertyChangedSignal = function() return {Connect = function() end} end}}

			if hum and humrootpart then
				local entity = {
					Connections = {},
					Character = char,
					Health = hum.Health,
					Head = head,
					Humanoid = hum,
					HumanoidRootPart = humrootpart,
					IsBeast = plrstats.IsBeast.Value,
					HipHeight = hum.HipHeight + (humrootpart.Size.Y / 2) + (hum.RigType == Enum.HumanoidRigType.R6 and 2 or 0),
					MaxHealth = hum.MaxHealth,
					NPC = plr == nil,
					Player = plr,
					RootPart = humrootpart,
					TeamCheck = teamfunc
				}

				if plr == lplr then
					entitylib.character = entity
					entitylib.isAlive = true
					entitylib.Events.LocalAdded:Fire(entity)
				else
					entity.Targetable = entitylib.targetCheck(entity)

					table.insert(entity.Connections, plrstats.IsBeast:GetPropertyChangedSignal('Value'):Connect(function()
						entitylib.refreshEntity(entity.Character, entity.Player)
					end))

					for _, v in entitylib.getUpdateConnections(entity) do
						table.insert(entity.Connections, v:Connect(function()
							entity.Health = hum.Health
							entity.MaxHealth = hum.MaxHealth
							entitylib.Events.EntityUpdated:Fire(entity)
						end))
					end

					table.insert(entitylib.List, entity)
					entitylib.Events.EntityAdded:Fire(entity)
				end
			end
			entitylib.EntityThreads[char] = nil
		end)
	end

	entitylib.getEntityColor = function(ent)
		if not (ent.Player and vape.Categories.Main.Options['Use team color'].Enabled) then return end
		if isFriend(ent.Player, true) then
			return Color3.fromHSV(vape.Categories.Friends.Options['Friends color'].Hue, vape.Categories.Friends.Options['Friends color'].Sat, vape.Categories.Friends.Options['Friends color'].Value)
		end
		return ent.IsBeast and Color3.new(1, 0.2, 0.2) or Color3.new(0.3, 1, 0.3)
	end

	entitylib.start()
end)

for _, v in {'AimAssist', 'Reach', 'SilentAim', 'TriggerBot', 'AntiFall', 'Jesus', 'Killaura', 'Disabler', 'MurderMystery'} do
	vape:Remove(v)
end

run(function()
	local MomentumKeeper
	local old
	MomentumKeeper = vape.Categories.Blatant:CreateModule({
		Name = 'MomentumKeeper',
		Function = function(callback)
			if callback then
				repeat
					for _, v in getconnections(inputService.JumpRequest) do
						if v.Function and debug.info(v.Function, 's'):find('PowersLocalScript') then
							old = v
							v:Disable()
						end
					end
	
					task.wait(0.1)
				until not MomentumKeeper.Enabled
			else
				if old then
					old:Enable()
					old = nil
				end
			end
		end,
		Tooltip = 'maintains your momentum when jumping as the beast'
	})
end)
	
run(function()
	local PhaseHammer
	local old
	
	local function getEnv()
		local renv = getsenv(mod)
		if not (renv and renv.OnClick) then
			repeat
				renv = getsenv(mod)
				task.wait()
			until renv and renv.OnClick or not PhaseHammer.Enabled
		end
	
		return PhaseHammer.Enabled and renv
	end
	
	local function addHammer(hammer)
		if hammer and hammer.Name == 'Hammer' then
			local mod = hammer:WaitForChild('LocalClubScript', 3)
			if mod and PhaseHammer.Enabled then
				local env = getEnv()
				if not env then return end
	
				old = env.OnClick
				debug.setconstant(debug.getproto(old, 1), 7, 0)
			end
		end
	end
	
	local function addEntity(ent)
		PhaseHammer:Clean(ent.Character.ChildAdded:Connect(addHammer))
		addHammer(ent.Character:FindFirstChild('Hammer'))
	end
	
	PhaseHammer = vape.Categories.Blatant:CreateModule({
		Name = 'PhaseHammer',
		Function = function(callback)
			if callback then
				PhaseHammer:Clean(entitylib.Events.LocalAdded:Connect(addEntity))
				if entitylib.isAlive then
					task.spawn(addEntity, entitylib.character)
				end
			else
				if old then
					debug.setconstant(debug.getproto(old, 1), 7, 0.95)
					old = nil
				end
			end
		end,
		Tooltip = 'allow your hammer to clip through walls'
	})
	
end)
	
run(function()
	local Disarm
	
	Disarm = vape.Categories.Blatant:CreateModule({
		Name = 'Disarm',
		Function = function(callback)
			if callback then
				repeat
					for _, v in entitylib.List do
						local rem = v.IsBeast and v.Character:FindFirstChild('HammerEvent', true)
						if rem and rem:IsA('RemoteEvent') then
							rem:FireServer('HammerClick', true)
						end
					end
	
					task.wait(0.1)
				until not Disarm.Enabled
			end
		end,
		Tooltip = 'disarms the beast (prevents it from using its rope on players c:)'
	})
end)
	
run(function()
	local SlowBeast
	
	SlowBeast = vape.Categories.Blatant:CreateModule({
		Name = 'SlowBeast',
		Function = function(callback)
			if callback then
				repeat
					for _, v in entitylib.List do
						local rem = v.IsBeast and v.Character:FindFirstChild('PowersEvent', true)
						if rem and rem:IsA('RemoteEvent') then
							rem:FireServer('Jumped')
						end
					end
	
					task.wait(0.1)
				until not SlowBeast.Enabled
			end
		end,
		Tooltip = 'Force the beast to be slowed'
	})
end)
	
run(function()
	local ForceAbility
	
	ForceAbility = vape.Categories.Blatant:CreateModule({
		Name = 'ForceAbility',
		Function = function(callback)
			if callback then
				repeat
					for _, v in entitylib.List do
						local rem = v.IsBeast and v.Character:FindFirstChild('PowersEvent', true)
						if rem and rem:IsA('RemoteEvent') then
							rem:FireServer('Input')
						end
					end
	
					task.wait(0.1)
				until not ForceAbility.Enabled
			end
		end,
		Tooltip = 'forces the beast to use its ability'
	})
end)

run(function()
    local TeleportBeast
    TeleportBeast = vape.Categories.Utility:CreateModule({
        Name = 'Teleport to Beast',
        Function = function(callback)
            if callback then
                local root = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
                if not root then return end
                for _, ent in ipairs(entitylib.List) do
                    if ent.IsBeast and ent.HumanoidRootPart then
                        root.CFrame = CFrame.new(ent.HumanoidRootPart.Position + Vector3.new(0, 3, 0))
                        break
                    end
                end
                TeleportBeast.Enabled = false
            end
        end,
        Tooltip = 'Teleport directly to the Beast.'
    })
end)

run(function()
	local ComputerESP
	local FillColor
	local OutlineColor
	local FillTransparency
	local OutlineTransparency
	local Reference = {}
	local Folder = Instance.new('Folder')
	Folder.Parent = vape.gui
	
	local function Added(computer)
		local screen = computer:FindFirstChild('Screen')
		local cham = Instance.new('Highlight')
		cham.Adornee = computer
		cham.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		cham.FillColor = Color3.fromHSV(FillColor.Hue, FillColor.Sat, FillColor.Value)
		cham.OutlineColor = Color3.fromHSV(OutlineColor.Hue, OutlineColor.Sat, OutlineColor.Value)
		cham.FillTransparency = FillTransparency.Value
		cham.OutlineTransparency = OutlineTransparency.Value
		cham.Parent = Folder
		cham.Enabled = screen.Color ~= Color3.fromRGB(40, 127, 71)
	
		ComputerESP:Clean(screen:GetPropertyChangedSignal('Color'):Connect(function()
			cham.Enabled = screen.Color ~= Color3.fromRGB(40, 127, 71)
		end))
	
		Reference[computer] = cham
	end
	
	local function Removed(computer)
		if Reference[computer] then
			if vape.ThreadFix then
				setthreadidentity(8)
			end
	
			Reference[computer]:Destroy()
			Reference[computer] = nil
		end
	end
	
	local function MapAdded(map)
		local status = replicatedStorage.GameStatus
		if status.Value:find('LOADING') or status.Value:find('START') then
			repeat
				task.wait()
			until not (status.Value:find('LOADING') or status.Value:find('START')) or not ComputerESP.Enabled
	
			if not ComputerESP.Enabled then
				return
			end
		end
	
		for _, v in map:GetChildren() do
			if v.Name == 'ComputerTable' then
				task.spawn(Added, v)
			end
		end
	end
	
	ComputerESP = vape.Categories.Render:CreateModule({
		Name = 'ComputerESP',
		Function = function(callback)
			if callback then
				ComputerESP:Clean(vapeEvents.MapAdded.Event:Connect(MapAdded))
				ComputerESP:Clean(vapeEvents.MapRemoved.Event:Connect(function()
					for _, v in Reference do
						v:Destroy()
					end
					table.clear(Reference)
				end))
	
				if mapobj then
					task.spawn(MapAdded, mapobj)
				end
			else
				for _, v in Reference do
					v:Destroy()
				end
				table.clear(Reference)
			end
		end,
		Tooltip = 'Show nearby uncompleted computers.'
	})
	FillColor = ComputerESP:CreateColorSlider({
		Name = 'Color',
		Function = function(hue, sat, val)
			for _, v in Reference do
				v.FillColor = Color3.fromHSV(hue, sat, val)
			end
		end
	})
	OutlineColor = ComputerESP:CreateColorSlider({
		Name = 'Outline Color',
		DefaultSat = 0,
		Function = function(hue, sat, val)
			for _, v in Reference do
				v.OutlineColor = Color3.fromHSV(hue, sat, val)
			end
		end
	})
	FillTransparency = ComputerESP:CreateSlider({
		Name = 'Transparency',
		Min = 0,
		Max = 1,
		Default = 0.5,
		Function = function(val)
			for _, v in Reference do
				v.FillTransparency = val
			end
		end,
		Decimal = 10
	})
	OutlineTransparency = ComputerESP:CreateSlider({
		Name = 'Outline Transparency',
		Min = 0,
		Max = 1,
		Default = 0.5,
		Function = function(val)
			for _, v in Reference do
				v.OutlineTransparency = val
			end
		end,
		Decimal = 10
	})
end)
	
run(function()
	local AutoSkill
	local connection, old
	
	local function getConnection(event)
		local connection = getconnections(lstats.TimingGoalPosition.Changed)[1]
		if not connection then
			repeat
				connection = getconnections(lstats.TimingGoalPosition.Changed)[1]
				task.wait()
			until connection or not AutoSkill.Enabled
		end
	
		return AutoSkill.Enabled and connection
	end
	
	
	AutoSkill = vape.Categories.Utility:CreateModule({
		Name = 'AutoSkill',
		Function = function(callback)
			if callback then
				connection = getConnection()
				if not connection then return end
	
				old = hookfunction(connection.Function, function(...)
					if lplr.TempPlayerStatsModule.TimingGoalPosition.Value > 0 then
						replicatedStorage.RemoteEvent:FireServer('SetPlayerMinigameResult', true)
					end
				end)
			else
				if old and connection.Function then
					hookfunction(connection.Function, old)
				end
				connection = nil
			end
		end,
		Tooltip = 'auto completes skill for you on computers'
	})
end)

run(function()
    local TeleportComputers
    TeleportComputers = vape.Categories.Utility:CreateModule({
        Name = 'Teleport to Computers',
        Function = function(callback)
            if callback then
                local root = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
                if not root then return end
                local computers = {}
                local searchSpace = mapobj or workspace
                for _, v in ipairs(searchSpace:GetDescendants()) do
                    if v.Name == 'ComputerTable' then
                        table.insert(computers, v)
                    end
                end
                if #computers == 0 then return end
                local nearest, dist = nil, math.huge
                for _, comp in ipairs(computers) do
                    local screen = comp:FindFirstChild('Screen')
                    local pos = screen and screen.Position or comp.Position
                    local d = (root.Position - pos).Magnitude
                    if d < dist then
                        nearest, dist = comp, d
                    end
                end
                if nearest then
                    local screen = nearest:FindFirstChild('Screen')
                    if screen then
                        local forward = screen.CFrame.LookVector
                        local targetPos = screen.Position + forward * 3 + Vector3.new(0, 3, 0)
                        root.CFrame = CFrame.new(targetPos) * CFrame.Angles(0, math.rad(180), 0) 
                    else
                        root.CFrame = CFrame.new(nearest.Position + Vector3.new(0, 3, 0))
                    end
                end
                TeleportComputers.Enabled = false
            end
        end,
        Tooltip = 'tps u to nearest computer'
    })
end)

run(function()
    local TeleportPlayers
    TeleportPlayers = vape.Categories.Utility:CreateModule({
        Name = 'Teleport to Players',
        Function = function(callback)
            if callback then
                local root = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
                if not root then return end
                local targets = {}
                for _, ent in ipairs(entitylib.List) do
                    if ent.Player ~= lplr and ent.IsBeast == false and ent.HumanoidRootPart and ent.Character and ent.Character:FindFirstChild('Humanoid') and ent.Humanoid.Health > 0 then
                        table.insert(targets, ent)
                    end
                end
                if #targets > 0 then
                    local target = targets[math.random(#targets)]
                    if target and target.HumanoidRootPart then
                        root.CFrame = CFrame.new(target.HumanoidRootPart.Position + Vector3.new(0, 3, 0))
                    end
                end
                TeleportPlayers.Enabled = false
            end
        end,
        Tooltip = 'tps u to a random survivor'
    })
end)

run(function()
    local AntiRope
    local antiRopeConn
    AntiRope = vape.Categories.Utility:CreateModule({
        Name = 'AntiRope (BLATANT)',
        Function = function(callback)
            if callback then
                antiRopeConn = runService.Heartbeat:Connect(function()
                    if not AntiRope.Enabled then return end
                    local root = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
                    if not root then return end
                    local beast = nil
                    for _, ent in ipairs(entitylib.List) do
                        if ent.IsBeast and ent.HumanoidRootPart then
                            beast = ent
                            break
                        end
                    end
                    if not beast then return end
                    local dist = (root.Position - beast.HumanoidRootPart.Position).Magnitude
                    if dist < 15 then
                        local targets = {}
                        for _, ent in ipairs(entitylib.List) do
                            if ent.Player ~= lplr and ent.IsBeast == false and ent.HumanoidRootPart and ent.Character and ent.Character:FindFirstChild('Humanoid') and ent.Humanoid.Health > 0 then
                                table.insert(targets, ent)
                            end
                        end
                        if #targets > 0 then
                            local target = targets[math.random(#targets)]
                            if target and target.HumanoidRootPart then
                                root.CFrame = CFrame.new(target.HumanoidRootPart.Position + Vector3.new(0, 3, 0))
                            end
                        else
                            local computers = {}
                            for _, v in ipairs(workspace:GetDescendants()) do
                                if v.Name == 'ComputerTable' then
                                    table.insert(computers, v)
                                end
                            end
                            if #computers > 0 then
                                local comp = computers[math.random(#computers)]
                                if comp then
                                    local pos = comp:FindFirstChild('Screen') and comp.Screen.Position or comp.Position
                                    root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
                                end
                            end
                        end
                    end
                end)
            else
                if antiRopeConn then antiRopeConn:Disconnect() end
            end
        end,
        Tooltip = 'tps u away when beast is near (prevents capture)'
    })
end)

run(function()
    local PlayerESP
    local espFolder = Instance.new('Folder')
    espFolder.Parent = vape.gui
    local highlights = {}
    local showSurvivorsToggle
    local showBeastToggle

    local function refreshESP()
        if not PlayerESP or not PlayerESP.Enabled then return end
        for char, hl in pairs(highlights) do
            hl:Destroy()
        end
        table.clear(highlights)

        local showSurvivors = showSurvivorsToggle and showSurvivorsToggle.Enabled or false
        local showBeast = showBeastToggle and showBeastToggle.Enabled or false

        for _, ent in ipairs(entitylib.List) do
            if ent.Player ~= lplr and ent.Character and ent.Humanoid and ent.Humanoid.Health > 0 then
                local isBeast = ent.IsBeast
                local shouldShow = (isBeast and showBeast) or (not isBeast and showSurvivors)
                if shouldShow then
                    local hl = Instance.new('Highlight')
                    hl.Adornee = ent.Character
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillColor = isBeast and Color3.new(1, 0, 0) or Color3.new(0, 1, 0)
                    hl.FillTransparency = 0.4
                    hl.Parent = espFolder
                    highlights[ent.Character] = hl
                end
            end
        end
    end

    PlayerESP = vape.Categories.Render:CreateModule({
        Name = 'Player ESP',
        Function = function(callback)
            if callback then
                refreshESP()
                local conn1 = entitylib.Events.EntityAdded:Connect(refreshESP)
                local conn2 = entitylib.Events.EntityUpdated:Connect(refreshESP)
                PlayerESP:Clean(conn1)
                PlayerESP:Clean(conn2)
            else
                espFolder:ClearAllChildren()
                table.clear(highlights)
            end
        end,
        Tooltip = 'highlight survivors and/or beast through walls'
    })

    showSurvivorsToggle = PlayerESP:CreateToggle({
        Name = 'Show Survivors',
        Default = true,
        Function = function(val) 
            if PlayerESP.Enabled then refreshESP() end
        end
    })
    showBeastToggle = PlayerESP:CreateToggle({
        Name = 'Show Beast',
        Default = true,
        Function = function(val) 
            if PlayerESP.Enabled then refreshESP() end
        end
    })
end)

run(function()
    local BeastHitbox
    local sizeConn
    BeastHitbox = vape.Categories.Blatant:CreateModule({
        Name = 'Beast Hitbox',
        Function = function(callback)
            if callback then
                for _, ent in ipairs(entitylib.List) do
                    if ent.IsBeast and ent.Character then
                        local hammer = ent.Character:FindFirstChild('Hammer')
                        if hammer then
                            hammer.Size = Vector3.new(10, 10, 10) 
                            hammer.Transparency = 0.5
                        end
                    end
                end
                local function onChildAdded(child)
                    if child.Name == 'Hammer' and BeastHitbox.Enabled then
                        child.Size = Vector3.new(10, 10, 10)
                        child.Transparency = 0.5
                    end
                end
                for _, ent in ipairs(entitylib.List) do
                    if ent.IsBeast and ent.Character then
                        sizeConn = ent.Character.ChildAdded:Connect(onChildAdded)
                    end
                end
            else
                if sizeConn then sizeConn:Disconnect() end
            end
        end,
        Tooltip = 'increase Beast hammer hitbox size'
    })
end)

run(function()
    local FreezePodESP
    local FillColor
    local OutlineColor
    local FillTransparency
    local OutlineTransparency
    local Reference = {}
    local Folder = Instance.new('Folder')
    Folder.Parent = vape.gui

    local function Added(freezePod)
        local cham = Instance.new('Highlight')
        cham.Adornee = freezePod
        cham.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        cham.FillColor = Color3.fromHSV(FillColor.Hue, FillColor.Sat, FillColor.Value)
        cham.OutlineColor = Color3.fromHSV(OutlineColor.Hue, OutlineColor.Sat, OutlineColor.Value)
        cham.FillTransparency = FillTransparency.Value
        cham.OutlineTransparency = OutlineTransparency.Value
        cham.Parent = Folder
        Reference[freezePod] = cham
    end

    local function Removed(freezePod)
        if Reference[freezePod] then
            Reference[freezePod]:Destroy()
            Reference[freezePod] = nil
        end
    end

    local function MapAdded(map)
        local status = replicatedStorage.GameStatus
        if status.Value:find('LOADING') or status.Value:find('START') then
            repeat task.wait() until not (status.Value:find('LOADING') or status.Value:find('START')) or not FreezePodESP.Enabled
            if not FreezePodESP.Enabled then return end
        end

        for _, v in map:GetDescendants() do
            if v.Name:find('FreezePod') then
                task.spawn(Added, v)
            end
        end
    end

    FreezePodESP = vape.Categories.Render:CreateModule({
        Name = 'FreezePodESP',
        Tooltip = 'highlights all freeze pods',
        Function = function(callback)
            if callback then
                FreezePodESP:Clean(vapeEvents.MapAdded.Event:Connect(MapAdded))
                FreezePodESP:Clean(vapeEvents.MapRemoved.Event:Connect(function()
                    for _, v in Reference do v:Destroy() end
                    table.clear(Reference)
                end))

                if mapobj then task.spawn(MapAdded, mapobj) end
            else
                for _, v in Reference do v:Destroy() end
                table.clear(Reference)
            end
        end
    })

    FillColor = FreezePodESP:CreateColorSlider({
        Name = 'Fill Color',
        Function = function(hue, sat, val)
            for _, v in Reference do v.FillColor = Color3.fromHSV(hue, sat, val) end
        end
    })
    OutlineColor = FreezePodESP:CreateColorSlider({
        Name = 'Outline Color',
        DefaultSat = 0,
        Function = function(hue, sat, val)
            for _, v in Reference do v.OutlineColor = Color3.fromHSV(hue, sat, val) end
        end
    })
    FillTransparency = FreezePodESP:CreateSlider({
        Name = 'Fill Transparency',
        Min = 0, Max = 1, Default = 0.5, Decimal = 10,
        Function = function(val)
            for _, v in Reference do v.FillTransparency = val end
        end
    })
    OutlineTransparency = FreezePodESP:CreateSlider({
        Name = 'Outline Transparency',
        Min = 0, Max = 1, Default = 0.5, Decimal = 10,
        Function = function(val)
            for _, v in Reference do v.OutlineTransparency = val end
        end
    })
end)

run(function()
    local LockerESP
    local FillColor
    local OutlineColor
    local FillTransparency
    local OutlineTransparency
    local Reference = {}
    local Folder = Instance.new('Folder')
    Folder.Parent = vape.gui

    local function Added(locker)
        local cham = Instance.new('Highlight')
        cham.Adornee = locker
        cham.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        cham.FillColor = Color3.fromHSV(FillColor.Hue, FillColor.Sat, FillColor.Value)
        cham.OutlineColor = Color3.fromHSV(OutlineColor.Hue, OutlineColor.Sat, OutlineColor.Value)
        cham.FillTransparency = FillTransparency.Value
        cham.OutlineTransparency = OutlineTransparency.Value
        cham.Parent = Folder
        Reference[locker] = cham
    end

    local function Removed(locker)
        if Reference[locker] then
            Reference[locker]:Destroy()
            Reference[locker] = nil
        end
    end

    local function MapAdded(map)
        local status = replicatedStorage.GameStatus
        if status.Value:find('LOADING') or status.Value:find('START') then
            repeat task.wait() until not (status.Value:find('LOADING') or status.Value:find('START')) or not LockerESP.Enabled
            if not LockerESP.Enabled then return end
        end

        for _, v in map:GetDescendants() do
            if v.Name:lower():find('locker') then
                task.spawn(Added, v)
            end
        end
    end

    LockerESP = vape.Categories.Render:CreateModule({
        Name = 'LockerESP',
        Tooltip = 'highlights all lockers',
        Function = function(callback)
            if callback then
                LockerESP:Clean(vapeEvents.MapAdded.Event:Connect(MapAdded))
                LockerESP:Clean(vapeEvents.MapRemoved.Event:Connect(function()
                    for _, v in Reference do v:Destroy() end
                    table.clear(Reference)
                end))

                if mapobj then task.spawn(MapAdded, mapobj) end
            else
                for _, v in Reference do v:Destroy() end
                table.clear(Reference)
            end
        end
    })

    FillColor = LockerESP:CreateColorSlider({
        Name = 'Fill Color',
        Function = function(hue, sat, val)
            for _, v in Reference do v.FillColor = Color3.fromHSV(hue, sat, val) end
        end
    })
    OutlineColor = LockerESP:CreateColorSlider({
        Name = 'Outline Color',
        DefaultSat = 0,
        Function = function(hue, sat, val)
            for _, v in Reference do v.OutlineColor = Color3.fromHSV(hue, sat, val) end
        end
    })
    FillTransparency = LockerESP:CreateSlider({
        Name = 'Fill Transparency',
        Min = 0, Max = 1, Default = 0.5, Decimal = 10,
        Function = function(val)
            for _, v in Reference do v.FillTransparency = val end
        end
    })
    OutlineTransparency = LockerESP:CreateSlider({
        Name = 'Outline Transparency',
        Min = 0, Max = 1, Default = 0.5, Decimal = 10,
        Function = function(val)
            for _, v in Reference do v.OutlineTransparency = val end
        end
    })
end)