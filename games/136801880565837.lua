-- flick it

local run = function(func) func() end
local cloneref = cloneref or function(obj) return obj end
local playersService = cloneref(game:GetService('Players'))
local replicatedStorage = cloneref(game:GetService('ReplicatedStorage'))
local inputService = cloneref(game:GetService('UserInputService'))
local runService = cloneref(game:GetService('RunService'))
local renderStepped = runService.RenderStepped
local httpService = cloneref(game:GetService('HttpService'))
local lplr = playersService.LocalPlayer
local lchar = lplr.Character or lplr.CharacterAdded:Wait()
local vape = shared.vape

local function notif(...)
	return vape:CreateNotification(...)
end

for _, v in {'AntiRagdoll', 'AimAssist', 'AutoClicker', 'Reach', 'SilentAim', 'HitBoxes', 'Animation Player', 'Killaura', 'LongJump', 'AntiRagdoll', 'Blink', 'StaffDetector', 'MurderMystery'} do
	vape:Remove(v)
end

run(function()
    local SilentAim
    local oldFire = nil
    local bulletHandler = nil
    local fovEnabled = false
    local fovRadius = 150
    local showFov = false
    local fovCircle = nil
    local renderConn = nil

    local function getClosestPlayerToCursor()
        local character = lplr.Character
        if not character then return nil end
        local mousePos = inputService:GetMouseLocation()
        local closestPart = nil
        local closestScreenDist = math.huge
        local cam = workspace.CurrentCamera 
        if not cam then return nil end

        for _, player in ipairs(playersService:GetPlayers()) do
            if player ~= lplr and player.Character then
                local root = player.Character:FindFirstChild("HumanoidRootPart")
                local hum = player.Character:FindFirstChildOfClass("Humanoid")
                if root and hum and hum.Health > 0 then
                    local screenPoint = cam:WorldToScreenPoint(root.Position)
                    if screenPoint.Z > 0 then
                        local screenPos = Vector2.new(screenPoint.X, screenPoint.Y)
                        if fovEnabled then
                            local dist = (screenPos - mousePos).Magnitude
                            if dist > fovRadius then continue end
                        end
                        local dist = (screenPos - mousePos).Magnitude
                        if dist < closestScreenDist then
                            closestScreenDist = dist
                            closestPart = root
                        end
                    end
                end
            end
        end
        return closestPart
    end

    local function updateCircle()
        if not fovCircle then return end
        local mouse = inputService:GetMouseLocation()
        fovCircle.Position = mouse
        fovCircle.Radius = fovRadius
        fovCircle.Visible = showFov and SilentAim.Enabled and fovEnabled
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

    local function hookBulletHandler()
        local success, module = pcall(function()
            return require(game:GetService("ReplicatedStorage").ModuleScripts.GunModules.BulletHandler)
        end)
        if not success or not module then
            vape:CreateNotification("SilentAim", "BulletHandler not found", 3, "alert")
            return false
        end
        bulletHandler = module
        oldFire = bulletHandler.Fire
        bulletHandler.Fire = function(p6)
            local closestRoot = getClosestPlayerToCursor()
            if closestRoot then
                local origin = p6.Origin
                local newDirection = (closestRoot.Position - origin).Unit
                p6.Direction = newDirection
            end
            return oldFire(p6)
        end
        return true
    end

    local function unhookBulletHandler()
        if bulletHandler and oldFire then
            bulletHandler.Fire = oldFire
        end
        bulletHandler = nil
        oldFire = nil
    end

    SilentAim = vape.Categories.Combat:CreateModule({
        Name = "SilentAim",
        Tooltip = "redirects bullets to nearest enemy (closest to cursor) ",
        Function = function(callback)
            if callback then
                local hooked = hookBulletHandler()
                if not hooked then
                    SilentAim:Toggle()
                    return
                end
                if showFov and fovEnabled then createCircle() end

                SilentAim:Clean(function()
                    unhookBulletHandler()
                    destroyCircle()
                end)
            else
                unhookBulletHandler()
                destroyCircle()
            end
        end
    })

    local fovSizeSlider
    local showFovToggle
    SilentAim:CreateToggle({
        Name = "Enable FOV",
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
        Tooltip = "only redirect bullets to enemies inside the circle"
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
        Visible = false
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
        Tooltip = "draws a circle around your mouse"
    })
end)

