local ctx = ...
local cloneref = ctx.cloneref
local replicatedStorage = ctx.replicatedStorage
local store = ctx.store
local perf = ctx.core and ctx.core.perf
local vape = ctx.vape
local FPSBoost
local Preset
local applying = false
local Kill
local Visualizer
local Shadows
local Neon
local Potato
local Textures
local Graphics
local Light
local Effects
local StatusFx
local CloudRemover
local savedClouds = setmetatable({}, { __mode = 'k' })
local cloudConnection
local savedEffects = {}
local savedUtils = {}
local savedParts = setmetatable({}, { __mode = 'k' })
local savedTextures = {}
local killActive = false
local generation = 0
local descendantConnection
local unloading = false
local rgb = Color3.fromRGB
local lighting = cloneref(game:GetService('Lighting'))
local effectClasses = { ParticleEmitter = true, Trail = true, Smoke = true, Fire = true, Sparkles = true }
local textureClasses = { Decal = true, Texture = true, SpecialMesh = true, SurfaceAppearance = true }
local savedEmitters = setmetatable({}, { __mode = 'k' })
local savedFx = setmetatable({}, { __mode = 'k' })
local templateActive = false
local effectUtil
local effectOriginal
local effectGuard
local hooks = {}
local hooked = {}
local hookWatching = false
local boltLib
local boltOriginal
local boltWrapper
local hookTargets = {
	{ controller = 'LightningController', methods = { 'playDefaultExplosion', 'playSpearExplosion' } },
	{ controller = 'StaticController', methods = { 'playHitSpark' } },
}
local visualNames =
	{ visualizeHitEffect = true, visualizeWeaponEffect = true, visualizeProjectileEffect = true, visualizeToolEffect = true }
