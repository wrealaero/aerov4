-- MVS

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
local vape = shared.vape
local lplr = playersService.LocalPlayer
local gameCamera = workspace.CurrentCamera
local entitylib = vape.Libraries.entity
entitylib.start()

for _, v in {'AntiRagdoll', 'FOV', 'SilentAim', 'Disabler', 'Hitboxes', 'MouseTP', 'MurderMystery', 'Killaura', 'AimAssist', 'AutoClicker', 'Reach', 'LongJump', 'PlayerModel', 'Search', 'Waypoints', 'StaffDetector',} do
	vape:Remove(v)
end

run(function()
    local SilentAim
    local oldIndex = nil
    local maxDistance = 150
    local fovEnabled = false
    local fovRadius = 150
    local showFov = false
    local fovCircle = nil
    local renderConn = nil

    local function isHoldingGun()
        local char = lplr.Character
        if not char then return false end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if not tool then return false end
        local name = tool.Name:lower()
        return name:find("gun") or name:find("revolver") or name:find("pistol") or name:find("rifle") or name:find("shotgun") or name:find("sniper")
    end

    local function isTargetInFOV(screenPos)
        if not fovEnabled then return true end
        local mousePos = inputService:GetMouseLocation()
        local dist = (mousePos - Vector2.new(screenPos.X, screenPos.Y)).Magnitude
        return dist <= fovRadius
    end

    local function getPlayer()
        if not lplr:GetAttribute("Map") then return nil end
        local myChar = lplr.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myRoot then return nil end

        local mouse = lplr:GetMouse()
        local mousePos = Vector2.new(mouse.X, mouse.Y)
        local myTeam = lplr:GetAttribute("Team")
        local myGame = lplr:GetAttribute("Game")

        local closest = nil
        local bestDist = math.huge

        for _, plr in ipairs(playersService:GetPlayers()) do
            if plr ~= lplr then
                local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                if root and plr:GetAttribute("Game") == myGame and plr:GetAttribute("Team") ~= myTeam then
                    local worldDist = (root.Position - myRoot.Position).Magnitude
                    if worldDist > maxDistance then continue end

                    local screenPos, onScreen = gameCamera:WorldToViewportPoint(root.Position)
                    if not onScreen then continue end

                    -- FOV check (circle around mouse)
                    if not isTargetInFOV(screenPos) then continue end

                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        closest = plr
                    end
                end
            end
        end
        return closest
    end

    local function updateCircle()
        if not fovCircle then return end
        local mouse = inputService:GetMouseLocation()
        fovCircle.Position = mouse
        fovCircle.Radius = fovRadius
        local shouldShow = showFov and SilentAim.Enabled and fovEnabled and isHoldingGun()
        fovCircle.Visible = shouldShow
    end

    local function createCircle()
        if fovCircle then return end
        if not Drawing then return end
        fovCircle = Drawing.new("Circle")
        fovCircle.Thickness = 2
        fovCircle.NumSides = 64
        fovCircle.Filled = false
        fovCircle.Color = Color3.fromRGB(255, 255, 255)
        fovCircle.Transparency = 0.5
        fovCircle.Visible = false
        fovCircle.ZIndex = 0
        updateCircle()
        if not renderConn then
            renderConn = runService.RenderStepped:Connect(updateCircle)
        end
    end

    local function destroyCircle()
        if renderConn then
            renderConn:Disconnect()
            renderConn = nil
        end
        if fovCircle then
            fovCircle:Remove()
            fovCircle = nil
        end
    end

    SilentAim = vape.Categories.Combat:CreateModule({
        Name = "SilentAim",
        Tooltip = "aims at nearest enemy – no wallbang",
        Function = function(callback)
            if callback then
                oldIndex = hookmetamethod(game, "__index", newcclosure(function(self, key)
                    if not checkcaller() and self == lplr:GetMouse() and key == "Hit" then
                        local target = getPlayer()
                        if target then
                            local root = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                            if root then
                                return CFrame.new(root.Position)
                            end
                        end
                    end
                    return oldIndex(self, key)
                end))

                if showFov and fovEnabled then createCircle() end

                SilentAim:Clean(function()
                    if oldIndex then
                        hookmetamethod(game, "__index", oldIndex)
                        oldIndex = nil
                    end
                    destroyCircle()
                end)
            else
                if oldIndex then
                    hookmetamethod(game, "__index", oldIndex)
                    oldIndex = nil
                end
                destroyCircle()
            end
        end
    })

    SilentAim:CreateSlider({
        Name = "Range",
        Min = 10,
        Max = 500,
        Default = 150,
        Function = function(val)
            maxDistance = val
        end,
        Suffix = function(val)
            return val == 1 and "stud" or "studs"
        end
    })

    local fovSizeSlider
    local showFovToggle
    SilentAim:CreateToggle({
        Name = "FOV",
        Default = false,
        Function = function(callback)
            fovEnabled = callback
            if fovSizeSlider and fovSizeSlider.Object then
                fovSizeSlider.Object.Visible = callback
            end
            if showFovToggle and showFovToggle.Object then
                showFovToggle.Object.Visible = callback
            end
            if callback and SilentAim.Enabled and showFov then
                createCircle()
            elseif not callback then
                destroyCircle()
            else
                updateCircle()
            end
        end,
    })

    fovSizeSlider = SilentAim:CreateSlider({
        Name = "FOV Size",
        Min = 10,
        Max = 600,
        Default = 150,
        Function = function(val)
            fovRadius = val
            updateCircle()
        end,
        Suffix = "pixels",
        Darker = true,
        Visible = false,
    })

    showFovToggle = SilentAim:CreateToggle({
        Name = "Show FOV",
        Default = false,
        Function = function(callback)
            showFov = callback
            if callback and SilentAim.Enabled and fovEnabled then
                createCircle()
            elseif not callback then
                destroyCircle()
            else
                updateCircle()
            end
        end,
        Darker = true,
        Visible = false,
    })
end)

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
    local NoGunCooldown

    local function patchGun()
        local char = lplr.Character
        if not char then return end
        local gun = nil
        for _, tool in pairs(char:GetChildren()) do
            if tool:IsA("Tool") then
                local name = tool.Name:lower()
                if name:find("gun") or name:find("pistol") or name:find("revolver") or name:find("rifle") or name:find("shotgun") then
                    gun = tool
                    break
                end
            end
        end
        if not gun then return end

        local ls = gun:FindFirstChild("LocalScript")
        if not ls then return end
        local env = getsenv(ls)
        if not env then return end
        local connections = getconnections(gun.Activated)
        for _, conn in ipairs(connections) do
            local func = conn.Function
            local upvalues = debug.getupvalues(func)
            for i, val in ipairs(upvalues) do
                if type(val) == "boolean" then
                    debug.setupvalue(func, i, false)
                end
            end
        end
    end

    NoGunCooldown = vape.Categories.Blatant:CreateModule({
        Name = "No Gun Cooldown",
        Tooltip = "removes the delay between shots ",
        Function = function(callback)
            if callback then
                NoGunCooldown:Clean(runService.Heartbeat:Connect(function()
                    if not NoGunCooldown.Enabled then return end
                    patchGun()
                end))
                NoGunCooldown:Clean(lplr.CharacterAdded:Connect(function()
                    task.wait(1)
                    patchGun()
                end))
                task.wait(1)
                patchGun()
            end
        end
    })
