local ctx = ...
local loopId = 0
local collection = ctx.collection
local entitylib = ctx.entitylib
local guiService = ctx.guiService
local lplr = ctx.lplr
local playersService = ctx.playersService
local replicatedStorage = ctx.replicatedStorage
local store = ctx.store
local vape = ctx.vape
local AutoBank
local UIToggle
local GUICheck
local UI
local Chests
local Items = {}
local BankToggles = {
	iron = nil,
	diamond = nil,
	emerald = nil,
}
local cachedChest
local lastChestCheck = 0
local function getPersonalChest()
	local gui = lplr:FindFirstChildOfClass('PlayerGui')
	local priv = gui and gui:FindFirstChild('PrivateInventory')
	local folder = priv and priv:FindFirstChild(lplr.Name .. '_personal')
	if folder then
		return folder
	end
	local inv = replicatedStorage:FindFirstChild('Inventories')
	return inv and inv:FindFirstChild(lplr.Name .. '_personal')
end
local lastHotbarUpdate = 0
local Spectators
local TeamCheck
local BankOnLeave
local lastBaseDist
local baseChestCache = nil
local baseChestCheck = 0

local function getSpectator()
	local myTeam = lplr:GetAttribute('Team')
	for _, plr in playersService:GetPlayers() do
		if plr ~= lplr and (plr:GetAttribute('Spectator') or (plr.Team and plr.Team.Name == 'Spectators')) then
			if not myTeam or plr:GetAttribute('Team') ~= myTeam then
				return plr
			end
		end
	end
	return nil
end

local function getBaseChest()
	if baseChestCache and baseChestCache.Parent and tick() - baseChestCheck < 2 then
		return baseChestCache
	end
	baseChestCheck = tick()
	baseChestCache = nil
	local root = entitylib.isAlive and entitylib.character.RootPart
	local best
	local bestDist
	local myTeam = lplr:GetAttribute('Team')
	for _, chest in pairs(Chests or {}) do
		local personal = chest.Parent and (chest.Name == 'personal_chest' or chest.Name == 'og_personal_chest')
		local team = personal and store.getChestTeam(chest)
		if personal and (team == nil or myTeam == nil or team == tostring(myTeam)) then
			local dist = root and (chest.Position - root.Position).Magnitude or 0
			if not bestDist or dist < bestDist then
				best, bestDist = chest, dist
			end
		end
	end
	baseChestCache = best
	return best
end

local lastWithdraw = 0
local function getOwnShop()
	local root = entitylib.isAlive and entitylib.character.RootPart
	if not root then
		return nil
	end
	local myTeam = lplr:GetAttribute('Team')
	local best
	local bestDist
	for _, v in store.shop do
		local keeper = v.RootPart
		if keeper and keeper.Parent and (v.Shop or v.Upgrades) then
			local team = keeper:GetAttribute('TeamId') or store.getChestTeam(keeper)
			if team == nil or myTeam == nil or tostring(team) == tostring(myTeam) then
				local pos = keeper:IsA('BasePart') and keeper.Position or keeper:GetPivot().Position
				local dist = (pos - root.Position).Magnitude
				if not bestDist or dist < bestDist then
					best, bestDist = pos, dist
				end
			end
		end
	end
	return best
end

local bankSeq = 0
local preconditionFn
local function getPreconditionFn()
	if preconditionFn == nil then
		preconditionFn = false
		pcall(function()
			preconditionFn = require(replicatedStorage.TS.inventory['inventory-slot-preconditions']).getInventorySlotPreconditions
		end)
	end
	return preconditionFn or nil
end

local function getSnapshot(folder)
	local ok, success, snap = pcall(function()
		return ctx.bedwars.Client:GetNamespace('Inventory'):Get('GetSlotState'):CallServerAsync(folder):timeout(2):await()
	end)
	if ok and success and type(snap) == 'table' then
		return snap
	end
	return nil
end

local draggingController