local templateNames = {
	'StaticHit',
	'StaticConnection',
	'ForestEnchant',
	'Seed',
	'SoulReaverAura',
	'Cloud',
	'FrostEnchantIce',
	'EnduranceEnchantRocks',
	'AbsorptionEnchantBubble',
	'BlockingEnchantShields',
}
local faceNames = { Top = true, Bottom = true, Left = true, Right = true, Front = true, Back = true }
local fxHard = {
	FrostEnchantIce = true,
	EnduranceEnchantRocks = true,
	AbsorptionEnchantBubble = true,
	BlockingEnchantShields = true,
	AntiKnockbackBubble = true,
}
local fxSoft = {
	ForestEnchant = true,
	Seed = true,
	SoulReaverAura = true,
	Cloud = true,
	VoidifyEffect = true,
	VoidShieldBreak = true,
	ShatterStrikeHit = true,
	SoundBarrierEnchantMusic = true,
	StaticHit = true,
}
local fxTorso = { Fire = true, Flash = true, Main = true, Outline = true, Specs = true }
local savedPost = setmetatable({}, { __mode = 'k' })
local savedShadows
local savedQuality
local lightActive = false
local qualityActive = false
local lightConnection
local targetCache = {}
local blockColors = {
	wool_white = rgb(255, 255, 255),
	wool_red = rgb(255, 50, 50),
	wool_green = rgb(50, 255, 50),
	wool_blue = rgb(50, 100, 255),
	wool_yellow = rgb(255, 255, 50),
	wool_orange = rgb(255, 150, 50),
	wool_purple = rgb(180, 50, 255),
	wool_pink = rgb(255, 100, 200),
	wool_black = rgb(50, 50, 50),
	wool_cyan = rgb(50, 255, 255),
	wool_magenta = rgb(255, 50, 150),
	wool_lime = rgb(150, 255, 50),
	wool_brown = rgb(150, 75, 0),
	wool_light_blue = rgb(100, 200, 255),
	wool_gray = rgb(150, 150, 150),
	wool_builder = rgb(200, 200, 200),
	wool_shear = rgb(200, 200, 200),
	wool = rgb(200, 200, 200),
	clay_white = rgb(255, 255, 255),
	clay_black = rgb(50, 50, 50),
	clay_blue = rgb(50, 100, 255),
	clay_dark_brown = rgb(100, 60, 30),
	clay_dark_green = rgb(30, 100, 30),
	clay_gray = rgb(150, 150, 150),
	clay_green = rgb(50, 255, 50),
	clay_light_brown = rgb(200, 170, 120),
	clay_light_green = rgb(150, 255, 150),
	clay_orange = rgb(255, 150, 50),
	clay_pink = rgb(255, 100, 200),
	clay_purple = rgb(180, 50, 255),
	clay_red = rgb(255, 50, 50),
	clay_tan = rgb(210, 180, 140),
	clay_yellow = rgb(255, 255, 50),
	clay = rgb(220, 180, 140),
	wood_plank_spruce = rgb(222, 184, 135),
	wood_plank_birch = rgb(230, 220, 190),
	wood_plank_maple = rgb(200, 140, 90),
	wood_plank_oak = rgb(180, 140, 100),
	wood_plank_oak_builder = rgb(180, 140, 100),
	oak_log = rgb(120, 90, 60),
	birch_log = rgb(220, 210, 180),
	spruce_log = rgb(100, 75, 50),
	hickory_log = rgb(140, 100, 60),
	wood = rgb(180, 140, 100),
	stone = rgb(150, 150, 150),
	stone_brick = rgb(140, 140, 140),
	stone_brick_builder = rgb(140, 140, 140),
	stone_slab = rgb(160, 160, 160),
	stone_pillar = rgb(160, 160, 160),
	stone_tiles = rgb(160, 160, 160),
	stone_player_block = rgb(150, 150, 150),
	andesite = rgb(150, 150, 150),
	andesite_polished = rgb(160, 160, 160),
	diorite = rgb(220, 220, 220),
	diorite_polished = rgb(230, 230, 230),
	granite = rgb(180, 100, 80),
	granite_polished = rgb(190, 110, 90),
	cobblestone = rgb(150, 150, 150),
	limestone = rgb(210, 200, 180),
	marble = rgb(235, 235, 235),
	marble_pillar = rgb(235, 235, 235),
	slate_brick = rgb(90, 95, 100),
	slate_tiles = rgb(90, 95, 100),
	volatile_stone = rgb(150, 150, 150),
	obsidian = rgb(50, 30, 80),
	bedrock = rgb(80, 80, 80),
	tnt = rgb(255, 50, 50),
	sandstone = rgb(220, 200, 150),
	sandstone_polished = rgb(225, 205, 155),
	sandstone_smooth = rgb(225, 205, 155),
	red_sandstone = rgb(190, 110, 60),
	red_sandstone_polished = rgb(195, 115, 65),
	red_sandstone_smooth = rgb(195, 115, 65),
	sand = rgb(220, 200, 150),
	red_sand = rgb(190, 110, 60),
	glass = rgb(200, 230, 230),
	magic_glass = rgb(150, 200, 255),
	diamond = rgb(100, 220, 220),
	diamond_block = rgb(100, 220, 220),
	diamond_ore = rgb(100, 220, 220),
	emerald = rgb(50, 255, 50),
	emerald_block = rgb(50, 255, 50),
	emerald_ore = rgb(50, 255, 50),
	iron = rgb(220, 220, 220),
	iron_block = rgb(220, 220, 220),
	iron_ore = rgb(200, 200, 200),
	iron_ore_mesh_block = rgb(200, 200, 200),
	gold = rgb(255, 215, 0),
	gold_block = rgb(255, 215, 0),
	copper_block = rgb(184, 115, 51),
	steel_block = rgb(170, 170, 180),
	galactite = rgb(100, 80, 160),
	galactite_brick = rgb(100, 80, 160),
	crystal_ore = rgb(180, 150, 255),
	guilded_iron = rgb(230, 200, 100),
	ceramic = rgb(230, 140, 60),
	aquamarine_lantern = rgb(80, 220, 200),
	barrel = rgb(140, 95, 55),
	bookshelf = rgb(150, 100, 60),
	brick = rgb(160, 80, 60),
	grass = rgb(50, 255, 50),
	moss_block = rgb(50, 150, 50),
	dirt = rgb(120, 80, 50),
	void_dirt = rgb(60, 40, 25),
	void_grass = rgb(25, 80, 25),
	ice = rgb(180, 220, 255),
	snow = rgb(255, 255, 255),
	snow_pile = rgb(255, 255, 255),
	glowstone = rgb(255, 240, 150),
	magma_block = rgb(200, 80, 30),
	slime_block = rgb(120, 230, 120),
	gum_block = rgb(255, 150, 200),
	invisible_block = rgb(255, 255, 255),
	void_block = rgb(20, 20, 20),
	smoke_block = rgb(130, 130, 130),
	cotton_candy_block = rgb(255, 200, 230),
	cotton_candy_block_blue = rgb(150, 200, 255),
	cotton_candy_block_orange = rgb(255, 180, 120),
	cotton_candy_block_pink = rgb(255, 150, 200),
	cotton_candy_block_yellow = rgb(255, 240, 150),
	blue_tile = rgb(50, 100, 255),
	concrete_green = rgb(50, 180, 50),
	concrete = rgb(180, 180, 180),
	bed = rgb(200, 50, 50),
	og_bed = rgb(200, 50, 50),
	royale_bed = rgb(200, 50, 50),
	fake_bed = rgb(200, 50, 50),
	barrier = rgb(255, 0, 0),
	ladder = rgb(150, 100, 50),
	vine_ladder = rgb(60, 120, 60),
	scaffold = rgb(180, 140, 100),
	christmas_scaffold = rgb(180, 140, 100),
	drawbridge = rgb(150, 110, 70),
	christmas_drawbridge = rgb(150, 110, 70),
	haybale = rgb(230, 200, 100),
	purple_hay_bale = rgb(180, 50, 255),
}
local colorCache = {}
local blockTerms = {
	'wool',
	'clay',
	'wood',
	'log',
	'stone',
	'brick',
	'glass',
	'plank',
	'bed',
	'obsidian',
	'sand',
	'tnt',
	'barrier',
	'magic',
	'concrete',
	'diamond',
	'emerald',
	'iron',
	'gold',
	'copper',
	'steel',
	'ore',
	'marble',
	'slate',
	'granite',
	'andesite',
	'diorite',
	'grass',
	'dirt',
	'ice',
	'snow',
	'moss',
	'slime',
	'scaffold',
	'ladder',
	'tile',
	'cotton_candy',
	'_block',
}

