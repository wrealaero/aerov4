-- SELL LEMONS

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

for _, v in {'AntiRagdoll', 'AimAssist', 'AutoClicker', 'Reach', 'SilentAim', 'TriggerBot', 'HitBoxes', 'Animation Player', 'Invisible', 'Killaura', 'LongJump', 'TargetStrafe', 'AntiRagdoll', 'Blink', 'StaffDetector', 'MurderMystery'} do
	vape:Remove(v)
end

local myTycoonCache = nil

local function findMyTycoon()
	if myTycoonCache and myTycoonCache.Parent then
		local owner = myTycoonCache:FindFirstChild("Owner")
		if owner and tostring(owner.Value) == lplr.Name then
			return myTycoonCache
		end
	end
	myTycoonCache = nil
	for i = 1, 10 do
		local tycoon = workspace:FindFirstChild("Tycoon"..i)
		if tycoon then
			local owner = tycoon:FindFirstChild("Owner")
			if owner and tostring(owner.Value) == lplr.Name then
				myTycoonCache = tycoon
				return tycoon
			end
		end
	end
	return nil
end

local function getAllButtons()
	local result = {}
	local myTycoon = findMyTycoon()
	if not myTycoon then return result end

	local purchasesFolder = myTycoon:FindFirstChild("Purchases")
	if not purchasesFolder then return result end

	for _, category in pairs(purchasesFolder:GetChildren()) do
		local buttonsFolder = category:FindFirstChild("Buttons")
		if buttonsFolder then
			for _, btn in pairs(buttonsFolder:GetDescendants()) do
				if btn:IsA("BasePart") then
					table.insert(result, btn)
				end
			end
		end
	end

	return result
end

local SUFFIXES = {
	[""] = 0, ["k"] = 3, ["thousand"] = 3,
	["million"] = 6, ["m"] = 6,
	["billion"] = 9, ["b"] = 9,
	["trillion"] = 12, ["t"] = 12,
	["quadrillion"] = 15, ["qd"] = 15,
	["quintillion"] = 18, ["qn"] = 18,
	["sextillion"] = 21, ["sx"] = 21,
	["septillion"] = 24, ["sp"] = 24,
	["octillion"] = 27, ["oc"] = 27,
	["nonillion"] = 30, ["nv"] = 30,
	["decillion"] = 33, ["dc"] = 33,
	["undecillion"] = 36, ["ud"] = 36,
	["duodecillion"] = 39, ["dd"] = 39,
	["tredecillion"] = 42, ["td"] = 42,
	["quattuordecillion"] = 45, ["qdd"] = 45,
	["quindecillion"] = 48, ["qnd"] = 48,
	["sexdecillion"] = 51, ["sxd"] = 51,
	["septendecillion"] = 54, ["spd"] = 54,
	["octodecillion"] = 57, ["ocd"] = 57,
	["novemdecillion"] = 60, ["nvd"] = 60,
	["vigintillion"] = 63, ["vg"] = 63,
}

local function parseAmount(numText, magText)
	if not numText then return nil end

	numText = tostring(numText):gsub("[%$,]", ""):gsub("%s+", "")
	local mantissa = tonumber(numText)
	if not mantissa then return nil end

	local exponent = 0
	if magText and magText ~= "" then
		local cleanMag = tostring(magText):gsub("%s+", ""):lower()
		exponent = SUFFIXES[cleanMag] or 0
	end

	return {mantissa = mantissa, exponent = exponent}
end

local function isLess(a, b)
	if not a then return false end
	if not b then return true end
	if a.exponent ~= b.exponent then
		return a.exponent < b.exponent
	end
	return a.mantissa < b.mantissa
end

local function getMyCash()
	local leaderstats = lplr:FindFirstChild("leaderstats")
	if not leaderstats then return nil end
	local cash = leaderstats:FindFirstChild("Cash")
	if not cash then return nil end

	local text = tostring(cash.Value)
	text = text:gsub("[\194-\244][\128-\191]*", function(c)
		if c == "$" then return c end
		return ""
	end)
	text = text:gsub("[^%$%d%.%a]", "")

	local num, mag = text:match("^%$?([%d%.]+)(.*)$")
	return parseAmount(num, mag)
end

local function cleanText(text)
	text = tostring(text)
	text = text:gsub("[\194-\244][\128-\191]*", function(c)
		if c == "$" then return c end
		return ""
	end)
	text = text:gsub("[^%$%d%.%a]", "")
	return text
end

