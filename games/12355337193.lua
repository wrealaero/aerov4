-- MVSD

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

local run = function(func)
    local ok, err = pcall(func)
    if not ok then
        warn('[aerov4] module failed to load: ' .. tostring(err))
    end
end

local cloneref = cloneref or function(obj) return obj end
local playersService = cloneref(game:GetService('Players'))
local runService = cloneref(game:GetService('RunService'))
local inputService = cloneref(game:GetService('UserInputService'))
local workspace = cloneref(game:GetService('Workspace'))
local VirtualInputManager = cloneref(game:GetService("VirtualInputManager"))
local vape = shared.vape
local lplr = playersService.LocalPlayer
local gameCamera = workspace.CurrentCamera
local entitylib = vape.Libraries.entity
entitylib.start()

for _, v in {'AntiRagdoll', 'SilentAim', 'Hitboxs', 'ESP', 'MouseTP', 'MurderMystery', 'NameTags', 'Killaura', 'AimAssist', 'AutoClicker', 'Reach', 'AntiFall', 'LongJump', 'PlayerModel', 'Search', 'Waypoints', 'Blink', 'StaffDetector', ''} do
	vape:Remove(v)
end

run(function()
    local Mode
    local Expand
    local Visible
    local Targets
    local objects = {}
    local hitboxesActive = false

    local _wallRayParams = RaycastParams.new()
    _wallRayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function isTargetBehindWall(ent)
        if not Targets or not Targets.Walls or not Targets.Walls.Enabled then return false end
        if not ent.RootPart then return false end
        if not entitylib.isAlive or not entitylib.character or not entitylib.character.RootPart then return false end
        local origin = entitylib.character.RootPart.Position
        local target = ent.RootPart.Position
        local direction = target - origin
        _wallRayParams.FilterDescendantsInstances = {entitylib.character, ent.Character}
        local result = workspace:Raycast(origin, direction, _wallRayParams)
        if result then
            local hitDist = (result.Position - origin).Magnitude
            local targetDist = direction.Magnitude
            if hitDist < targetDist - 0.5 then return true end
        end
        return false
    end

    local function shouldApply(ent)
        if not ent.Targetable then return false end
        if ent.Player and Targets and Targets.Players and Targets.Players.Enabled then return true end
        if not ent.Player and Targets and Targets.NPCs and Targets.NPCs.Enabled then return true end
        return false
    end

    local function applyProperties(ent, root)
        if not root then return end
        local size = Vector3.new(Expand.Value, Expand.Value, Expand.Value)
        root.Size = size
        if Visible and Visible.Enabled then
            root.Transparency = 0.8      
            root.Color = Color3.fromRGB(0, 0, 255) 
            root.Material = Enum.Material.Neon
        else
            root.Transparency = 1
            root.Material = Enum.Material.Plastic
        end
        root.CanCollide = false
    end

    local function applyHitbox(ent)
        if not shouldApply(ent) then return end
        if isTargetBehindWall(ent) then return end
        if objects[ent] then return end
        local root = ent.RootPart
        if not root then return end
        applyProperties(ent, root)
        objects[ent] = root
    end

    local function revertHitbox(ent)
        local root = objects[ent]
        if root then
            root.Size = Vector3.new(2, 2, 1)
            root.Transparency = 1
            root.Material = Enum.Material.Plastic
            root.CanCollide = true
            objects[ent] = nil
        end
    end

    local function refreshAll()
        for ent, root in pairs(objects) do
            revertHitbox(ent)
        end
        table.clear(objects)
        if not HitBoxes.Enabled then return end
        local list = entitylib.List
        for i = 1, #list do
            applyHitbox(list[i])
        end
    end

    local function refreshProperties()
        if not HitBoxes.Enabled then return end
        for ent, root in pairs(objects) do
            if root and root.Parent then
                applyProperties(ent, root)
            else
                objects[ent] = nil
            end
        end
    end

    HitBoxes = vape.Categories.Combat:CreateModule({
        Name = 'HitBoxes',
        Tooltip = 'increases attack hitbox for players and NPCs',
        Function = function(callback)
            if callback then
                hitboxesActive = true
                refreshAll()
                HitBoxes:Clean(entitylib.Events.EntityAdded:Connect(function(ent)
                    applyHitbox(ent)
                end))
                HitBoxes:Clean(entitylib.Events.EntityRemoving:Connect(function(ent)
                    revertHitbox(ent)
                end))
                local frameCount = 0
                HitBoxes:Clean(runService.Heartbeat:Connect(function()
                    frameCount = frameCount + 1
                    refreshProperties()
                    if frameCount % 10 == 0 then
                        if Targets and Targets.Walls and Targets.Walls.Enabled then
                            for ent, root in pairs(objects) do
                                if isTargetBehindWall(ent) then
                                    revertHitbox(ent)
                                end
                            end
                        end
                        local list = entitylib.List
                        for i = 1, #list do
                            local ent = list[i]
                            if not objects[ent] then
                                applyHitbox(ent)
                            end
                        end
                    end
                end))
            else
                hitboxesActive = false
                refreshAll()
            end
        end
    })

    Targets = HitBoxes:CreateTargets({
        Players = true,
        NPCs = false,
        Walls = false,
        Function = function()
            if HitBoxes.Enabled then refreshAll() end
        end
    })

    Expand = HitBoxes:CreateSlider({
        Name = 'Size',
        Min = 1,
        Max = 50,
        Default = 30,
        Decimal = 10,
        Function = function(val)
            if HitBoxes.Enabled then
                refreshProperties()
            end
        end,
        Suffix = function(val)
            return val == 1 and 'stud' or 'studs'
        end
    })

    Visible = HitBoxes:CreateToggle({
        Name = 'Visible',
        Default = false,
        Function = function(callback)
            if HitBoxes.Enabled then
                refreshProperties()
            end
        end
    })
end)