local function getBlockColor(name)
	local cached = colorCache[name]
	if cached then
		return cached
	end

	local lower = name:lower()
	local result = blockColors[lower]

	if not result then
		for key, value in blockColors do
			if lower:find(key, 1, true) then
				result = value
				break
			end
		end
	end

	result = result or rgb(150, 150, 150)
	colorCache[name] = result

	return result
end

local function blockName(part)
	local parent = part.Parent
	if faceNames[part.Name] and parent and parent:IsA('BasePart') then
		return parent.Name
	end
	return part.Name
end

local function isTargetBlock(part)
	if not part:IsA('BasePart') then
		return false
	end

	if part:IsA('Seat') then
		return true
	end

	local key = blockName(part)
	local cached = targetCache[key]
	if cached ~= nil then
		return cached
	end

	local name = key:lower()
	local result = false

	if blockColors[name] then
		result = true
	else
		for _, term in blockTerms do
			if name:find(term, 1, true) then
				result = true
				break
			end
		end
	end

	targetCache[key] = result
	return result
end

local function mapRoot()
	return store.map or workspace:FindFirstChild('Map')
end

local function inMap(object, parent)
	local map = mapRoot()
	if not map then
		return false
	end

	local target = parent or object
	return target ~= nil and (target == map or target:IsDescendantOf(map))
end

local function savePart(part)
	local saved = savedParts[part]
	if saved then
		return saved
	end

	saved = {
		Material = part.Material,
		MaterialVariant = part.MaterialVariant,
		Color = part.Color,
		Reflectance = part.Reflectance,
		CastShadow = part.CastShadow,
		TextureID = part:IsA('MeshPart') and part.TextureID or nil,
	}

	savedParts[part] = saved
	return saved
end

local function put(part, prop, value)
	pcall(function()
		if part[prop] ~= value then
			part[prop] = value
		end
	end)
end

local function applyPart(part)
	if not part:IsA('BasePart') or not part.Parent then
		return
	end

	local enabled = FPSBoost.Enabled and not unloading
	local shadow = enabled and Shadows.Enabled
	local potato = enabled and Potato.Enabled and isTargetBlock(part)
	local textures = enabled and Textures.Enabled and inMap(part)
	local existing = savedParts[part]
	local variant = existing and existing.MaterialVariant or part.MaterialVariant
	local flat = textures and (variant ~= '' or isTargetBlock(part))
	local neon = enabled and Neon.Enabled and (existing and existing.Material == Enum.Material.Neon or part.Material == Enum.Material.Neon)

	local needed = shadow or potato or neon or flat or (textures and part:IsA('MeshPart'))

	if not needed and not existing then
		return
	end

	local saved = existing or savePart(part)

	put(part, 'Material', saved.Material)
	put(part, 'MaterialVariant', saved.MaterialVariant)
	put(part, 'Color', saved.Color)
	put(part, 'Reflectance', saved.Reflectance)
	put(part, 'CastShadow', saved.CastShadow)

	if part:IsA('MeshPart') and saved.TextureID ~= nil then
		put(part, 'TextureID', saved.TextureID)
	end

	if neon then
		put(part, 'Material', Enum.Material.Plastic)
		put(part, 'Reflectance', 0)
	end

	if potato or flat then
		put(part, 'MaterialVariant', '')
		put(part, 'Material', Enum.Material.SmoothPlastic)
		put(part, 'Color', getBlockColor(blockName(part)))
	end

	if shadow then
		put(part, 'CastShadow', false)
	end

	if part:IsA('MeshPart') and (textures or potato) then
		put(part, 'TextureID', '')
	end

	if not needed then
		savedParts[part] = nil
	end
end

local function isTextureObject(object)
	return object:IsA('Decal') or object:IsA('Texture') or object:IsA('SpecialMesh') or object:IsA('SurfaceAppearance')
end