local function getButtonPrice(buttonPart)
	local gui = buttonPart:FindFirstChild("Gui")
	if not gui then return nil end

	local price = gui:FindFirstChild("Price")
	local priceMag = gui:FindFirstChild("PriceMag")
	if not price then return nil end

	local priceText = price:IsA("TextLabel") and price.Text or (price:FindFirstChildWhichIsA("TextLabel") and price:FindFirstChildWhichIsA("TextLabel").Text)
	local magText = ""
	if priceMag then
		magText = priceMag:IsA("TextLabel") and priceMag.Text or (priceMag:FindFirstChildWhichIsA("TextLabel") and priceMag:FindFirstChildWhichIsA("TextLabel").Text) or ""
	end

	if not priceText then return nil end

	priceText = cleanText(priceText)
	magText = cleanText(magText)

	local num, inlineMag = priceText:match("^%$?([%d%.]+)(.*)$")
	if not num then return nil end

	if inlineMag and inlineMag ~= "" then
		magText = inlineMag
	end

	return parseAmount(num, magText)
end

local function getAllButtonsWithPrices()
	local result = {}
	local myTycoon = findMyTycoon()
	if not myTycoon then return result end

	local purchasesFolder = myTycoon:FindFirstChild("Purchases")
	if not purchasesFolder then return result end

	for _, category in pairs(purchasesFolder:GetChildren()) do
		local buttonsFolder = category:FindFirstChild("Buttons")
		if buttonsFolder then
			for _, btn in pairs(buttonsFolder:GetDescendants()) do
				if btn:IsA("BasePart") then
					local price = getButtonPrice(btn)
					if price then
						table.insert(result, {part = btn, price = price})
					end
				end
			end
		end
	end

	return result
end

run(function()
	local ButtonESP
	local ButtonColor
	local ButtonFolder = Instance.new('Folder')
	ButtonFolder.Name = 'ButtonESPFolder'
	ButtonFolder.Parent = vape.gui

	local Reference = {}

	local function getHue()
		if ButtonColor then
			return ButtonColor.Hue, ButtonColor.Sat, ButtonColor.Value
		end
		return 0, 1, 1
	end

	local function getAllButtons()
		local result = {}
		local myTycoon = findMyTycoon()
		if not myTycoon then return result end

		local purchasesFolder = myTycoon:FindFirstChild("Purchases")
		if not purchasesFolder then return result end

		for _, category in pairs(purchasesFolder:GetChildren()) do
			for _, child in pairs(category:GetChildren()) do
				if child:IsA("BasePart") then
					local name = child.Name
					if name == "Button" or name == "Base" or name == "Purchase" then
						table.insert(result, child)
					end
				end
			end
			for _, descendant in pairs(category:GetDescendants()) do
				if descendant:IsA("BasePart") and not table.find(result, descendant) then
					local name = descendant.Name
					if name == "Button" or name == "Base" or name == "Purchase" then
						table.insert(result, descendant)
					end
				end
			end
		end

		return result
	end

	local function highlightButton(button)
		if Reference[button] then return end
		local h, s, v = getHue()
		local highlight = Instance.new('Highlight')
		highlight.Name = 'ButtonESPHighlight'
		highlight.Adornee = button
		highlight.FillColor = Color3.fromHSV(h, s, v)
		highlight.OutlineColor = Color3.fromHSV(h, s, v)
		highlight.FillTransparency = 0.5
		highlight.OutlineTransparency = 0
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = ButtonFolder
		Reference[button] = highlight
	end

	local function clearHighlights()
		for _, v in pairs(Reference) do
			if v then v:Destroy() end
		end
		table.clear(Reference)
	end

	local function scanButtons()
		local buttons = getAllButtons()
		local seen = {}

		for _, btn in ipairs(buttons) do
			seen[btn] = true
			if not Reference[btn] then
				highlightButton(btn)
			end
		end

		for button, highlight in pairs(Reference) do
			if not seen[button] or not button.Parent then
				if highlight then highlight:Destroy() end
				Reference[button] = nil
			end
		end
	end

	ButtonESP = vape.Categories.Render:CreateModule({
		Name = 'ButtonESP',
		Function = function(callback)
			if callback then
				scanButtons()
				ButtonESP:Clean(runService.RenderStepped:Connect(scanButtons))
			else
				clearHighlights()
			end
		end,
		Tooltip = 'highlights all the purchase buttons in ur tycoon'
	})

	ButtonColor = ButtonESP:CreateColorSlider({
		Name = 'Color',
		DefaultValue = 0.5,
		Function = function(hue, sat, val)
			local color = Color3.fromHSV(hue, sat, val)
			for _, v in pairs(Reference) do
				v.FillColor = color
				v.OutlineColor = color
			end
		end
	})
end)

