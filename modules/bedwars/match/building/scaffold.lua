local ctx = ...
local blockProximity = ctx.blockProximity
local entitylib = ctx.entitylib
local getPlacedBlock = ctx.getPlacedBlock
local getWool = ctx.getWool
local inputService = ctx.inputService
local invItems = ctx.invItems
local newRun = ctx.newRun
local roundPos = ctx.roundPos
local store = ctx.store
local vape = ctx.vape
local Scaffold
local LimitItem
local Mouse
local adjacent = {}
local lastpos = Vector3.zero

for x = -3, 3, 3 do
	for y = -3, 3, 3 do
		for z = -3, 3, 3 do
			local vec = Vector3.new(x, y, z)
			if vec ~= Vector3.zero then
				table.insert(adjacent, vec)
			end
		end
	end
end

local function checkAdjacent(pos)
	for _, v in adjacent do
		if getPlacedBlock(pos + v) then
			return true
		end
	end
	return false
end

local function getScaffoldBlock()
	if store.hand.toolType == 'block' then
		return store.hand.tool.Name, store.hand.amount
	elseif not LimitItem.Enabled then
		local handMeta = store.hand.tool and ctx.bedwars.ItemMeta[store.hand.tool.Name]
		local isHoldingSwordOrTool = store.hand.toolType == 'sword' or (handMeta and handMeta.sword)
		if not isHoldingSwordOrTool then
			local wool, amount = getWool()
			if wool then
				return wool, amount
			else
				for _, item in invItems() do
					local itemMeta = ctx.bedwars.ItemMeta[item.itemType]
					if itemMeta and itemMeta.block then
						return item.itemType, item.amount
					end
				end
			end
		end
	end

	return nil, 0
end

local function step()
	if entitylib.isAlive then
		local wool, amount = getScaffoldBlock()

		if Mouse.Enabled then
			if not inputService:IsMouseButtonPressed(0) then
				wool = nil
			end
		end

		if wool then
			local root = entitylib.character.RootPart
			if inputService:IsKeyDown(Enum.KeyCode.Space) and (not inputService:GetFocusedTextBox()) then
				root.Velocity = Vector3.new(root.Velocity.X, 38, root.Velocity.Z)
			end

			for i = 1, 1, -1 do
				local currentpos = roundPos(
					root.Position
						- Vector3.new(0, entitylib.character.HipHeight + (inputService:IsKeyDown(Enum.KeyCode.LeftShift) and 4.5 or 1.5), 0)
						+ entitylib.character.Humanoid.MoveDirection * (i * 3)
				)
				if
					math.abs(
							math.round(
								math.deg(
									math.atan2(-entitylib.character.Humanoid.MoveDirection.X, -entitylib.character.Humanoid.MoveDirection.Z)
								) / 45
							) * 45
						)
						% 90
					== 45
				then
					local dt = (lastpos - currentpos)
					if
						((dt.X == 0 and dt.Z ~= 0) or (dt.X ~= 0 and dt.Z == 0))
						and ((lastpos - root.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5
					then
						currentpos = lastpos
					end
				end

				local block, blockpos = getPlacedBlock(currentpos)
				if not block then
					blockpos = checkAdjacent(blockpos * 3) and blockpos * 3 or blockProximity(currentpos)
					if blockpos then
						task.spawn(ctx.bedwars.placeBlock, blockpos, wool, false)
					end
				end
				lastpos = currentpos
			end
		end
	end
end

Scaffold = vape.Categories.Utility:CreateModule({
	Name = 'Scaffold',
	Function = function(callback)
		local aeroAlive = newRun(Scaffold)
		if callback then
			repeat
				local ok, err = pcall(step)
				if not ok then
					ctx.core.diagnostics:report('module', 'Scaffold', tostring(err))
					task.wait(1)
				end
				task.wait(0.03)
			until not aeroAlive()
		end
	end,
	Tooltip = 'helps u make bridges/scaffold walk',
})
LimitItem = Scaffold:CreateToggle({ Name = 'Limit to items' })
Mouse = Scaffold:CreateToggle({ Name = 'Require mouse down' })