run(function()
    local gunTool = nil
    local originalCooldown = 0

    local function findGun()
        local player = game.Players.LocalPlayer
        if not player then return nil end
        local char = player.Character
        if char then
            for _, child in ipairs(char:GetChildren()) do
                if child:IsA("Tool") and child.Name == "Default" then
                    local attr = child:GetAttribute("Cooldown")
                    if attr ~= nil then
                        return child
                    end
                end
            end
        end
        local backpack = player.Backpack
        if backpack then
            for _, child in ipairs(backpack:GetChildren()) do
                if child:IsA("Tool") and child.Name == "Default" then
                    local attr = child:GetAttribute("Cooldown")
                    if attr ~= nil then
                        return child
                    end
                end
            end
        end
        return nil
    end

    local function applyCooldown()
        gunTool = findGun()
        if gunTool then
            originalCooldown = gunTool:GetAttribute("Cooldown") or 0
            gunTool:SetAttribute("Cooldown", 0)
        end
    end

    local function restoreCooldown()
        if gunTool then
            gunTool:SetAttribute("Cooldown", originalCooldown)
            gunTool = nil
        end
    end

    NoGunCooldown = vape.Categories.Blatant:CreateModule({
        Name = 'NoGunCooldown',
        Tooltip = 'removes guns cooldown',
        Function = function(callback)
            if callback then
                applyCooldown()
                local player = game.Players.LocalPlayer
                if player then
                    local char = player.Character
                    if char then
                        NoGunCooldown:Clean(char.ChildAdded:Connect(function(child)
                            if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("Cooldown") ~= nil then
                                applyCooldown()
                            end
                        end))
                    end
                    NoGunCooldown:Clean(player.CharacterAdded:Connect(function(newChar)
                        task.wait(0.5)
                        applyCooldown()
                        NoGunCooldown:Clean(newChar.ChildAdded:Connect(function(child)
                            if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("Cooldown") ~= nil then
                                applyCooldown()
                            end
                        end))
                    end))
                end
            else
                restoreCooldown()
            end
        end
    })
end)

run(function()
    local LarpVIP

    local function setVip(value)
        local player = game.Players.LocalPlayer
        if not player then return end
        if not player:GetAttribute("IsVip") then
            player:SetAttribute("IsVip", false)
        end
        player:SetAttribute("IsVip", value)
    end

    LarpVIP = vape.Categories.Utility:CreateModule({
        Name = 'LarpVIP',
        Tooltip = 'pretend you are a VIP',
        Function = function(callback)
            if callback then
                setVip(true)
                LarpVIP:Clean(game.Players.LocalPlayer:GetAttributeChangedSignal("IsVip"):Connect(function()
                    if LarpVIP.Enabled then
                        setVip(true)
                    end
                end))
            else
                setVip(false)
            end
        end
    })
end)