run(function()
	local TeleportToButton
	local teleportDelay = 1

	local function teleportTo(part)
		local hrp = lplr.Character and lplr.Character:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local cf = part.CFrame + Vector3.new(0, 5, 0)
		hrp.CFrame = cf
	end

	local function findCheapestAffordable()
		local myCash = getMyCash()
		local buttons = getAllButtonsWithPrices()
		local cheapest = nil

		for _, entry in ipairs(buttons) do
			if not isLess(myCash, entry.price) then
				if not cheapest or isLess(entry.price, cheapest.price) then
					cheapest = entry
				end
			end
		end

		return cheapest
	end

	TeleportToButton = vape.Categories.Blatant:CreateModule({
		Name = 'TeleportToButton',
		Function = function(callback)
			if callback then
				TeleportToButton:Clean(task.spawn(function()
					repeat
						local target = findCheapestAffordable()
						if target then
							teleportTo(target.part)
						end
						task.wait(teleportDelay)
					until not TeleportToButton.Enabled
				end))
			end
		end,
		Tooltip = 'teleport to the cheapest button'
	})

	TeleportToButton:CreateSlider({
		Name = 'Check Delay',
		Min = 0.1,
		Max = 5,
		Default = 1,
		Function = function(val)
			teleportDelay = val
		end,
		Decimal = 10,
	})
end)

run(function()
    local AutoBuyButtons
    local buyDelay = 1
    local buyLock = {}

    local function findMyTycoon()
        for i = 1, 10 do
            local tycoon = workspace:FindFirstChild("Tycoon"..i)
            if tycoon then
                local owner = tycoon:FindFirstChild("Owner")
                if owner and tostring(owner.Value) == lplr.Name then
                    return tycoon
                end
            end
        end
        return nil
    end

    AutoBuyButtons = vape.Categories.Blatant:CreateModule({
        Name = 'AutoBuyButtons',
        Tooltip = 'buys all buttons in yo base',
        Function = function(callback)
            if callback then
                AutoBuyButtons:Clean(task.spawn(function()
                    while AutoBuyButtons.Enabled do
                        local myTycoon = findMyTycoon()
                        if myTycoon then
                            local purchases = myTycoon:FindFirstChild('Purchases')
                            if purchases then
                                for _, obj in pairs(purchases:GetDescendants()) do
                                    if not AutoBuyButtons.Enabled then break end
                                    if obj:IsA("RemoteFunction") and obj.Name == "Purchase" then
                                        if buyLock[obj] then continue end
                                        local btn = obj.Parent
                                        if not btn then continue end
                                        if btn:GetAttribute("Purchased") == true then continue end
                                        if btn:GetAttribute("Enabled") == false then continue end
                                        if btn:GetAttribute("Shown") == false then continue end
                                        buyLock[obj] = true
                                        task.spawn(function()
                                            pcall(function() obj:InvokeServer(false) end)
                                            task.wait(1)
                                            buyLock[obj] = nil
                                        end)
                                        task.wait(buyDelay) 
                                    end
                                end
                            end
                        end
                        task.wait(0.5) 
                    end
                end))
            end
        end
    })

    AutoBuyButtons:CreateSlider({
        Name = 'Buy Delay',
        Min = 0.1,
        Max = 3,
        Default = 1,
        Function = function(val) buyDelay = val end,
        Decimal = 10,
    })
end)

run(function()
    local AutoUpgrade
    local upgradeDelay = 1
    local selectedOption = "Lemon Stand"
    local upgradeAmount = 5

    local function findMyTycoon()
        for i = 1, 10 do
            local tycoon = workspace:FindFirstChild("Tycoon"..i)
            if tycoon then
                local owner = tycoon:FindFirstChild("Owner")
                if owner and tostring(owner.Value) == lplr.Name then
                    return tycoon
                end
            end
        end
        return nil
    end

    local function findUpgradeRemote(folder)
        if not folder then return nil end
        for _, child in ipairs(folder:GetDescendants()) do
            if child.Name == "Upgrade" and (child:IsA("RemoteEvent") or child:IsA("RemoteFunction")) then
                return child
            end
        end
        return nil
    end

    local function doUpgrade()
        local myTycoon = findMyTycoon()
        if not myTycoon then return end
        local purchases = myTycoon:FindFirstChild("Purchases")
        if not purchases then return end
        local targetFolder = purchases:FindFirstChild(selectedOption)
        if not targetFolder then return end
        local remote = findUpgradeRemote(targetFolder)
        if not remote then return end

        if remote:IsA("RemoteFunction") then
            pcall(function() remote:InvokeServer(upgradeAmount) end)
        else 
            pcall(function() remote:FireServer(upgradeAmount) end)
        end
    end

    AutoUpgrade = vape.Categories.Inventory:CreateModule({
        Name = "AutoUpgrade",
        HoverText = "Automatically upgrades the selected tycoon element",
        Function = function(callback)
            if callback then
                AutoUpgrade:Clean(task.spawn(function()
                    repeat
                        doUpgrade()
                        task.wait(upgradeDelay)
                    until not AutoUpgrade.Enabled
                end))
            end
        end
    })

    local options = {"Lemon Stand", "LemonDash", "Lemon Trading", "Lemon Depot", "Lemon Labs", "Lemon Republic", "Lemon Robotics", "LemonX"}
    AutoUpgrade:CreateDropdown({
        Name = "Upgrade Target",
        List = options,
        Default = "Lemon Stand",
        Function = function(val)
            selectedOption = val
        end
    })

    AutoUpgrade:CreateSlider({
        Name = "Upgrade Amount",
        Min = 1,
        Max = 50,
        Default = 5,
        Function = function(val)
            upgradeAmount = math.floor(val) 
        end,
    })

    AutoUpgrade:CreateSlider({
        Name = "Upgrade Delay",
        Min = 0,
        Max = 5,
        Default = 1,
        Function = function(val)
            upgradeDelay = val
        end,
        Decimal = 10
    })
end)

