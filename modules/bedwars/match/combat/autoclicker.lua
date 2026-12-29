local ctx = ...
local inputService = ctx.inputService
local isMobile = ctx.isMobile
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape
if isMobile then
	local AutoClicker
	local CPS
	local BlockCPS = {}
	local PlaceBlocksToggle
	local Thread

	local function getSafeCPS()
		if
			store.hand
			and store.hand.toolType == 'block'
			and PlaceBlocksToggle
			and PlaceBlocksToggle.Enabled
			and BlockCPS
			and BlockCPS.GetRandomValue
		then
			return BlockCPS
		end
		if CPS and CPS.GetRandomValue then
			return CPS
		end
		return nil
	end

	local function AutoClick()
		if Thread then
			task.cancel(Thread)
			Thread = nil
		end

		local initialCPS = getSafeCPS()
		if not initialCPS then
			return
		end

		Thread = task.delay(1 / initialCPS.GetRandomValue(), function()
			local function step()
				if not ctx.bedwars.AppController:isLayerOpen(ctx.bedwars.UILayers.MAIN) then
					local blockPlacer = ctx.bedwars.BlockPlacementController and ctx.bedwars.BlockPlacementController.blockPlacer
					local toolType = store.hand and store.hand.toolType

					if toolType == 'block' and PlaceBlocksToggle and PlaceBlocksToggle.Enabled and blockPlacer then
						task.spawn(function()
							blockPlacer:autoBridge(
								workspace:GetServerTimeNow() - ctx.bedwars.KnockbackController:getLastKnockbackTime() >= 0.2
							)
						end)
					elseif toolType == 'sword' then
						ctx.bedwars.SwordController:swingSwordAtMouse(0.39)
					end
				end

				local currentCPS = getSafeCPS()
				if not currentCPS then
					task.wait(0.1)
				else
					task.wait(1 / currentCPS.GetRandomValue())
				end
			end
			repeat
				local ok, err = pcall(step)
				if not ok then
					ctx.core.diagnostics:report('module', 'AutoClicker', tostring(err))
					task.wait(1)
				end
			until not AutoClicker.Enabled
		end)
	end

	local function StopClick()
		if Thread then
			task.cancel(Thread)
			Thread = nil
		end
	end

	AutoClicker = vape.Categories.Combat:CreateModule({
		Name = 'AutoClicker',
		Function = function(callback)
			if callback then
				AutoClicker:Clean(inputService.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						AutoClick()
					end
				end))

				AutoClicker:Clean(inputService.InputEnded:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 then
						StopClick()
					end
				end))

				for _, v in { '2', '5' } do
					pcall(function()
						AutoClicker:Clean(lplr.PlayerGui.MobileUI[v].MouseButton1Down:Connect(AutoClick))
						AutoClicker:Clean(lplr.PlayerGui.MobileUI[v].MouseButton1Up:Connect(StopClick))
					end)
				end
			else
				StopClick()
			end
		end,
		Tooltip = 'clicks for you',
	})

	CPS = AutoClicker:CreateTwoSlider({
		Name = 'CPS',
		Min = 1,
		Max = 9,
		DefaultMin = 7,
		DefaultMax = 7,
	})

	PlaceBlocksToggle = AutoClicker:CreateToggle({
		Name = 'Place Blocks',
		Default = true,
		Function = function(callback)
			if BlockCPS.Object then
				BlockCPS.Object.Visible = callback
			end
		end,
	})

	BlockCPS = AutoClicker:CreateTwoSlider({
		Name = 'Block CPS',
		Min = 1,
		Max = 20,
		DefaultMin = 12,
		DefaultMax = 12,
		Darker = true,
	})

	task.defer(function()
		if BlockCPS and BlockCPS.Object then
			BlockCPS.Object.Visible = PlaceBlocksToggle and PlaceBlocksToggle.Enabled
		end
	end)