local function applyTexture(object)
	if not isTextureObject(object) then
		return
	end

	local saved = savedTextures[object]
	local parent = saved and saved.Parent or object.Parent

	if not parent then
		return
	end

	local enabled = FPSBoost.Enabled and not unloading
	local hide = false

	if enabled then
		if Textures.Enabled and inMap(object, parent) then
			hide = true
		elseif Potato.Enabled and parent:IsA('BasePart') and isTargetBlock(parent) then
			hide = true
		end
	end

	if not hide and not saved then
		return
	end

	if not saved then
		saved = { Parent = parent }

		if object:IsA('Decal') or object:IsA('Texture') then
			saved.Transparency = object.Transparency
		elseif object:IsA('SpecialMesh') then
			saved.TextureId = object.TextureId
		end

		savedTextures[object] = saved
	end

	pcall(function()
		if hide then
			if object:IsA('Decal') or object:IsA('Texture') then
				object.Transparency = 1
			elseif object:IsA('SpecialMesh') then
				object.TextureId = ''
			elseif object:IsA('SurfaceAppearance') then
				object.Parent = nil
			end
		else
			if object:IsA('Decal') or object:IsA('Texture') then
				object.Transparency = saved.Transparency
			elseif object:IsA('SpecialMesh') then
				object.TextureId = saved.TextureId
			elseif object:IsA('SurfaceAppearance') then
				object.Parent = saved.Parent
			end
		end
	end)

	if not hide then
		savedTextures[object] = nil
	end
end

local function fxWanted(tag)
	if not FPSBoost.Enabled or unloading then
		return false
	end
	return StatusFx.Enabled
end

local function fxKind(object)
	local class = object.ClassName
	local name = object.Name
	local parent = object.Parent
	if not parent then
		return nil
	end
	if class == 'ParticleEmitter' then
		if name == 'Fire' and parent.Name ~= 'UpperTorso' and object.Texture == 'rbxassetid://8030839542' then
			local model = parent:FindFirstAncestorOfClass('Model')
			if not (model and model:FindFirstChildOfClass('Humanoid')) then
				return 'fire'
			end
		end
		if parent.Name == 'UpperTorso' and fxTorso[name] then
			return 'child'
		end
	elseif class == 'Beam' or class == 'PointLight' then
		if parent.Name == 'BodyFrontAttachment' then
			return 'child'
		end
	elseif class == 'Trail' then
		if parent.Name == 'LeftLowerLeg' or parent.Name == 'RightLowerLeg' then
			return 'child'
		end
	end
	if object:IsA('PVInstance') then
		if fxHard[name] then
			return 'hard'
		end
		if fxSoft[name] then
			return 'soft'
		end
	end
	return nil
end

local function killFx(object, tag, parts)
	if savedFx[object] then
		return
	end
	local class = object.ClassName
	local saved
	if class == 'ParticleEmitter' then
		local prior = savedEmitters[object]
		if prior then
			saved = { tag = tag, Enabled = prior.Enabled, Rate = prior.Rate, Lifetime = prior.Lifetime }
		else
			saved = { tag = tag, Enabled = object.Enabled, Rate = object.Rate, Lifetime = object.Lifetime }
		end
		pcall(function()
			object.Enabled = false
			object.Rate = 0
			object.Lifetime = NumberRange.new(0)
		end)
		pcall(object.Clear, object)
	elseif class == 'Beam' or class == 'Trail' then
		saved = { tag = tag, Enabled = object.Enabled, Transparency = object.Transparency }
		pcall(function()
			object.Enabled = false
			object.Transparency = NumberSequence.new(1)
		end)
	elseif object:IsA('Light') or class == 'Fire' or class == 'Smoke' or class == 'Sparkles' then
		saved = { tag = tag, Enabled = object.Enabled }
		pcall(function()
			object.Enabled = false
		end)
	elseif parts and object:IsA('BasePart') then
		saved = { tag = tag, PartTransparency = object.Transparency }
		pcall(function()
			object.Transparency = 1
		end)
	end
	if saved then
		savedFx[object] = saved
	end
end

local function applyFx(object, kind)
	local tag = kind == 'fire' and 'fire' or 'enchant'
	if not fxWanted(tag) then
		return
	end
	if kind == 'hard' then
		if savedFx[object] then
			return
		end
		savedFx[object] = { tag = tag, hardParent = object.Parent }
		task.defer(function()
			pcall(function()
				object.Parent = nil
			end)
		end)
	elseif kind == 'soft' then
		local hide = object.Name == 'StaticHit'
		killFx(object, tag, hide)
		for _, child in object:GetDescendants() do
			killFx(child, tag, hide)
		end
	else
		killFx(object, tag)
	end
end

local function restoreFx(object, saved)
	pcall(function()
		if saved.hardParent then
			if object.Parent == nil then
				object.Parent = saved.hardParent
			end
		elseif saved.PartTransparency ~= nil then
			object.Transparency = saved.PartTransparency
		elseif saved.Rate ~= nil then
			if not (savedEmitters[object] and Effects.Enabled and FPSBoost.Enabled and not unloading) then
				object.Enabled = saved.Enabled
				object.Rate = saved.Rate
				object.Lifetime = saved.Lifetime
			end
		elseif saved.Transparency ~= nil then
			object.Enabled = saved.Enabled
			object.Transparency = saved.Transparency
		else
			object.Enabled = saved.Enabled
		end
	end)