run(function()
    local AutoLemonTree
    local AllTycoonsToggle

    local function getTreesWithFruits()
        local result = {}
        local tycoons = {}

        if AllTycoonsToggle and AllTycoonsToggle.Enabled then
            for i = 1, 10 do
                local tycoon = workspace:FindFirstChild("Tycoon"..i)
                if tycoon then
                    table.insert(tycoons, tycoon)
                end
            end
        else
            local myTycoon = findMyTycoon()
            if myTycoon then
                table.insert(tycoons, myTycoon)
            end
        end

        for _, tycoon in ipairs(tycoons) do
            local constant = tycoon:FindFirstChild("Constant")
            if constant then
                local treesFolder = constant:FindFirstChild("Trees")
                if treesFolder then
                    for _, tree in pairs(treesFolder:GetChildren()) do
                        if tree.Name == "LemonTree" then
                            local hasFruit = false
                            for _, child in pairs(tree:GetChildren()) do
                                if child.Name == "Fruit" then
                                    hasFruit = true
                                    break
                                end
                            end
                            if hasFruit then
                                table.insert(result, tree)
                            end
                        end
                    end
                end
            end
        end

        return result
    end

    local function getTreePosition(tree)
        if tree:IsA("Model") then
            return tree.PrimaryPart and tree.PrimaryPart.Position or (tree:FindFirstChildWhichIsA("BasePart") and tree:FindFirstChildWhichIsA("BasePart").Position)
        elseif tree:IsA("BasePart") then
            return tree.Position
        end
        return nil
    end

    local function teleportTo(pos)
        local hrp = lplr.Character and lplr.Character:FindFirstChild("HumanoidRootPart")
        if not hrp or not pos then return end
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
    end

    local function collectTreeFruits(tree)
        local totalCollected = 0
        local maxAttempts = 15
        local attempts = 0

        while attempts < maxAttempts do
            attempts = attempts + 1
            local fruits = {}
            for _, child in pairs(tree:GetChildren()) do
                if child.Name == "Fruit" then
                    table.insert(fruits, child)
                end
            end

            if #fruits == 0 then
                break
            end

            for _, fruit in ipairs(fruits) do
                local detector = fruit:FindFirstChildWhichIsA("ClickDetector", true)
                if detector then
                    pcall(function()
                        fireclickdetector(detector, 0, "MouseClick")
                    end)
                    fruit:Destroy()
                    totalCollected = totalCollected + 1
                    task.wait(0.08)
                end
            end

            task.wait(0.2)
        end

        return totalCollected
    end

    AutoLemonTree = vape.Categories.Blatant:CreateModule({
        Name = 'AutoLemonTree',
        Tooltip = 'teleports to lemon trees and collect the lemons for u',
        Function = function(callback)
            if callback then
                AutoLemonTree:Clean(task.spawn(function()
                    while AutoLemonTree.Enabled do
                        local trees = getTreesWithFruits()
                        local collectedAny = false

                        if #trees == 0 then
                            task.wait(3)
                            continue
                        end

                        for _, tree in ipairs(trees) do
                            if not AutoLemonTree.Enabled then break end
                            local pos = getTreePosition(tree)
                            if pos then
                                teleportTo(pos)
                                task.wait(0.5)
                                local collected = collectTreeFruits(tree)
                                if collected > 0 then
                                    collectedAny = true
                                end
                            end
                        end

                        if not collectedAny then
                            task.wait(2)
                        end
                    end
                end))
            end
        end
    })

    AllTycoonsToggle = AutoLemonTree:CreateToggle({
        Name = 'All Tycoons',
        Default = false,
        Tooltip = 'collect from all tycoons (not just yours)'
    })
end)

