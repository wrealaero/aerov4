local ctx = ...
local blockhealthbar = ctx.blockhealthbar
local calculatePath = ctx.calculatePath
local entitylib = ctx.entitylib
local getBlockHealth = ctx.getBlockHealth
local getBreakType = ctx.getBreakType
local getItem = ctx.getItem
local getPlacedBlock = ctx.getPlacedBlock
local hotbarSwitch = ctx.hotbarSwitch
local lplr = ctx.lplr
local store = ctx.store

ctx.bedwars.placeBlock = function(pos, item)
	if store.blockPlacer and getItem(item) then
		store.blockPlacer.blockType = item
		local ok, result = pcall(function()
			return store.blockPlacer:placeBlock(ctx.bedwars.BlockController:getBlockPosition(pos))
		end)
		if ok then
			return result
		end
	end
end

local function playBreakAnimation()
	local animation
	pcall(function()
		animation = ctx.bedwars.AnimationUtil:playAnimation(lplr, ctx.bedwars.BlockController:getAnimationController():getAssetId(1))
	end)
	pcall(function()
		ctx.bedwars.ViewmodelController:playAnimation(15)
	end)
	task.wait(0.3)
	if animation then
		pcall(function()
			animation:Stop()
			animation:Destroy()
		end)
	end
end

ctx.bedwars.breakBlock = function(block, effects, anim, customHealthbar, visualise, angle, anchor, weight, blockFilter, lockedTarget)
	if lplr:GetAttribute('DenyBlockBreak') or not entitylib.isAlive then
		return
	end
	local handler = ctx.bedwars.BlockController:getHandlerRegistry():getHandler(block.Name)
	local cost = math.huge
	local pos = nil
	local target = nil
	local mag = 9e9
	local path = nil
	local playerPos = entitylib.character.RootPart.Position

	for _, v in (handler and handler:getContainedPositions(block) or { block.Position / 3 }) do
		local worldTarget = v * 3
		if lockedTarget and (worldTarget - lockedTarget).Magnitude > 0.1 then
			continue
		end
		local dpos, dcost, dpath = calculatePath(block, worldTarget, angle or 360, anchor, weight, blockFilter)
		local dmag = dpos and (playerPos - dpos).Magnitude or 9e9
		if dpos and (dcost < cost or (dcost == cost and dmag < mag)) then
			cost, pos, target, path, mag = dcost, dpos, worldTarget, dpath, dmag
		end
	end

	if not pos then
		return
	end
	if (entitylib.character.RootPart.Position - pos).Magnitude > 30 then
		return
	end
	local dblock, dpos = getPlacedBlock(pos)
	if not dblock and target then
		dblock, dpos = getPlacedBlock(target)
	end
	if not dblock then
		dblock, dpos = block, ctx.bedwars.BlockController:getBlockPosition(block.Position)
	end
	if not dblock or not dpos then
		return
	end

	if blockFilter then
		local ok, allowed = pcall(blockFilter, dblock)
		if not ok or not allowed then
			return
		end
	end

	local hitType = store.hand and store.hand.tool and store.hand.tool.Name
	if (workspace:GetServerTimeNow() - (ctx.bedwars.SwordController.lastAttack or 0)) > 0.4 then
		local breaktype = getBreakType(dblock)
		local tool = breaktype and store.tools[breaktype]
		local handMeta = hitType and ctx.bedwars.ItemMeta[hitType]
		if tool and visualise and handMeta and handMeta.breakBlock then
			local hotbar = store.inventory and store.inventory.hotbar or {}
			for i, v in hotbar do
				if v.item and v.item.itemType == tool.itemType then
					hotbarSwitch(i - 1)
					hitType = tool.itemType
					break
				end
			end
		end
	end

	if blockhealthbar.blockHealth == -1 or dpos ~= blockhealthbar.breakingBlockPosition then
		blockhealthbar.blockHealth = getBlockHealth(dblock, dpos) or 0
		blockhealthbar.breakingBlockPosition = dpos
	end

	if anim and (tick() - (store.lastBreakerAnimation or 0)) >= 0.18 then
		store.lastBreakerAnimation = tick()
		task.spawn(playBreakAnimation)
	end

	ctx.bedwars.ClientDamageBlock
		:Get('DamageBlock')
		:CallServerAsync({
			blockRef = { blockPosition = dpos },
			hitPosition = pos,
			hitNormal = Vector3.FromNormalId(Enum.NormalId.Top),
		})
		:andThen(function(result)
			if result == 'cancelled' or not effects then
				return
			end
			local hmeta = hitType and ctx.bedwars.ItemMeta[hitType]
			local btype = getBreakType(dblock)
			local hitdmg = (hmeta and hmeta.breakBlock and btype and hmeta.breakBlock[btype]) or 2
			local predicted = math.max(blockhealthbar.blockHealth - hitdmg, 1)
			local nowHealth = result == 'destroyed' and 0 or math.min(getBlockHealth(dblock, dpos) or predicted, predicted)
			local blockdmg = math.max(blockhealthbar.blockHealth - nowHealth, 0)
			local dmeta = ctx.bedwars.ItemMeta[dblock.Name]
			local maxHealth = dblock:GetAttribute('MaxHealth')
				or (dmeta and dmeta.block and dmeta.block.health)
				or math.max(blockhealthbar.blockHealth, 1)
			pcall(
				customHealthbar or ctx.bedwars.BlockBreaker.updateHealthbar,
				ctx.bedwars.BlockBreaker,
				{ blockPosition = dpos },
				blockhealthbar.blockHealth,
				maxHealth,
				blockdmg,
				dblock
			)
			blockhealthbar.blockHealth = math.max(blockhealthbar.blockHealth - blockdmg, 0)
			pcall(function()
				if blockhealthbar.blockHealth <= 0 then
					ctx.bedwars.BlockBreaker.breakEffect:playBreak(dblock.Name, dpos, lplr)
					blockhealthbar.breakingBlockPosition = Vector3.zero
					blockhealthbar.blockHealth = -1
					if ctx.bedwars.BlockBreaker.healthbarMaid then
						ctx.bedwars.BlockBreaker.healthbarMaid:DoCleaning()
					end
				else
					ctx.bedwars.BlockBreaker.breakEffect:playHit(dblock.Name, dpos, lplr)
				end
			end)
		end)

	return pos, path, target
end