end)

run(function()
    local AutoKillKnife

    local function findKnife()
        local char = lplr.Character
        if not char then return nil end
        for _, tool in pairs(char:GetChildren()) do
            if tool:IsA("Tool") and (tool.Name:lower():find("knife") or tool.Name:lower():find("blade")) then
                return tool
            end
        end
        for _, tool in pairs(lplr.Backpack:GetChildren()) do
            if tool:IsA("Tool") and (tool.Name:lower():find("knife") or tool.Name:lower():find("blade")) then
                return tool
            end
        end
        return nil
    end

    local function equipKnife(knife)
        if not knife then return false end
        if knife.Parent == lplr.Character then return true end
        knife.Parent = lplr.Character
        task.wait(0.15)
        return knife.Parent == lplr.Character
    end

    local function teleportBehind(target)
        local char = lplr.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local targetRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        if not targetRoot then return end
        local behind = targetRoot.Position - (targetRoot.CFrame.LookVector * 2) + Vector3.new(0, 2, 0)
        root.CFrame = CFrame.new(behind, targetRoot.Position)
        task.wait(0.05)
    end

    local function getBestEnemy()
        local char = lplr.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return nil end
        local myTeam = lplr:GetAttribute("Team")
        local myGame = lplr:GetAttribute("Game")
        local best = nil
        local bestDist = math.huge
        for _, plr in pairs(playersService:GetPlayers()) do
            if plr ~= lplr then
                local tRoot = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                if tRoot and plr:GetAttribute("Game") == myGame and plr:GetAttribute("Team") ~= myTeam then
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then
                        local dist = (tRoot.Position - root.Position).Magnitude
                        if dist < bestDist then
                            bestDist = dist
                            best = plr
                        end
                    end
                end
            end
        end
        return best
    end

    AutoKillKnife = vape.Categories.Blatant:CreateModule({
        Name = "AutoKill (Knife)",
        Tooltip = "teleports behind nearest enemy and slashes em",
        Function = function(callback)
            if callback then
                AutoKillKnife:Clean(task.spawn(function()
                    while AutoKillKnife.Enabled do
                        local enemy = getBestEnemy()
                        if enemy then
                            local knife = findKnife()
                            if knife and equipKnife(knife) then
                                teleportBehind(enemy)
                                knife:Activate()
                                task.wait(0.1)
                                knife:Activate()
                            end
                        end
                        task.wait(0.1)
                    end
                end))
            end
        end
    })
end)