run(function()
    local LemonAura
    local fruitCache = {}
    local lastCacheUpdate = 0
    local CACHE_INTERVAL = 2
    local RANGE = 22

    local function rebuildCache()
        table.clear(fruitCache)
        for _, tree in ipairs(workspace:GetDescendants()) do
            if tree:IsA("Model") and tree.Name == "LemonTree" then
                for _, fruit in ipairs(tree:GetChildren()) do
                    if fruit.Name == "Fruit" then
                        local detector = fruit:FindFirstChildWhichIsA("ClickDetector", true)
                        if detector then
                            local clickPart = fruit:FindFirstChild("ClickFruitPart") or fruit:FindFirstChild("ClickPart") or fruit:FindFirstChildWhichIsA("BasePart") or fruit
                            if clickPart and clickPart:IsA("BasePart") then
                                table.insert(fruitCache, {
                                    part = clickPart,
                                    detector = detector
                                })
                            end
                        end
                    end
                end
            end
        end
    end

    local function collectNearby(origin)
        for _, entry in ipairs(fruitCache) do
            local dist = (origin - entry.part.Position).Magnitude
            if dist <= RANGE then
                pcall(function()
                    fireclickdetector(entry.detector, 0, "MouseClick")
                end)
            end
        end
    end

    LemonAura = vape.Categories.Render:CreateModule({
        Name = 'LemonAura',
        Tooltip = 'collects lemons near you',
        Function = function(callback)
            if callback then
                rebuildCache()
                LemonAura:Clean(task.spawn(function()
                    while LemonAura.Enabled do
                        local now = tick()
                        if now - lastCacheUpdate >= CACHE_INTERVAL then
                            lastCacheUpdate = now
                            rebuildCache()
                        end
                        local hrp = lplr.Character and lplr.Character:FindFirstChild("HumanoidRootPart")
                        if hrp then
                            collectNearby(hrp.Position)
                        end
                        task.wait(0.3)
                    end
                end))
            else
                table.clear(fruitCache)
            end
        end
    })
end)

run(function()
    local AutoPhone
    local attemptRaise = false

    AutoPhone = vape.Categories.Blatant:CreateModule({
        Name = 'AutoPhone',
        Tooltip = 'automatically accepts phone offers',
        Function = function(callback)
            if callback then
                AutoPhone:Clean(task.spawn(function()
                    while AutoPhone.Enabled do
                        local tycoon = findMyTycoon()
                        if tycoon then
                            local remotes = tycoon:FindFirstChild("Remotes")
                            if remotes then
                                local phoneRemote = remotes:FindFirstChild("PhoneOffer")
                                if phoneRemote then
                                    if attemptRaise then
                                        pcall(function()
                                            phoneRemote:FireServer("Raise")
                                        end)
                                        task.wait(0.15)
                                    end
                                    pcall(function()
                                        phoneRemote:FireServer("Accept")
                                    end)
                                end
                            end
                        end
                        task.wait(0.5)
                    end
                end))
            end
        end
    })

    AutoPhone:CreateToggle({
        Name = 'Attempt to Raise',
        Default = false,
        Function = function(callback) attemptRaise = callback end,
        Tooltip = 'risky - chances to lose money'
    })
end)

run(function()
    local AutoWin
    local raceEnabled = false
    local tradeEnabled = false

    AutoWin = vape.Categories.Blatant:CreateModule({
        Name = 'AutoWin',
        Tooltip = 'automatically wins minigames',
        Function = function(callback)
            if callback then
                AutoWin:Clean(task.spawn(function()
                    repeat
                        local core = replicatedStorage:FindFirstChild('Core')
                        if core then
                            local request = core:FindFirstChild('RemoteRequest')
                            if request then
                                if raceEnabled then
                                    local startRace = request:FindFirstChild('MinigameRaceService.Start')
                                    local endRace = request:FindFirstChild('MinigameRaceService.End')
                                    if startRace and endRace then
                                        pcall(function()
                                            startRace:InvokeServer()
                                            task.wait(0.1)
                                            endRace:InvokeServer(1)
                                        end)
                                    end
                                end
                                if tradeEnabled then
                                    local startTrade = request:FindFirstChild('MinigameTradeService.Start')
                                    local endTrade = request:FindFirstChild('MinigameTradeService.End')
                                    if startTrade and endTrade then
                                        pcall(function()
                                            startTrade:InvokeServer()
                                            task.wait(0.1)
                                            endTrade:InvokeServer(1)
                                        end)
                                    end
                                end
                            end
                        end
                        task.wait(1)
                    until not AutoWin.Enabled
                end))
            end
        end
    })

    AutoWin:CreateToggle({
        Name = 'Race',
        Default = false,
        Function = function(callback) raceEnabled = callback end,
        Tooltip = 'auto wins race minigame'
    })

    AutoWin:CreateToggle({
        Name = 'Trade',
        Default = false,
        Function = function(callback) tradeEnabled = callback end,
        Tooltip = 'auto wins trade minigame'
    })
end)