run(function()
    local EmoteModule
    local currentTrack = nil
    local currentAnimator = nil
    local selectedEmote = nil

    local emoteList = {
        ["Beach Chair"] = "rbxassetid://132662141291505",
        ["Beachball Juggle"] = "rbxassetid://18580113964",
        ["Beachball Juggling"] = "rbxassetid://107994546782684",
        ["Bells"] = "rbxassetid://97881630396946",
        ["Broomstick"] = "rbxassetid://81342533709310",
        ["Candy Cane Shuffle"] = "rbxassetid://109176452343038",
        ["Chinese Fan"] = "rbxassetid://127786993763169",
        ["Coconut Drink"] = "rbxassetid://18574509118",
        ["Coffin Pose"] = "rbxassetid://114148346447260",
        ["Coffin Start"] = "rbxassetid://85512464188939",
        ["Floatie"] = "rbxassetid://123485535746804",
        ["Gun Equip"] = "rbxassetid://14840272089",
        ["Gun Pullout"] = "rbxassetid://14840272013",
        ["Hip Sniper Pullout"] = "rbxassetid://16086936437",
        ["Honeycomb"] = "rbxassetid://124468738685793",
        ["Hula Hoop"] = "rbxassetid://18580300738",
        ["Knife Equip"] = "rbxassetid://14840271741",
        ["Knife Pullout"] = "rbxassetid://14840271515",
        ["Propeller"] = "rbxassetid://14840270728",
        ["Rocking Chair"] = "rbxassetid://107893995390847",
        ["Rope Skip"] = "rbxassetid://17448287868",
        ["Shoot"] = "rbxassetid://14840271900",
        ["Shroud Equip"] = "rbxassetid://15216855365",
        ["Shroud Throw"] = "rbxassetid://15216852631",
        ["Sleigh Ride"] = "rbxassetid://131102976372131",
        ["Sniper Equip"] = "rbxassetid://14840271267",
        ["Sniper Pullout"] = "rbxassetid://16662893563",
        ["Sniper Shoot"] = "rbxassetid://101558682391588",
        ["Snowball Juggle"] = "rbxassetid://135350539877536",
        ["Stab 1"] = "rbxassetid://14840271694",
        ["Stab 2"] = "rbxassetid://14840271638",
        ["Throw"] = "rbxassetid://14840271826"
    }

    local emoteNames = {}
    for name, _ in pairs(emoteList) do
        table.insert(emoteNames, name)
    end
    table.sort(emoteNames)

    local function stopAnimation()
        if currentTrack then
            currentTrack:Stop()
            currentTrack:Destroy()
            currentTrack = nil
        end
        currentAnimator = nil
    end

    local function playEmote(character, id)
        if not character or not id then return end
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not humanoid then return end
        local animator = humanoid:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = humanoid
        end
        currentAnimator = animator
        local anim = Instance.new("Animation")
        anim.AnimationId = id
        local track = animator:LoadAnimation(anim)
        if track then
            track:Play()
            track.Looped = true
            currentTrack = track
        end
    end

    local function applyEmote()
        if not EmoteModule or not EmoteModule.Enabled then return end
        local player = game.Players.LocalPlayer
        if not player then return end
        local char = player.Character
        if not char then return end
        local id = emoteList[selectedEmote]
        if not id then return end
        stopAnimation()
        playEmote(char, id)
    end

    EmoteModule = vape.Categories.Utility:CreateModule({
        Name = 'FreeEmotes',
        Tooltip = 'play any emote for free (just for fun)',
        Function = function(callback)
            if callback then
                if selectedEmote then
                    applyEmote()
                end
                local player = game.Players.LocalPlayer
                if player then
                    EmoteModule:Clean(player.CharacterAdded:Connect(function(newChar)
                        task.wait(0.3)
                        if EmoteModule.Enabled and selectedEmote then
                            applyEmote()
                        end
                    end))
                end
            else
                stopAnimation()
            end
        end
    })

    local EmoteDropdown = EmoteModule:CreateDropdown({
        Name = 'Emote',
        List = emoteNames,
        Default = emoteNames[1] or "Floatie",
        Function = function(val)
            selectedEmote = val
            if EmoteModule.Enabled then
                applyEmote()
            end
        end
    })
end)