end

local function applyEffect(object)
	local enabled = FPSBoost.Enabled and Effects.Enabled and not unloading
	local saved = savedEmitters[object]

	if enabled then
		if not saved then
			saved = { Enabled = object.Enabled }
			if object.ClassName == 'ParticleEmitter' then
				saved.Rate = object.Rate
				saved.Lifetime = object.Lifetime
			end
			savedEmitters[object] = saved
		end

		pcall(function()
			object.Enabled = false
			if saved.Rate ~= nil then
				object.Rate = 0
				object.Lifetime = NumberRange.new(0)
			end
		end)
		if saved.Rate ~= nil then
			pcall(object.Clear, object)
		end
	elseif saved and not (savedFx[object] and fxWanted(savedFx[object].tag)) then
		pcall(function()
			object.Enabled = saved.Enabled
			if saved.Rate ~= nil then
				object.Rate = saved.Rate
				object.Lifetime = saved.Lifetime
			end
		end)
		savedEmitters[object] = nil
	end
end

local function enchantRootName(object)
	local node = object
	for _ = 1, 4 do
		if not node then
			return nil
		end
		if fxSoft[node.Name] or fxHard[node.Name] or node.Name == 'StaticConnection' then
			return node.Name
		end
		node = node.Parent
	end
	return nil
end

local function playGuard(list)
	if type(list) ~= 'table' or not FPSBoost.Enabled or unloading then
		return
	end
	for _, object in list do
		if typeof(object) == 'Instance' then
			local rootName = StatusFx.Enabled and enchantRootName(object) or nil
			if rootName then
				local hide = rootName == 'StaticHit'
				pcall(killFx, object, 'enchant', hide)
				for _, child in object:GetDescendants() do
					pcall(killFx, child, 'enchant', hide)
				end
			elseif Effects.Enabled then
				if object:IsA('ParticleEmitter') then
					pcall(applyEffect, object)
				end
				for _, child in object:GetDescendants() do
					if child:IsA('ParticleEmitter') then
						pcall(applyEffect, child)
					end
				end
			end
		end
	end
end

local function installGuard()
	if effectUtil then
		return
	end
	if vape.ThreadFix then
		setthreadidentity(8)
	end
	local ok, util = pcall(function()
		return require(replicatedStorage.TS.util.effect['effect-util']).EffectUtil
	end)
	if not ok or type(util) ~= 'table' or type(util.playEffects) ~= 'function' then
		return
	end
	local original = util.playEffects
	effectGuard = function(self, list, ...)
		playGuard(list)
		return original(self, list, ...)
	end
	effectUtil = util
	effectOriginal = original
	util.playEffects = effectGuard
end

local function removeGuard()
	if effectUtil and effectUtil.playEffects == effectGuard then
		effectUtil.playEffects = effectOriginal
	end
	effectUtil = nil
	effectOriginal = nil
	effectGuard = nil
end

local function installHooks()
	local missing = false
	for _, target in hookTargets do
		if not hooked[target.controller] then
			local ok, controller = pcall(function()
				return ctx.bedwars.KnitClient.Controllers[target.controller]
			end)
			if ok and type(controller) == 'table' then
				for _, name in target.methods do
					local original = controller[name]
					if type(original) == 'function' then
						local wrapper = function(self, ...)
							if FPSBoost.Enabled and StatusFx.Enabled and not unloading then
								return
							end
							return original(self, ...)
						end
						table.insert(hooks, { controller = controller, name = name, own = rawget(controller, name), wrapper = wrapper })
						controller[name] = wrapper
					end
				end
				hooked[target.controller] = true
			else
				missing = true
			end
		end
	end
	return not missing
end

local function removeHooks()
	for _, hook in hooks do
		if rawget(hook.controller, hook.name) == hook.wrapper then
			hook.controller[hook.name] = hook.own
		end
	end
	table.clear(hooks)
	table.clear(hooked)
end

local function watchHooks()
	if installHooks() or hookWatching then
		return
	end
	hookWatching = true
	task.spawn(function()
		for _ = 1, 60 do
			task.wait(1)
			if unloading then
				break
			end
			if installHooks() then
				break
			end
		end
		hookWatching = false
	end)
end

local function installBolt()
	if boltLib then
		return
	end
	if vape.ThreadFix then
		setthreadidentity(8)
	end
	local ok, lib = pcall(function()
		return require(replicatedStorage.rbxts_include.node_modules['@rbxts']['lightning-beams'].src)
	end)
	if not ok or type(lib) ~= 'table' or type(lib._UpdateGeometry) ~= 'function' then
		return
	end
	local original = lib._UpdateGeometry
	boltWrapper = function(self, part, ...)
		original(self, part, ...)
		if FPSBoost.Enabled and StatusFx.Enabled and not unloading then
			part.Transparency = 1
		end
	end
	boltLib = lib
	boltOriginal = original
	lib._UpdateGeometry = boltWrapper