run(function()
    local AutoCollectDrops

    AutoCollectDrops = vape.Categories.Blatant:CreateModule({
        Name = 'AutoCollectDrops',
        Tooltip = 'auto collects cash drops for u',
        Function = function(callback)
            if callback then
                AutoCollectDrops:Clean(task.spawn(function()
                    local core = replicatedStorage:FindFirstChild('Core')
                    if core then
                        local signal = core:FindFirstChild('RemoteSignal')
                        local request = core:FindFirstChild('RemoteRequest')
                        if signal and request then
                            local newDrop = signal:FindFirstChild('CashDropService.New')
                            local redeemDrop = request:FindFirstChild('CashDropService.Redeem')
                            if newDrop and redeemDrop then
                                local conn
                                conn = newDrop.OnClientEvent:Connect(function(id)
                                    if not AutoCollectDrops.Enabled then
                                        if conn then conn:Disconnect() end
                                        return
                                    end
                                    pcall(function() redeemDrop:InvokeServer(id) end)
                                end)
                                AutoCollectDrops:Clean(conn)
                            end
                        end
                    end

                    while AutoCollectDrops.Enabled do
                        local dropsFolder = workspace:FindFirstChild('CashDrops')
                        if dropsFolder then
                            local parts = {}
                            for _, obj in pairs(dropsFolder:GetDescendants()) do
                                if obj:IsA('BasePart') then
                                    table.insert(parts, obj)
                                end
                            end
                            if #parts > 0 then
                                local hrp = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
                                if hrp then
                                    local saved = hrp.CFrame
                                    for _, part in ipairs(parts) do
                                        if not AutoCollectDrops.Enabled then break end
                                        pcall(function()
                                            hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
                                        end)
                                        task.wait(0.15)
                                    end
                                    pcall(function() hrp.CFrame = saved end)
                                end
                            end
                        end
                        task.wait(3)
                    end
                end))
            end
        end
    })
end)

run(function()
    local AutoWake
    local INCOME_STREAMS = {
        'LemonDash', 'LemonDepot', 'LemonLabs',
        'LemonTrading', 'LemonRepublic', 'LemonRobotics',
        'LemonStand', 'LemonX'
    }

    AutoWake = vape.Categories.Utility:CreateModule({
        Name = 'AutoWake',
        Tooltip = 'automatically clicks all ur income streams for cash',
        Function = function(callback)
            if callback then
                AutoWake:Clean(task.spawn(function()
                    while AutoWake.Enabled do
                        local myTycoon = findMyTycoon()
                        if myTycoon then
                            local remotes = myTycoon:FindFirstChild('Remotes')
                            if remotes then
                                local wake = remotes:FindFirstChild('WakeIncomeStream')
                                if wake and wake:IsA('RemoteFunction') then
                                    for _, stream in ipairs(INCOME_STREAMS) do
                                        if not AutoWake.Enabled then break end
                                        pcall(function() wake:InvokeServer(stream) end)
                                        task.wait(0.05)
                                    end
                                end
                            end
                        end
                        task.wait(0.5)
                    end
                end))
            end
        end
    })
end)

run(function()
    local AutoRebirth
    local rebirthCooldown = false

    local SUFFIXES = {
        ["k"] = 3, ["thousand"] = 3,
        ["m"] = 6, ["million"] = 6,
        ["b"] = 9, ["billion"] = 9,
        ["t"] = 12, ["trillion"] = 12,
        ["qd"] = 15, ["quadrillion"] = 15,
        ["qn"] = 18, ["quintillion"] = 18,
        ["sx"] = 21, ["sextillion"] = 21,
        ["sp"] = 24, ["septillion"] = 24,
        ["oc"] = 27, ["octillion"] = 27,
        ["nv"] = 30, ["nonillion"] = 30,
        ["dc"] = 33, ["decillion"] = 33,
        ["ud"] = 36, ["undecillion"] = 36,
        ["dd"] = 39, ["duodecillion"] = 39,
        ["td"] = 42, ["tredecillion"] = 42,
        ["qdd"] = 45, ["quattuordecillion"] = 45,
        ["qnd"] = 48, ["quindecillion"] = 48,
        ["sxd"] = 51, ["sexdecillion"] = 51,
        ["spd"] = 54, ["septendecillion"] = 54,
        ["ocd"] = 57, ["octodecillion"] = 57,
        ["nvd"] = 60, ["novemdecillion"] = 60,
        ["vg"] = 63, ["vigintillion"] = 63,
    }

    local function parseSuffixNumber(str)
        if not str then return 0 end
        str = tostring(str):gsub("[%$,]", ""):gsub("%s+", "")
        local num, suffix = str:match("^([%d%.]+)(.*)$")
        if not num then return 0 end
        local mantissa = tonumber(num)
        if not mantissa then return 0 end
        local exponent = 0
        if suffix and suffix ~= "" then
            local clean = suffix:lower()
            exponent = SUFFIXES[clean] or 0
        end
        return mantissa * (10 ^ exponent)
    end

    local function getCurrentRebirths()
        local playerGui = lplr:FindFirstChild('PlayerGui')
        if not playerGui then return 0 end
        local screen = playerGui:FindFirstChild('Rebirth')
        if not screen then return 0 end
        local investorsMenu = screen:FindFirstChild('InvestorsMenu')
        if not investorsMenu then return 0 end
        local body = investorsMenu:FindFirstChild('Body')
        if not body then return 0 end
        local amountFrame = body:FindFirstChild('Amount')
        if not amountFrame then return 0 end
        local quantity = amountFrame:FindFirstChild('Quantity')
        if not quantity or not quantity:IsA('TextLabel') then return 0 end
        return parseSuffixNumber(quantity.Text)
    end

    local function getPotentialRebirths()
        local playerGui = lplr:FindFirstChild('PlayerGui')
        if not playerGui then return 0 end
        local screen = playerGui:FindFirstChild('Rebirth')
        if not screen then return 0 end
        local investorsMenu = screen:FindFirstChild('InvestorsMenu')
        if not investorsMenu then return 0 end
        local body = investorsMenu:FindFirstChild('Body')
        if not body then return 0 end
        local potentialFrame = body:FindFirstChild('Potential')
        if not potentialFrame then return 0 end
        local quantity = potentialFrame:FindFirstChild('Quantity')
        if not quantity or not quantity:IsA('TextLabel') then return 0 end
        return parseSuffixNumber(quantity.Text)
    end

    AutoRebirth = vape.Categories.Blatant:CreateModule({
        Name = 'AutoRebirth',
        Tooltip = 'auto rebirths when potential is more than current',
        Function = function(callback)
            if callback then
                AutoRebirth:Clean(task.spawn(function()
                    while AutoRebirth.Enabled do
                        if not rebirthCooldown then
                            local myTycoon = findMyTycoon()
                            if myTycoon then
                                local remotes = myTycoon:FindFirstChild('Remotes')
                                if remotes then
                                    local rebirthRemote = remotes:FindFirstChild('Rebirth')
                                    if rebirthRemote and rebirthRemote:IsA('RemoteFunction') then
                                        local current = getCurrentRebirths()
                                        local potential = getPotentialRebirths()
                                        if potential > current then
                                            rebirthCooldown = true
                                            local success = pcall(function() rebirthRemote:InvokeServer() end)
                                            if success then
                                                task.wait(5)
                                                myTycoon = nil
                                            end
                                            task.wait(1)
                                            rebirthCooldown = false
                                        end
                                    end
                                end
                            end
                        end
                        task.wait(2)
                    end
                end))
            end
        end
    })
end)