run(function()
    local AutoShoot
    local remote = nil
    local lastFire = 0
    local cooldown = 0.25

    local function getRemote()
        if not remote then
            local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
            if remotes then remote = remotes:FindFirstChild("ShootGun") end
        end
        return remote
    end

    local function getTargets()
        local localPlayer = game.Players.LocalPlayer
        if not localPlayer then return {} end
        local myMatch = localPlayer:GetAttribute("Match")
        if not myMatch then return {} end

        local targets = {}
        for _, plr in ipairs(game.Players:GetPlayers()) do
            if plr == localPlayer then continue end
            local char = plr.Character
            if not char then continue end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local theirMatch = plr:GetAttribute("Match")
            if theirMatch ~= myMatch then continue end
            if plr.Team and localPlayer.Team and plr.Team ~= localPlayer.Team then
                table.insert(targets, plr)
            end
        end
        return targets
    end

    local function getTargetPart(character)
        if not character then return nil end
        local part = character:FindFirstChild("Head")
        if part and part:IsA("BasePart") then return part end
        part = character:FindFirstChild("UpperTorso")
        if part and part:IsA("BasePart") then return part end
        part = character:FindFirstChild("Torso")
        if part and part:IsA("BasePart") then return part end
        local root = character:FindFirstChild("HumanoidRootPart")
        if root then
            local child = root:FindFirstChild("Part")
            if child and child:IsA("BasePart") then return child end
            return root
        end
        return nil
    end

    local function getGunOrigin(character)
        if not character then return nil end
        for _, tool in ipairs(character:GetChildren()) do
            if tool:IsA("Tool") and tool.Name == "Default" then
                local handle = tool:FindFirstChild("Handle")
                if handle and handle:IsA("BasePart") then return handle.Position end
            end
        end
        local hand = character:FindFirstChild("RightHand")
        if hand and hand:IsA("BasePart") then return hand.Position end
        local root = character:FindFirstChild("HumanoidRootPart")
        if root then return root.Position + Vector3.new(0, 1.5, 0) end
        return nil
    end

    local function isWallBetween(origin, targetPos, targetChar)
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = {game.Players.LocalPlayer.Character, targetChar}
        local direction = targetPos - origin
        local result = workspace:Raycast(origin, direction, rayParams)
        if result then
            local hitDist = (result.Position - origin).Magnitude
            local targetDist = direction.Magnitude
            if hitDist < targetDist - 1 then return true end
        end
        return false
    end

    local function fire(targetPlayer)
        local remote = getRemote()
        if not remote then return false end
        local localPlayer = game.Players.LocalPlayer
        if not localPlayer or not localPlayer.Character then return false end
        local localChar = localPlayer.Character

        local char = targetPlayer.Character
        if not char then return false end
        local targetPart = getTargetPart(char)
        if not targetPart then return false end

        local gunPos = getGunOrigin(localChar)
        if not gunPos then return false end

        local targetPos = targetPart.Position
        if isWallBetween(gunPos, targetPos, char) then return false end

        local args = {
            Vector3.new(gunPos.X, gunPos.Y, gunPos.Z),
            Vector3.new(targetPos.X, targetPos.Y, targetPos.Z),
            targetPart,
            Vector3.new(targetPos.X, targetPos.Y + 1, targetPos.Z)
        }
        pcall(function() remote:FireServer(unpack(args)) end)
        return true
    end

    AutoShoot = vape.Categories.Combat:CreateModule({
        Name = 'AutoShoot',
        Tooltip = 'shoots target when holding gun (has wall check)',
        Function = function(callback)
            if callback then
                lastFire = 0
                AutoShoot:Clean(runService.Heartbeat:Connect(function()
                    if not AutoShoot.Enabled then return end
                    if tick() - lastFire < cooldown then return end

                    local localPlayer = game.Players.LocalPlayer
                    if not localPlayer or not localPlayer.Character then return end
                    if not localPlayer.Team then return end

                    local hasGun = false
                    for _, child in ipairs(localPlayer.Character:GetChildren()) do
                        if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("Cooldown") ~= nil then
                            hasGun = true
                            break
                        end
                    end
                    if not hasGun then return end

                    local targets = getTargets()
                    if #targets == 0 then return end

                    local root = localPlayer.Character:FindFirstChild("HumanoidRootPart")
                    if not root then return end
                    local origin = root.Position

                    local best, bestDist = nil, math.huge
                    for _, plr in ipairs(targets) do
                        local char = plr.Character
                        if not char then continue end
                        local targetRoot = char:FindFirstChild("HumanoidRootPart")
                        if not targetRoot then continue end
                        local d = (targetRoot.Position - origin).Magnitude
                        if d < bestDist then
                            bestDist = d
                            best = plr
                        end
                    end

                    if best and fire(best) then
                        lastFire = tick()
                    end
                end))
            end
        end
    })
end)

