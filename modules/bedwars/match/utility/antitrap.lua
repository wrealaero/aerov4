local ctx = ...
local vape = ctx.vape
ctx.TrapDisabler = vape.Categories.Utility:CreateModule({
	Name = 'AntiTrap',
	Tooltip = 'stops traps that rely on ur client reporting them',
})

ctx.TrapSnap = ctx.TrapDisabler:CreateToggle({
	Name = 'Snap traps',
	Default = true,
	Tooltip = 'stops snap traps from freezing u',
})

ctx.TrapMine = ctx.TrapDisabler:CreateToggle({
	Name = 'Landmines',
	Default = true,
	Tooltip = 'stops invisible landmines from going off on u',
})

ctx.TrapTeleport = ctx.TrapDisabler:CreateToggle({
	Name = 'Teleport blocks',
	Default = true,
	Tooltip = 'stops teleport blocks from moving u',
})

ctx.TrapPortal = ctx.TrapDisabler:CreateToggle({
	Name = 'Void portals',
	Default = true,
	Tooltip = 'stops void portals from moving u, also blocks ur own',
})
