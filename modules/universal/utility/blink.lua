local ctx = ...
local lplr = ctx.lplr
local vape = ctx.vape
local Blink
local Type
local AutoSend
local AutoSendLength
local oldphys
local oldsend
local loopId = 0

local function setFlag(name, value)
	if not setfflag then
		return false
	end
	local ok = pcall(setfflag, name, value)
	return ok
end

Blink = vape.Categories.Utility:CreateModule({
	Name = 'Blink',
	Function = function(callback)
		if callback then
			loopId += 1
			local myLoop = loopId
			local teleported
			Blink:Clean(lplr.OnTeleport:Connect(function()
				setFlag('PhysicsSenderMaxBandwidthBps', '38760')
				setFlag('DataSenderRate', '60')
				teleported = true
			end))

			repeat
				local physicsrate = '0'
				local senderrate = Type.Value == 'All' and '-1' or '60'
				if AutoSend.Enabled and tick() % (AutoSendLength.Value + 0.1) > AutoSendLength.Value then
					physicsrate, senderrate = '38760', '60'
				end

				if physicsrate ~= oldphys or senderrate ~= oldsend then
					setFlag('PhysicsSenderMaxBandwidthBps', physicsrate)
					setFlag('DataSenderRate', senderrate)
					oldphys, oldsend = physicsrate, senderrate
				end

				task.wait(0.03)
			until myLoop ~= loopId or (not Blink.Enabled and not teleported)
		else
			setFlag('PhysicsSenderMaxBandwidthBps', '38760')
			setFlag('DataSenderRate', '60')
			oldphys, oldsend = nil, nil
		end
	end,
	Tooltip = 'Chokes packets until disabled.',
})
Type = Blink:CreateDropdown({
	Name = 'Type',
	List = { 'Movement Only', 'All' },
	Tooltip = 'Movement Only - Only chokes movement packets\nAll - Chokes remotes & movement',
})
AutoSend = Blink:CreateToggle({
	Name = 'Auto send',
	Function = function(callback)
		AutoSendLength.Object.Visible = callback
	end,
	Tooltip = 'Automatically send packets in intervals',
})
AutoSendLength = Blink:CreateSlider({
	Name = 'Send threshold',
	Min = 0,
	Max = 1,
	Decimal = 100,
	Darker = true,
	Visible = false,
	Suffix = function(val)
		return val == 1 and 'second' or 'seconds'
	end,
})