local function getDraggingController()
	if draggingController and type(draggingController.sendTransaction) == 'function' then
		return draggingController
	end

	local ok, controller = pcall(function()
		local framework = require(replicatedStorage['rbxts_include']['node_modules']['@flamework'].core.out).Flamework
		return framework.resolveDependency('client/controllers/global/inventory/inventory-dragging-controller@InventoryDraggingController')
	end)

	if ok and controller and type(controller.sendTransaction) == 'function' then
		draggingController = controller
	end

	return draggingController
end

local function transact(folder, snapshot, request)
	if not folder or not snapshot then
		return false
	end

	local controller = getDraggingController()
	if controller then
		local previousChest = controller.openedChest
		local changedChest = previousChest ~= folder

		if changedChest then
			local opened = pcall(controller.setOpenedChest, controller, folder)
			if not opened then
				return false, nil
			end
		end

		local ok, fulfilled, accepted = pcall(function()
			return controller:sendTransaction(request, folder):timeout(2):await()
		end)

		if changedChest then
			pcall(controller.setOpenedChest, controller, previousChest)
		end

		local state = getSnapshot(folder)
		if ok and fulfilled and accepted == true then
			return true, state
		end

		return false, state
	end

	bankSeq += 1
	local transaction = {}
	for k, v in request do
		transaction[k] = v
	end

	transaction.chestFolder = folder
	transaction.expectedPlayerRevision = snapshot.player and snapshot.player.revision
	transaction.expectedChestRevision = snapshot.chest and snapshot.chest.revision
	transaction.seq = bankSeq

	local precon = getPreconditionFn()
	if precon then
		local ok, state = pcall(precon, request, snapshot)
		if ok then
			transaction.expectedState = state
		end
	end

	local ok, fulfilled, result = pcall(function()
		return ctx.bedwars.Client:GetNamespace('Inventory'):Get('TransactSlots'):CallServerAsync(transaction):timeout(2):await()
	end)

	if ok and fulfilled and type(result) == 'table' then
		return result.ok == true, result.state
	end

	return false, nil
end

local function findSlot(snapshot, container, itemType)
	if not snapshot then
		return nil
	end
	local side = container == 'chest' and snapshot.chest or snapshot.player
	local slots = side and side.slots
	if not slots then
		return nil
	end
	for _, slot in slots do
		if slot.container == container and (not itemType or slot.itemType == itemType) then
			return slot
		end
	end
	return nil
end

local function withdrawBank()
	if not cachedChest or tick() - lastWithdraw < 0.5 then
		return
	end
	lastWithdraw = tick()
	pcall(function()
		ctx.bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(cachedChest)
	end)
	local snapshot = getSnapshot(cachedChest)
	for itemType, toggle in BankToggles do
		if toggle and toggle.Enabled then
			if not snapshot then
				snapshot = getSnapshot(cachedChest)
			end
			local slot = snapshot and findSlot(snapshot, 'chest', itemType)
			if slot then
				local ok, newState = transact(cachedChest, snapshot, {
					operation = 'quick_move',
					slot = { index = slot.index, container = 'chest' },
				})
				snapshot = (ok and newState) or nil
			end
		end
	end
end

local function addItem(itemType, shop)
	local item = Instance.new('ImageLabel')
	item.Image = ctx.bedwars.getIcon({ itemType = itemType }, true)
	item.Size = UDim2.fromOffset(32, 32)
	item.Name = itemType
	item.BackgroundTransparency = 1
	item.LayoutOrder = #UI:GetChildren()
	item.Parent = UI
	local itemtext = Instance.new('TextLabel')
	itemtext.Name = 'Amount'
	itemtext.Size = UDim2.fromScale(1, 1)
	itemtext.BackgroundTransparency = 1
	itemtext.Text = ''
	itemtext.TextColor3 = Color3.new(1, 1, 1)
	itemtext.TextSize = 16
	itemtext.TextStrokeTransparency = 0.3
	itemtext.Font = Enum.Font.Arial
	itemtext.Parent = item
	Items[itemType] = { Object = itemtext, Type = shop }
