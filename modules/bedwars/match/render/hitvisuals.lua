local ctx = ...
local entitylib = ctx.entitylib
local playersService = ctx.playersService
local vape = ctx.vape
local vapeEvents = ctx.vapeEvents
local HitVisuals
local NoColorToggle
local HitColorToggle
local Color
local conns = {}
local done = setmetatable({}, { __mode = 'k' })

local PRUNE_AT = 64
local pruneAt = PRUNE_AT

local function keep(conn)
	table.insert(conns, conn)
	if #conns < pruneAt then
		return
	end
	local alive = {}
	for _, existing in conns do
		if existing.Connected then
			table.insert(alive, existing)
		end
	end
	table.clear(conns)
	for _, existing in alive do
		table.insert(conns, existing)
	end
	pruneAt = #conns + PRUNE_AT
end

local function applyColor(highlight)
	pcall(function()
		highlight.FillColor = Color3.fromHSV(Color.Hue, Color.Sat, Color.Value)
		highlight.FillTransparency = 0.4
	end)
end

local function hook(highlight)
	if done[highlight] then
		return
	end
	done[highlight] = true
	applyColor(highlight)
	keep(highlight:GetPropertyChangedSignal('Enabled'):Connect(function()
		if highlight.Enabled then
			applyColor(highlight)
		end
	end))
end

local function kill(highlight)
	if done[highlight] then
		return
	end
	done[highlight] = true
	pcall(function()
		highlight.Enabled = false
		highlight.FillTransparency = 1
		keep(highlight:GetPropertyChangedSignal('Enabled'):Connect(function()
			if highlight.Enabled then
				highlight.Enabled = false
			end
		end))
	end)
end

local function stop()
	for _, conn in conns do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(conns)
	pruneAt = PRUNE_AT
	for highlight in pairs(done) do
		if highlight and highlight.Parent then
			pcall(function()
				highlight.FillColor = Color3.new(1, 0, 0)
				highlight.FillTransparency = 0.4
			end)
		end
	end
	table.clear(done)
end

local function start()
	local handle
	if NoColorToggle.Enabled then
		handle = kill
	elseif HitColorToggle.Enabled then
		handle = hook
	else
		return
	end
	local function watch(obj)
		if obj.ClassName ~= 'Highlight' then
			return
		end
		if obj.Name == '_DamageHighlight_' then
			handle(obj)
		else
			task.defer(function()
				if obj.Parent and obj.Name == '_DamageHighlight_' then
					handle(obj)
				end
			end)
		end
	end
	local function sweep(character)
		local highlight = character and character:FindFirstChild('_DamageHighlight_')
		if highlight then
			handle(highlight)
		end
	end
	table.insert(conns, workspace.DescendantAdded:Connect(watch))
	table.insert(
		conns,
		vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
			task.defer(function()
				local entity = damageTable.entityInstance
				local highlight = entity and entity:FindFirstChild('_DamageHighlight_')
				if highlight then
					handle(highlight)
				end
			end)
		end)
	)
	for _, plr in playersService:GetPlayers() do
		sweep(plr.Character)
	end
	for _, v in entitylib.List do
		sweep(v.Character)
	end
end

local function refresh()
	if HitVisuals then
		NoColorToggle.Object.Visible = not HitColorToggle.Enabled
		HitColorToggle.Object.Visible = not NoColorToggle.Enabled
		Color.Object.Visible = HitColorToggle.Enabled
		if HitVisuals.Enabled then
			stop()
			start()
		end
	end
end

HitVisuals = vape.Categories.Legit:CreateModule({
	Name = 'HitVisuals',
	Function = function(callback)
		if callback then
			start()
		else
			stop()
		end
	end,
	Tooltip = 'change how hits look on players, no hit color or a custom hit color',
})
NoColorToggle = HitVisuals:CreateToggle({
	Name = 'no hit color',
	Tooltip = 'stops that red flash when ppl get hit',
	Function = function(callback)
		if callback and HitColorToggle and HitColorToggle.Enabled then
			HitColorToggle:Toggle()
		end
		refresh()
	end,
})
HitColorToggle = HitVisuals:CreateToggle({
	Name = 'hit color',
	Tooltip = 'change the color of the hit flash',
	Function = function(callback)
		if callback and NoColorToggle.Enabled then
			NoColorToggle:Toggle()
		end
		refresh()
	end,
})
Color = HitVisuals:CreateColorSlider({
	Name = 'color',
	DefaultOpacity = 0.6,
})
Color.Object.Visible = false
NoColorToggle:Toggle()