else
	local AutoClicker
	local CPS
	local BlockCPS = {}
	local SwordCPS = {}
	local PlaceBlocksToggle
	local SwingSwordToggle
	local Thread

	local task_wait = task.wait
	local task_spawn = task.spawn
	local padType
	local padStarted = false
	local function isHeld()
		return inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			or (padType ~= nil and inputService:IsGamepadButtonDown(padType, Enum.KeyCode.ButtonR2))
	end
	local workspace_GetServerTimeNow = function()
		return workspace:GetServerTimeNow()
	end

	local function getSafeCPS()
		local toolType = store.hand and store.hand.toolType or nil
		if toolType == 'block' and PlaceBlocksToggle and PlaceBlocksToggle.Enabled and BlockCPS and BlockCPS.GetRandomValue then
			return BlockCPS
		elseif toolType == 'sword' and SwingSwordToggle and SwingSwordToggle.Enabled and SwordCPS and SwordCPS.GetRandomValue then
			return SwordCPS
		elseif CPS and CPS.GetRandomValue then
			return CPS
		end
		return nil
	end

	local function AutoClickskid()
		if Thread then
			task.cancel(Thread)
		end
		Thread = task_spawn(function()
			repeat
				if not ctx.bedwars.AppController:isLayerOpen(ctx.bedwars.UILayers.MAIN) then
					local toolType = store.hand and store.hand.toolType
					if PlaceBlocksToggle.Enabled and toolType == 'block' then
						local blockPlacer = ctx.bedwars.BlockPlacementController and ctx.bedwars.BlockPlacementController.blockPlacer
						if blockPlacer then
							if (workspace_GetServerTimeNow() - ctx.bedwars.BlockCpsController.lastPlaceTimestamp) >= ((1 / 12) * 0.5) then
								local mouseinfo = blockPlacer.clientManager:getBlockSelector():getMouseInfo(0)
								if mouseinfo and mouseinfo.placementPosition == mouseinfo.placementPosition then
									task_spawn(blockPlacer.placeBlock, blockPlacer, mouseinfo.placementPosition)
								end
							end
						end
					elseif SwingSwordToggle.Enabled and toolType == 'sword' then
						local previousSwing = ctx.bedwars.SwordController.lastSwing
						ctx.bedwars.SwordController:swingSwordAtMouse(0.39)
						local currentSwing = ctx.bedwars.SwordController.lastSwing
						if store.kaSwingOnly and type(currentSwing) == 'number' and currentSwing ~= previousSwing then
							store.kaAutoSwingSerial = (store.kaAutoSwingSerial or 0) + 1
							store.kaAutoSwingAt = tick()
						end
					end
				end

				local currentCPS = getSafeCPS()
				task_wait(1 / (currentCPS and currentCPS.GetRandomValue() or 7))
			until not AutoClicker.Enabled or (padStarted and not isHeld())
		end)
	end

	local function StopAutoClick()
		if Thread then
			task.cancel(Thread)
			Thread = nil
		end
	end

	local MIN_HOLD_TIME = 0.12
	local ActivationScheduled = nil

	AutoClicker = vape.Categories.Combat:CreateModule({
		Name = 'AutoClicker',
		Function = function(callback)
			if callback then
				AutoClicker:Clean(inputService.InputBegan:Connect(function(input)
					local pad = input.KeyCode == Enum.KeyCode.ButtonR2
					if input.UserInputType == Enum.UserInputType.MouseButton1 or pad then
						if pad then
							padType = input.UserInputType
						end
						if ActivationScheduled then
							task.cancel(ActivationScheduled)
						end
						ActivationScheduled = task.delay(MIN_HOLD_TIME, function()
							ActivationScheduled = nil
							if isHeld() then
								padStarted = not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
								AutoClickskid()
							end
						end)
					end
				end))
				AutoClicker:Clean(inputService.InputEnded:Connect(function(input)
					local pad = input.KeyCode == Enum.KeyCode.ButtonR2
					if input.UserInputType == Enum.UserInputType.MouseButton1 or pad then
						if pad and inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
							return
						end
						if ActivationScheduled then
							task.cancel(ActivationScheduled)
							ActivationScheduled = nil
						end
						if Thread then
							task.cancel(Thread)
							Thread = nil
						end
					end
				end))
			else
				StopAutoClick()
			end
		end,
		Tooltip = 'clicks for you',
	})

	PlaceBlocksToggle = AutoClicker:CreateToggle({
		Name = 'Place Blocks',
		Default = false,
		Function = function(callback)
			task.defer(function()
				if BlockCPS and BlockCPS.Object then
					BlockCPS.Object.Visible = callback
				end
			end)
		end,
	})

	BlockCPS = AutoClicker:CreateTwoSlider({
		Name = 'Block CPS',
		Min = 1,
		Max = 20,
		DefaultMin = 12,
		DefaultMax = 12,
		Darker = true,
	})

	SwingSwordToggle = AutoClicker:CreateToggle({
		Name = 'Swing Sword',
		Default = false,
		Function = function(callback)
			if SwordCPS.Object then
				SwordCPS.Object.Visible = callback
			end
		end,
	})

	SwordCPS = AutoClicker:CreateTwoSlider({
		Name = 'Sword CPS',
		Min = 1,
		Max = 9,
		DefaultMin = 7,
		DefaultMax = 7,
		Darker = true,
	})

	task.defer(function()
		if BlockCPS and BlockCPS.Object then
			BlockCPS.Object.Visible = PlaceBlocksToggle and PlaceBlocksToggle.Enabled
		end
		if SwordCPS and SwordCPS.Object then
			SwordCPS.Object.Visible = SwingSwordToggle and SwingSwordToggle.Enabled
		end
	end)
end