run(function()
    local AutoEvolve
    local evolveCooldown = false
    local onlyAboveOriginal = false
    local originalEvolves = 0

    local function getEvolves()
        local ls = lplr:FindFirstChild('leaderstats')
        if not ls then return 0 end
        for _, v in pairs(ls:GetChildren()) do
            if v:IsA('NumberValue') or v:IsA('IntValue') then
                local name = v.Name:lower()
                if name:find('evolve') or name:find('evo') then
                    return v.Value
                end
            end
        end
        return 0
    end

    AutoEvolve = vape.Categories.Blatant:CreateModule({
        Name = 'AutoEvolve',
        Tooltip = 'auto evolves when possible',
        Function = function(callback)
            if callback then
                originalEvolves = getEvolves()
                AutoEvolve:Clean(task.spawn(function()
                    while AutoEvolve.Enabled do
                        if not evolveCooldown then
                            local myTycoon = findMyTycoon()
                            if myTycoon then
                                local remotes = myTycoon:FindFirstChild('Remotes')
                                if remotes then
                                    local evolveRemote = remotes:FindFirstChild('Evolve')
                                    if evolveRemote and evolveRemote:IsA('RemoteFunction') then
                                        local currentEvolves = getEvolves()
                                        local shouldEvolve = true
                                        if onlyAboveOriginal then
                                            shouldEvolve = currentEvolves > originalEvolves
                                        end
                                        if shouldEvolve then
                                            evolveCooldown = true
                                            local success = pcall(function() evolveRemote:InvokeServer() end)
                                            if success then
                                                originalEvolves = getEvolves()
                                            end
                                            task.wait(1)
                                            evolveCooldown = false
                                        end
                                    end
                                end
                            end
                        end
                        task.wait(2)
                    end
                end))
            end
        end
    })

    AutoEvolve:CreateToggle({
        Name = 'Only if above original',
        Default = false,
        Function = function(val)
            onlyAboveOriginal = val
            if val then originalEvolves = getEvolves() end
        end
    })
end)

run(function()
    local AutoPowerLevel
    local powerDelay = 1
    local selectedPower = 'UpgradeStack'
    local POWER_NAMES = { 'UpgradeStack', 'BuyNext', 'Manage', 'WalkSpeed', 'ClickFruitValue' }

    AutoPowerLevel = vape.Categories.Blatant:CreateModule({
        Name = 'AutoPowerLevel',
        Tooltip = 'auto upgrades the selected power level',
        Function = function(callback)
            if callback then
                AutoPowerLevel:Clean(task.spawn(function()
                    while AutoPowerLevel.Enabled do
                        local myTycoon = findMyTycoon()
                        if myTycoon then
                            local remotes = myTycoon:FindFirstChild('Remotes')
                            if remotes then
                                local powerRemote = remotes:FindFirstChild('UpgradePowerLevel')
                                if powerRemote and powerRemote:IsA('RemoteFunction') then
                                    pcall(function() powerRemote:InvokeServer(selectedPower) end)
                                end
                            end
                        end
                        task.wait(powerDelay)
                    end
                end))
            end
        end
    })

    AutoPowerLevel:CreateDropdown({
        Name = 'Power to Upgrade',
        List = POWER_NAMES,
        Default = 'UpgradeStack',
        Function = function(val) selectedPower = val end
    })

    AutoPowerLevel:CreateSlider({
        Name = 'Upgrade Delay',
        Min = 0.1,
        Max = 5,
        Default = 1,
        Function = function(val) powerDelay = val end,
        Decimal = 10
    })
end)