run(function()
    local AutoKill
    local remote = nil
    local lastFire = 0
    local cooldown = 0.2
    local gunEquipAttempts = 0

    local function getRemote()
        if not remote then
            local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
            if remotes then remote = remotes:FindFirstChild("ShootGun") end
        end
        return remote
    end

    local function getTargets()
        local localPlayer = game.Players.LocalPlayer
        if not localPlayer then return {} end
        local myMatch = localPlayer:GetAttribute("Match")
        if not myMatch then return {} end

        local targets = {}
        for _, plr in ipairs(game.Players:GetPlayers()) do
            if plr == localPlayer then continue end
            local char = plr.Character
            if not char then continue end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then continue end
            local theirMatch = plr:GetAttribute("Match")
            if theirMatch ~= myMatch then continue end
            if plr.Team and localPlayer.Team and plr.Team ~= localPlayer.Team then
                table.insert(targets, plr)
            end
        end
        return targets
    end

    local function getTargetPart(character)
        if not character then return nil end
        local root = character:FindFirstChild("HumanoidRootPart")
        if not root then return nil end
        local part = root:FindFirstChild("Part")
        if part and part:IsA("BasePart") then return part end
        return root
    end

    local function isGunEquipped(character)
        if not character then return false end
        for _, child in ipairs(character:GetChildren()) do
            if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("Cooldown") ~= nil then
                return true
            end
        end
        return false
    end

    local function equipGun()
        local player = game.Players.LocalPlayer
        if not player or not player.Character then return false end
        if isGunEquipped(player.Character) then return true end
        if player.Backpack then
            for _, tool in ipairs(player.Backpack:GetChildren()) do
                if tool:IsA("Tool") and tool.Name == "Default" and tool:GetAttribute("Cooldown") ~= nil then
                    pcall(function()
                        player.Character.Humanoid:EquipTool(tool)
                    end)
                    return true
                end
            end
        end
        return false
    end

    local function fire(targetPlayer)
        local remote = getRemote()
        if not remote then return false end
        local char = targetPlayer.Character
        if not char then return false end
        local targetPart = getTargetPart(char)
        if not targetPart then return false end

        local localPlayer = game.Players.LocalPlayer
        if not localPlayer or not localPlayer.Character then return false end
        local localChar = localPlayer.Character
        local root = localChar:FindFirstChild("HumanoidRootPart")
        local gunPos = root and root.Position or Vector3.new(0,0,0)

        local targetPos = targetPart.Position
        local args = {
            Vector3.new(gunPos.X, gunPos.Y, gunPos.Z),
            Vector3.new(targetPos.X, targetPos.Y, targetPos.Z),
            targetPart,
            Vector3.new(targetPos.X, targetPos.Y + 1, targetPos.Z)
        }
        pcall(function()
            remote:FireServer(unpack(args))
        end)
        return true
    end

    AutoKill = vape.Categories.Blatant:CreateModule({
        Name = 'AutoKill',
        Tooltip = 'shoots targets from anywhere bro :sob:',
        Function = function(callback)
            if callback then
                lastFire = 0
                gunEquipAttempts = 0
                AutoKill:Clean(runService.Heartbeat:Connect(function()
                    if not AutoKill.Enabled then return end
                    local localPlayer = game.Players.LocalPlayer
                    if not localPlayer or not localPlayer.Character then return end
                    if not localPlayer.Team then return end

                    if not isGunEquipped(localPlayer.Character) then
                        if equipGun() then
                            gunEquipAttempts = 0
                            task.wait(0.1)
                        else
                            gunEquipAttempts = gunEquipAttempts + 1
                            if gunEquipAttempts > 30 then
                                gunEquipAttempts = 0
                            end
                            return
                        end
                    end

                    if tick() - lastFire < cooldown then return end
                    local targets = getTargets()
                    if #targets == 0 then return end

                    local root = localPlayer.Character:FindFirstChild("HumanoidRootPart")
                    if not root then return end
                    local origin = root.Position

                    local best, bestDist = nil, math.huge
                    for _, plr in ipairs(targets) do
                        local char = plr.Character
                        if not char then continue end
                        local targetRoot = char:FindFirstChild("HumanoidRootPart")
                        if not targetRoot then continue end
                        local d = (targetRoot.Position - origin).Magnitude
                        if d < bestDist then
                            bestDist = d
                            best = plr
                        end
                    end

                    if best and fire(best) then
                        lastFire = tick()
                    end
                end))
            end
        end
    })
end)