end

local function refreshBank(echest)
	for i, v in pairs(Items) do
		local item = echest:FindFirstChild(i)
		v.Object.Text = item and item:GetAttribute('Amount') or ''
	end
end

local function nearChest(teamOnly)
	if not entitylib.isAlive then
		return false
	end

	local pos = entitylib.character.RootPart.Position
	local maxDistanceSq = 22 * 22

	for _, chest in pairs(Chests) do
		if chest.Parent then
			store.getChestTeam(chest)
			local offset = chest.Position - pos
			local distanceSq = offset.X * offset.X + offset.Y * offset.Y + offset.Z * offset.Z
			if distanceSq < maxDistanceSq and (not teamOnly or store.isMyTeamChest(chest)) then
				return true
			end
		end
	end

	return false
end

local lastDeposit = 0

local function handleState()
	local now = tick()
	if now - lastDeposit < 0.4 then
		return
	end

	if not cachedChest or not cachedChest.Parent or now - lastChestCheck > 1 then
		cachedChest = getPersonalChest()
		lastChestCheck = now
	end

	local chest = cachedChest
	if not chest then
		return
	end
	if not nearChest(TeamCheck and TeamCheck.Enabled) and not GUICheck.Enabled then
		return
	end

	lastDeposit = now

	pcall(function()
		ctx.bedwars.Client:GetNamespace('Inventory'):Get('SetObservedChest'):SendToServer(chest)
	end)

	local snapshot = getSnapshot(chest)
	if not snapshot or not snapshot.player then
		return
	end

	local moved = false

	for itemType, toggle in BankToggles do
		if toggle and toggle.Enabled then
			local slot = findSlot(snapshot, 'hotbar', itemType) or findSlot(snapshot, 'inventory', itemType)

			if slot and (tonumber(slot.amount) or 1) > 0 then
				local ok, newState = transact(chest, snapshot, {
					operation = 'quick_move',
					slot = { index = slot.index, container = slot.container },
				})

				if ok then
					moved = true
				end
				snapshot = newState or getSnapshot(chest)
				if not snapshot then
					break
				end
			end
		end
	end

	if moved and UIToggle.Enabled and UI then
		task.defer(function()
			if cachedChest == chest and chest.Parent then
				refreshBank(chest)
			end
		end)
	end
end