run(function()
    local AutoAscend
    local ascendDelay = 8

    AutoAscend = vape.Categories.Blatant:CreateModule({
        Name = 'AutoAscend',
        Tooltip = 'auto ascends when possible',
        Function = function(callback)
            if callback then
                AutoAscend:Clean(task.spawn(function()
                    while AutoAscend.Enabled do
                        local myTycoon = findMyTycoon()
                        if myTycoon then
                            local remotes = myTycoon:FindFirstChild('Remotes')
                            if remotes then
                                local ascendRemote = remotes:FindFirstChild('Ascend')
                                if ascendRemote and ascendRemote:IsA('RemoteFunction') then
                                    pcall(function() ascendRemote:InvokeServer() end)
                                end
                            end
                        end
                        task.wait(ascendDelay)
                    end
                end))
            end
        end
    })

    AutoAscend:CreateSlider({
        Name = 'Ascend Delay',
        Min = 1,
        Max = 30,
        Default = 8,
        Function = function(val) ascendDelay = val end,
    })
end)

run(function()
    local AutoTimeCash

    AutoTimeCash = vape.Categories.Blatant:CreateModule({
        Name = 'AutoTimeCash',
        Tooltip = 'automatically uses time cash boost when available',
        Function = function(callback)
            if callback then
                AutoTimeCash:Clean(task.spawn(function()
                    while AutoTimeCash.Enabled do
                        local myTycoon = findMyTycoon()
                        if myTycoon then
                            local remotes = myTycoon:FindFirstChild('Remotes')
                            if remotes then
                                local useTimeCash = remotes:FindFirstChild('UseTimeCash')
                                if useTimeCash then
                                    if useTimeCash:IsA('RemoteFunction') then
                                        pcall(function() useTimeCash:InvokeServer() end)
                                    elseif useTimeCash:IsA('RemoteEvent') then
                                        pcall(function() useTimeCash:FireServer() end)
                                    end
                                end
                            end
                        end
                        task.wait(10)
                    end
                end))
            end
        end
    })
end)

run(function()
    local AutoCashVine

    local function getVinePart(cvModel, cvFolder)
        for _, part in pairs(cvModel:GetDescendants()) do
            if part:IsA("BasePart") then
                return part
            end
        end
        for _, part in pairs(cvFolder:GetDescendants()) do
            if part:IsA("BasePart") then
                return part
            end
        end
        return nil
    end

    local function getVineRemote(cvModel)
        local remote = cvModel:FindFirstChild("Use")
        if remote and (remote:IsA("RemoteFunction") or remote:IsA("RemoteEvent")) then
            return remote
        end
        for _, child in pairs(cvModel:GetDescendants()) do
            if child:IsA("RemoteFunction") or child:IsA("RemoteEvent") then
                return child
            end
        end
        return nil
    end

    local function teleportTo(pos)
        local hrp = lplr.Character and lplr.Character:FindFirstChild('HumanoidRootPart')
        if not hrp or not pos then return end
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    end

    AutoCashVine = vape.Categories.Blatant:CreateModule({
        Name = 'AutoCashVine',
        Tooltip = 'teleports to the sewer cash vine and collects free cash',
        Function = function(callback)
            if callback then
                AutoCashVine:Clean(task.spawn(function()
                    while AutoCashVine.Enabled do
                        local map = workspace:FindFirstChild('Map')
                        if map then
                            local sewer = map:FindFirstChild('Sewer')
                            if sewer then
                                local cvFolder = sewer:FindFirstChild('CashVine')
                                if cvFolder then
                                    local cvModel = cvFolder:FindFirstChild('CashVine')
                                    if cvModel then
                                        local targetPart = getVinePart(cvModel, cvFolder)
                                        local remote = getVineRemote(cvModel)
                                        if targetPart and remote then
                                            teleportTo(targetPart.Position)
                                            task.wait(0.2)
                                            if remote:IsA("RemoteFunction") then
                                                pcall(function() remote:InvokeServer() end)
                                            elseif remote:IsA("RemoteEvent") then
                                                pcall(function() remote:FireServer() end)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                        task.wait(60)
                    end
                end))
            end
        end
    })
end)

