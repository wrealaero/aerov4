local ctx = ...
local contextActionService = ctx.contextActionService
local hotbarSwitch = ctx.hotbarSwitch
local inputService = ctx.inputService
local lplr = ctx.lplr
local store = ctx.store
local vape = ctx.vape
local AutoTool
local old
local event

local function switchHotbarItem(block)
	if store.hand and store.hand.toolType == 'block' then
		return
	end
	if block and not block:GetAttribute('NoBreak') and not block:GetAttribute('Team' .. (lplr:GetAttribute('Team') or 0) .. 'NoBreak') then
		local meta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[block.Name]
		if not meta or not meta.block then
			return
		end
		local tool = store.tools and store.tools[meta.block.breakType]
		local slot = nil
		if tool then
			for i, v in store.inventory.hotbar do
				if v.item and v.item.itemType == tool.itemType then
					slot = i - 1
					break
				end
			end

			if hotbarSwitch(slot) then
				if inputService:IsMouseButtonPressed(0) then
					event:Fire()
				end
				return true
			end
		end
	end
end

AutoTool = vape.Categories.World:CreateModule({
	Name = 'AutoTool',
	Function = function(callback)
		local registry = getgenv()
		if type(registry.registerHitBlockPatch) ~= 'function' or type(registry.unregisterHitBlockPatch) ~= 'function' then
			if callback then
				ctx.notif('AutoTool', 'block patch registry is missing, reinject', 5, 'alert')
				AutoTool:Toggle()
			end
			return
		end
		if callback then
			event = Instance.new('BindableEvent')
			AutoTool:Clean(event)
			AutoTool:Clean(event.Event:Connect(function()
				contextActionService:CallFunction('block-break', Enum.UserInputState.Begin, newproxy(true))
			end))
			registry.registerHitBlockPatch('AutoTool', function(self, maid, raycastparams, ...)
				local ok, block = pcall(function()
					return self.clientManager:getBlockSelector():getMouseInfo(1, { ray = raycastparams })
				end)
				if not ok then
					return nil
				end
				local inst = block and block.target and block.target.blockInstance or nil
				local switched = false
				pcall(function()
					switched = switchHotbarItem(inst) == true
				end)
				if switched then
					return false
				end
				return nil
			end)
		else
			registry.unregisterHitBlockPatch('AutoTool')
			old = nil
		end
	end,
	Tooltip = 'auto selects the correct tool',
})