AutoBank = vape.Categories.Inventory:CreateModule({
	Name = 'AutoBank',
	Function = function(callback)
		loopId += 1
		local myLoop = loopId
		if callback then
			Chests = collection('chest', AutoBank)
			cachedChest = nil
			lastChestCheck = 0
			lastHotbarUpdate = 0
			UI = Instance.new('Frame')
			UI.Size = UDim2.new(1, 0, 0, 44)
			UI.Position = UDim2.fromOffset(0, -256)
			UI.BackgroundTransparency = 1
			UI.Visible = UIToggle.Enabled
			UI.Parent = vape.gui
			AutoBank:Clean(UI)

			local Sort = Instance.new('UIListLayout')
			Sort.FillDirection = Enum.FillDirection.Horizontal
			Sort.HorizontalAlignment = Enum.HorizontalAlignment.Center
			Sort.SortOrder = Enum.SortOrder.LayoutOrder
			Sort.Parent = UI

			addItem('iron', true)
			addItem('diamond', false)
			addItem('emerald', true)
			addItem('serpents_touch_potion', false)
			addItem('jump_potion', false)
			addItem('mini_shield', false)

			local cachedHotbar
			local guiInset = guiService:GetGuiInset().Y

			local function step()
				local currentTime = tick()

				if (currentTime - lastHotbarUpdate) > 0.5 then
					local playerGui = lplr.PlayerGui
					if playerGui then
						local hotbar = playerGui:FindFirstChild('hotbar')
						if hotbar then
							local container = hotbar['1']:FindFirstChild('HotbarHealthbarContainer')
							if container then
								cachedHotbar = container
								UI.Position = UDim2.fromOffset(0, (container.AbsolutePosition.Y + guiInset) - 40)
								lastHotbarUpdate = currentTime
							end
						end
					end
				end

				if not cachedChest or not cachedChest.Parent or (currentTime - lastChestCheck) > 1 then
					cachedChest = getPersonalChest()
					lastChestCheck = currentTime
				end
				if UIToggle.Enabled and UI and cachedChest then
					refreshBank(cachedChest)
				end

				local spectated = Spectators.Enabled and getSpectator()

				if BankOnLeave.Enabled then
					local shop = getOwnShop()
					local root = entitylib.isAlive and entitylib.character.RootPart
					if shop and root and cachedChest and not spectated then
						local offset = root.Position - shop
						local dist = offset.Magnitude
						local flat = Vector3.new(offset.X, 0, offset.Z)
						local vel = root.AssemblyLinearVelocity
						local outward = flat.Magnitude > 0.5 and Vector3.new(vel.X, 0, vel.Z):Dot(flat.Unit) or 0
						if dist <= 40 then
							if outward > 4 and dist >= 12 then
								handleState()
							elseif
								outward <= 1
								and dist <= 30
								and not entitylib.EntityPosition({ Origin = shop, Range = 40, Part = 'RootPart', Players = true })
							then
								withdrawBank()
							end
						end
					end
				else
					local shouldBank = false

					if GUICheck.Enabled then
						shouldBank = ctx.bedwars.AppController:isAppOpen('ChestApp')
							or ctx.bedwars.AppController:isAppOpen('BedwarsAppIds.CHEST_INVENTORY')
					else
						shouldBank = nearChest()
					end

					if shouldBank and not spectated and (not (TeamCheck and TeamCheck.Enabled) or nearChest(true)) then
						handleState()
					end
				end

				task.wait(0.1)
			end
			repeat
				local ok, err = pcall(step)
				if not ok then
					ctx.core.diagnostics:report('module', 'AutoBank', tostring(err))
					task.wait(1)
				end
			until not AutoBank.Enabled or myLoop ~= loopId
		else
			table.clear(Items)
			cachedChest = nil
		end
	end,
	Tooltip = 'automatically puts resources in pchest',
})

UIToggle = AutoBank:CreateToggle({
	Name = 'UI',
	Function = function(callback)
		if AutoBank.Enabled and UI then
			UI.Visible = callback
		end
	end,
	Default = true,
})

GUICheck = AutoBank:CreateToggle({
	Name = 'GUI Check',
})

BankToggles.iron = AutoBank:CreateToggle({
	Name = 'Bank Iron',
	Default = true,
})

BankToggles.diamond = AutoBank:CreateToggle({
	Name = 'Bank Diamond',
	Default = true,
})

BankToggles.emerald = AutoBank:CreateToggle({
	Name = 'Bank Emerald',
	Default = true,
})

BankToggles.serpents_touch_potion = AutoBank:CreateToggle({
	Name = 'Bank Serpent Potion',
	Default = false,
})

BankToggles.jump_potion = AutoBank:CreateToggle({
	Name = 'Bank Jump Potion',
	Default = false,
})

BankToggles.mini_shield = AutoBank:CreateToggle({
	Name = 'Bank Shield Potion',
	Default = false,
})

TeamCheck = AutoBank:CreateToggle({
	Name = 'Team Check',
	Default = false,
	Tooltip = 'only banks at ur own base',
})
Spectators = AutoBank:CreateToggle({
	Name = 'Spectator Check',
	Tooltip = 'wont bank or take stuff out while an enemy is spectating',
})
BankOnLeave = AutoBank:CreateToggle({
	Name = 'Bank On Leave',
	Tooltip = 'keeps ur loot on u at base, banks it right before u leave the bank range and takes it back out when u come home',
	Function = function()
		lastBaseDist = nil
	end,
})
