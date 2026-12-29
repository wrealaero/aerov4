local ctx = ...
local lplr = ctx.lplr
local replicatedStorage = ctx.replicatedStorage
local vape = ctx.vape

local readyGate = getgenv().aeroReadyGate or {}

getgenv().aeroReadyGate = readyGate

function readyGate.Release()
	if not readyGate.Held then
		return
	end
	readyGate.Held = false
	local heldRemote = readyGate.Remote
	readyGate.Remote = nil
	if heldRemote then
		heldRemote:FireServer()
	end
end

if not readyGate.Hooked and hookmetamethod and not lplr:GetAttribute('PlayerConnected') then
	readyGate.Hooked = true
	readyGate.Held = true
	readyGate.Started = os.clock()
	local wrap = newcclosure or function(f)
		return f
	end
	local oldNamecall
	oldNamecall = hookmetamethod(
		game,
		'__namecall',
		wrap(function(...)
			local self = ...
			if readyGate.Held and not checkcaller() and getnamecallmethod() == 'FireServer' and tostring(self) == 'PlayerReady' then
				readyGate.Remote = self
				return
			end
			return oldNamecall(...)
		end)
	)
	task.delay(45, function()
		if not readyGate.Claimed then
			readyGate.Release()
		end
	end)
end

vape:Clean(function()
	readyGate.Release()
end)

local netPath = { 'rbxts_include', 'node_modules', '@rbxts', 'net', 'out', '_NetManaged' }

local function getNetManaged(yield)
	if ctx.netManaged and ctx.netManaged.Parent then
		return ctx.netManaged
	end
	local node = replicatedStorage
	for _, name in netPath do
		node = yield and node:WaitForChild(name, 30) or node:FindFirstChild(name)
		if not node then
			return nil
		end
	end
	ctx.netManaged = node
	return node
end

local function getNetRemote(name, yield)
	local net = getNetManaged(yield)
	if not net then
		return nil
	end
	return yield and net:WaitForChild(name, 30) or net:FindFirstChild(name)
end

ctx.getNetManaged = getNetManaged
ctx.getNetRemote = getNetRemote