run(function()
    local AutoWin
    local ModeDropdown
    local queueRemote = nil
    local leaveQueueRemote = nil
    local isQueuing = false
    local wasInMatch = false
    local autoKillModule = nil

    local function getAutoKill()
        if not autoKillModule then
            autoKillModule = vape.Modules["AutoKill"]
        end
        return autoKillModule
    end

    local function getQueueRemote()
        if not queueRemote then
            local globalMatchmaking = game:GetService("ReplicatedStorage"):FindFirstChild("GlobalMatchmaking")
            if globalMatchmaking then
                local remotes = globalMatchmaking:FindFirstChild("Remotes")
                if remotes then
                    queueRemote = remotes:FindFirstChild("JoinQueue")
                end
            end
        end
        return queueRemote
    end

    local function getLeaveQueueRemote()
        if not leaveQueueRemote then
            local globalMatchmaking = game:GetService("ReplicatedStorage"):FindFirstChild("GlobalMatchmaking")
            if globalMatchmaking then
                local remotes = globalMatchmaking:FindFirstChild("Remotes")
                if remotes then
                    leaveQueueRemote = remotes:FindFirstChild("LeaveQueue")
                end
            end
        end
        return leaveQueueRemote
    end

    local function isInMatch()
        local player = game.Players.LocalPlayer
        if not player then return false end
        local match = player:GetAttribute("Match")
        return match ~= nil and match ~= ""
    end

    local function joinQueue()
        if isQueuing then return end
        if isInMatch() then return end

        local remote = getQueueRemote()
        if not remote then return end

        local mode = ModeDropdown and ModeDropdown.Value or "Solo"
        isQueuing = true

        pcall(function()
            remote:InvokeServer(mode)
        end)

        task.delay(0.5, function()
            isQueuing = false
        end)
    end

    local function leaveQueue()
        local remote = getLeaveQueueRemote()
        if not remote then return end
        pcall(function()
            remote:FireServer()
        end)
        isQueuing = false
    end

    local function setAutoKill(state)
        local ak = getAutoKill()
        if ak and ak.Enabled ~= state then
            pcall(function()
                ak:Toggle()
            end)
        end
    end

    AutoWin = vape.Categories.Blatant:CreateModule({
        Name = 'AutoWin',
        Tooltip = 'queues into a match for u and wins (BLATANT)',
        Function = function(callback)
            if callback then
                wasInMatch = false
                isQueuing = false

                AutoWin:Clean(runService.Heartbeat:Connect(function()
                    if not AutoWin.Enabled then return end
                    local inMatch = isInMatch()
                    if inMatch and not wasInMatch then
                        setAutoKill(true)
                        wasInMatch = true
                    end

                    if not inMatch and wasInMatch then
                        setAutoKill(false)
                        wasInMatch = false
                        task.delay(1, function()
                            if AutoWin.Enabled and not isInMatch() then
                                joinQueue()
                            end
                        end)
                    end

                    if not inMatch and not isQueuing then
                        joinQueue()
                    end
                end))

                task.delay(0.5, function()
                    if AutoWin.Enabled and not isInMatch() then
                        joinQueue()
                    end
                end)

            else
                leaveQueue()
                setAutoKill(false)
                isQueuing = false
                wasInMatch = false
            end
        end
    })

    ModeDropdown = AutoWin:CreateDropdown({
        Name = 'Mode',
        List = {'Solo', 'Duo', 'Trio', 'Squad'},
        Default = 'Solo',
    })
end)