end

local function removeBolt()
	if boltLib and rawget(boltLib, '_UpdateGeometry') == boltWrapper then
		boltLib._UpdateGeometry = boltOriginal
	end
	boltLib = nil
	boltOriginal = nil
	boltWrapper = nil
end

local function processObject(object)
	local class = object.ClassName

	if FPSBoost.Enabled and StatusFx.Enabled then
		local kind = fxKind(object)
		if kind then
			pcall(applyFx, object, kind)
		end
	end

	if effectClasses[class] then
		applyEffect(object)
	elseif textureClasses[class] then
		applyTexture(object)
	elseif object:IsA('BasePart') then
		applyPart(object)
	end
end

local function applyPost(object)
	if not object:IsA('PostEffect') then
		return
	end

	if savedPost[object] == nil then
		savedPost[object] = object.Enabled
	end

	pcall(function()
		object.Enabled = false
	end)
end

local function updateLighting()
	local enabled = FPSBoost.Enabled and Light.Enabled and not unloading

	if enabled == lightActive then
		return
	end
	lightActive = enabled

	if lightConnection then
		lightConnection:Disconnect()
		lightConnection = nil
	end

	if enabled then
		savedShadows = lighting.GlobalShadows

		pcall(function()
			lighting.GlobalShadows = false
		end)

		for _, child in lighting:GetChildren() do
			applyPost(child)
		end

		lightConnection = lighting.ChildAdded:Connect(function(child)
			if lightActive then
				applyPost(child)
			end
		end)
	else
		if savedShadows ~= nil then
			pcall(function()
				lighting.GlobalShadows = savedShadows
			end)
			savedShadows = nil
		end

		for object, was in savedPost do
			if object.Parent then
				pcall(function()
					object.Enabled = was
				end)
			end
		end

		table.clear(savedPost)
	end
end

local function updateQuality()
	local enabled = FPSBoost.Enabled and Graphics.Enabled and not unloading

	if enabled == qualityActive then
		return
	end
	qualityActive = enabled

	pcall(function()
		local rendering = settings().Rendering

		if enabled then
			if savedQuality == nil then
				savedQuality = rendering.QualityLevel
			end
			rendering.QualityLevel = Enum.QualityLevel.Level01
		elseif savedQuality ~= nil then
			rendering.QualityLevel = savedQuality
			savedQuality = nil
		end
	end)
end

local function silenceTemplates()
	local assets = replicatedStorage:FindFirstChild('Assets')
	local effects = assets and assets:FindFirstChild('Effects')
	if not effects then
		return false
	end

	for _, name in templateNames do
		local template = effects:FindFirstChild(name)
		if template then
			local hide = name == 'StaticHit'
			pcall(killFx, template, 'enchant', hide)
			for _, object in template:GetDescendants() do
				pcall(killFx, object, 'enchant', hide)
			end
		end
	end

	return true
end

local function updateTemplates()
	local enabled = FPSBoost.Enabled and StatusFx.Enabled and not unloading

	if enabled == templateActive then
		return
	end
	templateActive = enabled

	if not enabled then
		return
	end
	if silenceTemplates() then
		return
	end

	task.spawn(function()
		for _ = 1, 60 do
			task.wait(1)
			if not templateActive or unloading then
				return
			end
			if silenceTemplates() then
				return
			end
		end
	end)
end

local function updateKillEffects()
	local enabled = FPSBoost.Enabled and Kill.Enabled and not unloading

	if enabled == killActive then
		return
	end
	killActive = enabled

	local controller = ctx.bedwars.KillEffectController
	local registry = controller and controller.killEffects
	if not registry then
		return
	end

	if enabled then
		for name, effect in registry do
			if type(name) == 'string' and not name:find('Custom', 1, true) then
				savedEffects[name] = effect
				registry[name] = {
					new = function()
						return {
							onKill = function() end,
							isPlayDefaultKillEffect = function()
								return true
							end,
						}
					end,
				}
			end
		end
	else
		for name, effect in savedEffects do
			registry[name] = effect
		end
		table.clear(savedEffects)
	end
end

local function updateVisualizer()
	local registry = ctx.bedwars.VisualizerUtils
	if type(registry) ~= 'table' then
		return
	end

	local running = FPSBoost.Enabled and not unloading
	local allOn = running and Visualizer.Enabled
	local fxOn = running and StatusFx.Enabled
	local keep = {
		'beam',
		'projectile',
		'draw',
		'line',
		'ray',
		'arc',
	}
	local names = {}

	for name in registry do
		table.insert(names, name)
	end

	for _, name in names do
		local current = registry[name]
		local saved = savedUtils[name]

		if type(current) == 'function' or saved ~= nil then
			local want = false

			if fxOn and visualNames[name] then
				want = true
			elseif allOn then
				local lower = tostring(name):lower()
				want = true

				for _, word in keep do
					if lower:find(word, 1, true) then
						want = false
						break
					end
				end
			end

			if want and saved == nil then
				savedUtils[name] = current
				registry[name] = function() end
			elseif not want and saved ~= nil then
				registry[name] = saved
				savedUtils[name] = nil
			end
		end
	end