run(function()
    local running = false
    local knifeRemote = nil
    local gunRemote = nil

    local function getKnifeRemote()
        if not knifeRemote then
            local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
            if remotes then knifeRemote = remotes:FindFirstChild("ThrowStart") end
        end
        return knifeRemote
    end

    local function getGunRemote()
        if not gunRemote then
            local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
            if remotes then gunRemote = remotes:FindFirstChild("ShootGun") end
        end
        return gunRemote
    end

    local function fireKnife()
        local remote = getKnifeRemote()
        if not remote then return end
        local player = game.Players.LocalPlayer
        if not player or not player.Character then return end
        local root = player.Character:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local pos = root.Position
        local dir = Vector3.new(math.random(-100,100)/100, math.random(-50,50)/100, math.random(-100,100)/100).Unit
        pcall(function()
            remote:FireServer(pos, dir)
        end)
    end

    local function fireGun()
        local remote = getGunRemote()
        if not remote then return end
        local border
        pcall(function()
            border = workspace:WaitForChild("Prototype"):WaitForChild("Borders"):WaitForChild("Border")
        end)
        if not border then return end
        local args = {
            Vector3.new(91.56108856201172, 84.11688232421875, 8.409097671508789),
            Vector3.new(87.75314331054688, 66.67988586425781, 83.6183090209961),
            border,
            Vector3.new(88.2464599609375, 68.87638854980469, 73.87499237060547)
        }
        pcall(function()
            remote:FireServer(unpack(args))
        end)
    end

    NoiseAura = vape.Categories.Blatant:CreateModule({
        Name = 'NoiseAura',
        Tooltip = 'js to be annoying (knife req)',
        Function = function(callback)
            if callback then
                running = true
                NoiseAura:Clean(runService.Heartbeat:Connect(function()
                    if not running then return end
                    for i = 1, 1000 do
                        fireKnife()
                        fireGun()
                    end
                end))
            else
                running = false
            end
        end
    })
end)

run(function()
    local LarpWinStreaks
    local streakValue = 0
    local originalStreak = nil

    local function updateStreak()
        local player = game.Players.LocalPlayer
        if not player then return end
        if LarpWinStreaks and LarpWinStreaks.Enabled then
            player:SetAttribute("WinStreak", streakValue)
        end
    end

    LarpWinStreaks = vape.Categories.Utility:CreateModule({
        Name = "LarpWinStreaks",
        Tooltip = "fakes your win streak",
        Function = function(callback)
            local player = game.Players.LocalPlayer
            if not player then return end

            if callback then
                originalStreak = player:GetAttribute("WinStreak")
                updateStreak()
                LarpWinStreaks:Clean(player:GetAttributeChangedSignal("WinStreak"):Connect(function()
                    if LarpWinStreaks.Enabled then
                        updateStreak()
                    end
                end))
            else
                if originalStreak ~= nil then
                    player:SetAttribute("WinStreak", originalStreak)
                else
                    player:SetAttribute("WinStreak", 0)
                end
                originalStreak = nil
            end
        end
    })

    LarpWinStreaks:CreateSlider({
        Name = "Win Streak",
        Min = 0,
        Max = 999,
        Default = 0,
        Function = function(val)
            streakValue = val
            if LarpWinStreaks.Enabled then
                updateStreak()
            end
        end,
        Suffix = function(val)
            return val == 1 and "win" or "wins"
        end
    })
end)

run(function()
    local LarpWins
    local winsValue = 0
    local originalWins = nil

    local function updateWins()
        local player = game.Players.LocalPlayer
        if not player then return end
        if LarpWins and LarpWins.Enabled then
            player:SetAttribute("Wins", winsValue)
        end
    end

    LarpWins = vape.Categories.Utility:CreateModule({
        Name = "LarpWins",
        Tooltip = "fakes your total wins",
        Function = function(callback)
            local player = game.Players.LocalPlayer
            if not player then return end

            if callback then
                originalWins = player:GetAttribute("Wins")
                updateWins()
                LarpWins:Clean(player:GetAttributeChangedSignal("Wins"):Connect(function()
                    if LarpWins.Enabled then
                        updateWins()
                    end
                end))
            else
                if originalWins ~= nil then
                    player:SetAttribute("Wins", originalWins)
                else
                    player:SetAttribute("Wins", 0)
                end
                originalWins = nil
            end
        end
    })

    LarpWins:CreateSlider({
        Name = "Wins",
        Min = 0,
        Max = 99999,
        Default = 0,
        Function = function(val)
            winsValue = val
            if LarpWins.Enabled then
                updateWins()
            end
        end,
        Suffix = function(val)
            return val == 1 and "win" or "wins"
        end
    })
end)