end

local function stopScan()
	generation += 1

	if descendantConnection then
		descendantConnection:Disconnect()
		descendantConnection = nil
	end

	return generation
end

local function hideCloud(object)
	if object:IsA('Clouds') then
		if savedClouds[object] == nil then
			savedClouds[object] = object.Enabled
		end
		object.Enabled = false
		return
	end
	local folder = object.Parent
	if folder and folder.Name == 'Clouds' and folder.Parent == workspace and object:IsA('BasePart') then
		if savedClouds[object] == nil then
			savedClouds[object] = object.Transparency
		end
		object.Transparency = 1
	end
end

local function updateClouds()
	if cloudConnection then
		cloudConnection:Disconnect()
		cloudConnection = nil
	end

	if not (FPSBoost.Enabled and CloudRemover.Enabled and not unloading) then
		for object, value in savedClouds do
			if object:IsA('Clouds') then
				object.Enabled = value
			else
				object.Transparency = value
			end
		end
		table.clear(savedClouds)
		return
	end

	cloudConnection = workspace.DescendantAdded:Connect(hideCloud)
	local folder = workspace:FindFirstChild('Clouds')
	if folder then
		for _, object in folder:GetChildren() do
			hideCloud(object)
		end
	end
	for _, object in workspace.Terrain:GetChildren() do
		hideCloud(object)
	end
end

local function refresh()
	if applying then
		return
	end
	if
		not FPSBoost
		or not Kill
		or not Visualizer
		or not Shadows
		or not Neon
		or not Potato
		or not Textures
		or not Graphics
		or not Light
		or not Effects
		or not StatusFx
		or not CloudRemover
	then
		return
	end

	updateKillEffects()
	updateVisualizer()
	updateLighting()
	updateQuality()
	updateTemplates()
	updateClouds()

	local current = stopScan()

	local active = FPSBoost.Enabled
		and (Shadows.Enabled or Neon.Enabled or Potato.Enabled or Textures.Enabled or Effects.Enabled or StatusFx.Enabled)

	if active then
		if StatusFx.Enabled or Effects.Enabled then
			installGuard()
		end
		if StatusFx.Enabled then
			watchHooks()
			installBolt()
		end
		descendantConnection = workspace.DescendantAdded:Connect(function(object)
			if generation == current and not unloading then
				processObject(object)
			end
		end)
	end

	task.spawn(function()
		local processed = 0

		for part in savedParts do
			if generation ~= current then
				return
			end
			if part.Parent then
				applyPart(part)
			else
				savedParts[part] = nil
			end

			processed += 1
			if processed % 250 == 0 then
				task.wait()
			end
		end

		for object in savedTextures do
			if generation ~= current then
				return
			end
			applyTexture(object)

			processed += 1
			if processed % 250 == 0 then
				task.wait()
			end
		end

		for object in savedEmitters do
			if generation ~= current then
				return
			end
			if object.Parent then
				applyEffect(object)
			else
				savedEmitters[object] = nil
			end

			processed += 1
			if processed % 250 == 0 then
				task.wait()
			end
		end

		for object, saved in savedFx do
			if generation ~= current then
				return
			end
			if not fxWanted(saved.tag) then
				restoreFx(object, saved)
				savedFx[object] = nil
			end

			processed += 1
			if processed % 250 == 0 then
				task.wait()
			end
		end

		if not active then
			return
		end

		local stack = { workspace }
		local scanStart = os.clock()

		while #stack > 0 do
			if generation ~= current or unloading then
				return
			end

			local node = stack[#stack]
			stack[#stack] = nil

			local children = node:GetChildren()

			for _, child in children do
				if generation ~= current or unloading then
					return
				end

				processObject(child)
				stack[#stack + 1] = child

				processed += 1
				if processed % 300 == 0 then
					task.wait()
				end
			end
		end

		if perf then
			perf:count('fpsboost.scans')
			perf:count('fpsboost.scanned', processed)
			perf:count('fpsboost.scan_ms', (os.clock() - scanStart) * 1000)
		end
	end)
end

local function cleanup()
	unloading = true
	if CloudRemover then
		updateClouds()
	end
	stopScan()

	updateKillEffects()
	updateVisualizer()
	updateLighting()
	updateQuality()
	updateTemplates()
	removeGuard()
	removeHooks()
	removeBolt()

	for object, saved in savedEmitters do
		if object.Parent then
			pcall(function()
				object.Enabled = saved.Enabled
				if saved.Rate ~= nil then
					object.Rate = saved.Rate
					object.Lifetime = saved.Lifetime
				end
			end)
		end
	end

	for object, saved in savedFx do
		restoreFx(object, saved)
	end

	for part, saved in savedParts do
		if part.Parent then
			put(part, 'Material', saved.Material)
			put(part, 'MaterialVariant', saved.MaterialVariant)
			put(part, 'Color', saved.Color)
			put(part, 'Reflectance', saved.Reflectance)
			put(part, 'CastShadow', saved.CastShadow)

			if part:IsA('MeshPart') and saved.TextureID ~= nil then
				put(part, 'TextureID', saved.TextureID)
			end
		end
	end

	for object, saved in savedTextures do
		pcall(function()
			if object:IsA('Decal') or object:IsA('Texture') then
				object.Transparency = saved.Transparency
			elseif object:IsA('SpecialMesh') then
				object.TextureId = saved.TextureId
			elseif object:IsA('SurfaceAppearance') then
				object.Parent = saved.Parent
			end
		end)
	end

	table.clear(savedParts)
	table.clear(savedTextures)
	table.clear(savedEmitters)
	table.clear(savedFx)
	table.clear(colorCache)
	table.clear(targetCache)
end

FPSBoost = vape.Categories.World:CreateModule({
	Name = 'FPSBoost',
	Tooltip = 'cuts lag by turning off stuff u dont need, everything comes back when u turn it off',
	Function = refresh,
})

local PRESET_RANK = { Balanced = 1, Performance = 2, ['Maximum FPS'] = 3 }

local function applyPreset(name)
	local rank = PRESET_RANK[name]
	if not rank then
		return
	end
	local wanted = {
		{ Graphics, true },
		{ Light, true },
		{ Effects, true },
		{ StatusFx, true },
		{ CloudRemover, true },
		{ Kill, true },
		{ Visualizer, true },
		{ Shadows, rank >= 2 },
		{ Neon, rank >= 2 },
		{ Potato, rank >= 3 },
		{ Textures, rank >= 3 },
	}
	applying = true
	for _, entry in wanted do
		local toggle = entry[1]
		if toggle and toggle.Enabled ~= entry[2] then
			toggle:Toggle()
		end
	end
	applying = false
	refresh()
end

Preset = FPSBoost:CreateDropdown({
	Name = 'Preset',
	List = { 'Custom', 'Balanced', 'Performance', 'Maximum FPS' },
	Tooltip = 'picks a set of the toggles below, balanced is the default set, performance also drops shadows and neon, maximum fps also goes potato and strips textures. pick custom to set them urself',
	Function = function(value, mouse)
		if mouse then
			applyPreset(value)
		end
	end,
})

Graphics = FPSBoost:CreateToggle({
	Name = 'Low Graphics',
	Default = true,
	Tooltip = 'drops the roblox graphics level to the lowest, goes back when u turn it off',
	Function = refresh,
})

Light = FPSBoost:CreateToggle({
	Name = 'Lighting',
	Default = true,
	Tooltip = 'turns off sun shadows, bloom, blur and the other screen effects',
	Function = refresh,
})

Effects = FPSBoost:CreateToggle({
	Name = 'Particles',
	Default = true,
	Tooltip = 'turns off smoke, fire, sparkles, trails and particle effects',
	Function = refresh,
})

StatusFx = FPSBoost:CreateToggle({
	Name = 'Status Effects',
	Default = true,
	Tooltip = 'hides enchant and status effects like fire, static lightning, forest, frost, cloud, soul reaver and burning blocks',
	Function = refresh,
})

CloudRemover = FPSBoost:CreateToggle({
	Name = 'Remove Clouds',
	Default = true,
	Tooltip = 'hides the bedwars clouds and sky clouds, they come back when u turn it off',
	Function = refresh,
})

Kill = FPSBoost:CreateToggle({
	Name = 'Kill Effects',
	Default = true,
	Tooltip = 'skips the fancy kill animations',
	Function = refresh,
})

Visualizer = FPSBoost:CreateToggle({
	Name = 'Visualizer',
	Default = true,
	Tooltip = 'skips the extra stuff the game draws on screen',
	Function = refresh,
})

Shadows = FPSBoost:CreateToggle({
	Name = 'Remove Shadows',
	Default = false,
	Tooltip = 'no shadows on any part, lighting already kills the sun shadows',
	Function = refresh,
})

Neon = FPSBoost:CreateToggle({
	Name = 'Remove Neon',
	Default = false,
	Tooltip = 'neon stuff turns into normal plastic',
	Function = refresh,
})

Potato = FPSBoost:CreateToggle({
	Name = 'Potato Mode',
	Default = false,
	Tooltip = 'blocks go flat and plain, big fps boost on slow laptops',
	Function = refresh,
})

Textures = FPSBoost:CreateToggle({
	Name = 'Remove Textures',
	Default = false,
	Tooltip = 'strips block textures off the map so blocks go flat colors, comes back when u turn it off',
	Function = refresh,
})

vape:Clean(cleanup)