run(function()
    local LarpBestWS
    local bestValue = 0
    local originalBest = nil

    local function updateBest()
        local player = game.Players.LocalPlayer
        if not player then return end
        if LarpBestWS and LarpBestWS.Enabled then
            player:SetAttribute("BestWinStreak", bestValue)
        end
    end

    LarpBestWS = vape.Categories.Utility:CreateModule({
        Name = "LarpBestWS",
        Tooltip = "fakes your best win streak",
        Function = function(callback)
            local player = game.Players.LocalPlayer
            if not player then return end

            if callback then
                originalBest = player:GetAttribute("BestWinStreak")
                updateBest()
                LarpBestWS:Clean(player:GetAttributeChangedSignal("BestWinStreak"):Connect(function()
                    if LarpBestWS.Enabled then
                        updateBest()
                    end
                end))
            else
                if originalBest ~= nil then
                    player:SetAttribute("BestWinStreak", originalBest)
                else
                    player:SetAttribute("BestWinStreak", 0)
                end
                originalBest = nil
            end
        end
    })

    LarpBestWS:CreateSlider({
        Name = "Best Win Streak",
        Min = 0,
        Max = 999,
        Default = 0,
        Function = function(val)
            bestValue = val
            if LarpBestWS.Enabled then
                updateBest()
            end
        end,
        Suffix = function(val)
            return val == 1 and "win" or "wins"
        end
    })
end)

run(function()
    local LarpCareerKills
    local killsValue = 0
    local originalKills = nil

    local function updateKills()
        local player = game.Players.LocalPlayer
        if not player then return end
        if LarpCareerKills and LarpCareerKills.Enabled then
            player:SetAttribute("CareerKills", killsValue)
        end
    end

    LarpCareerKills = vape.Categories.Utility:CreateModule({
        Name = "LarpCareerKills",
        Tooltip = "fakes your career kills",
        Function = function(callback)
            local player = game.Players.LocalPlayer
            if not player then return end

            if callback then
                originalKills = player:GetAttribute("CareerKills")
                updateKills()
                LarpCareerKills:Clean(player:GetAttributeChangedSignal("CareerKills"):Connect(function()
                    if LarpCareerKills.Enabled then
                        updateKills()
                    end
                end))
            else
                if originalKills ~= nil then
                    player:SetAttribute("CareerKills", originalKills)
                else
                    player:SetAttribute("CareerKills", 0)
                end
                originalKills = nil
            end
        end
    })

    LarpCareerKills:CreateSlider({
        Name = "Career Kills",
        Min = 0,
        Max = 999999,
        Default = 0,
        Function = function(val)
            killsValue = val
            if LarpCareerKills.Enabled then
                updateKills()
            end
        end,
        Suffix = function(val)
            return val == 1 and "kill" or "kills"
        end
    })
end)

run(function()
    local FastThrow
    local knifeTool = nil
    local originalThrowSpeed = 0

    local function findKnife()
        local player = game.Players.LocalPlayer
        if not player then return nil end
        local char = player.Character
        if char then
            for _, child in ipairs(char:GetChildren()) do
                if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("EquipAnimation") == "Knife_Equip" then
                    return child
                end
            end
        end
        local backpack = player.Backpack
        if backpack then
            for _, child in ipairs(backpack:GetChildren()) do
                if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("EquipAnimation") == "Knife_Equip" then
                    return child
                end
            end
        end
        return nil
    end

    local function applyThrowSpeed()
        knifeTool = findKnife()
        if knifeTool then
            originalThrowSpeed = knifeTool:GetAttribute("ThrowSpeed") or 0
            knifeTool:SetAttribute("ThrowSpeed", 9999)
        end
    end

    local function restoreThrowSpeed()
        if knifeTool then
            knifeTool:SetAttribute("ThrowSpeed", originalThrowSpeed)
            knifeTool = nil
        end
    end

    FastThrow = vape.Categories.Blatant:CreateModule({
        Name = 'FastThrow',
        Tooltip = 'makes ur knife throw hella fast',
        Function = function(callback)
            if callback then
                applyThrowSpeed()
                local player = game.Players.LocalPlayer
                if player then
                    local char = player.Character
                    if char then
                        FastThrow:Clean(char.ChildAdded:Connect(function(child)
                            if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("EquipAnimation") == "Knife_Equip" then
                                applyThrowSpeed()
                            end
                        end))
                    end
                    FastThrow:Clean(player.CharacterAdded:Connect(function(newChar)
                        task.wait(0.5)
                        applyThrowSpeed()
                        FastThrow:Clean(newChar.ChildAdded:Connect(function(child)
                            if child:IsA("Tool") and child.Name == "Default" and child:GetAttribute("EquipAnimation") == "Knife_Equip" then
                                applyThrowSpeed()
                            end
                        end))
                    end))
                end
            else
                restoreThrowSpeed()
            end
        end
    })
end)

