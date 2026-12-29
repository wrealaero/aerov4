local ctx = ...
local collectionService = ctx.collectionService
local entitylib = ctx.entitylib
local getHotbar = ctx.getHotbar
local getTargetGravity = ctx.getTargetGravity
local getTargetVelocity = ctx.getTargetVelocity
local inputService = ctx.inputService
local isFirstPerson = ctx.isFirstPerson
local isFrozen = ctx.isFrozen
local lplr = ctx.lplr
local notif = ctx.notif
local prediction = ctx.prediction
local replicatedStorage = ctx.replicatedStorage
local runService = ctx.runService
local solveShot = ctx.solveShot
local sortmethods = ctx.sortmethods
local splashAimPoint = ctx.splashAimPoint
local store = ctx.store
local targetinfo = ctx.targetinfo
local vape = ctx.vape
local function execute()
	local Killaura
	local Targets
	local Sort
	local SwingRange
	local AttackRange
	local AngleSlider
	local Swing
	local ContinueSwinging
	local ContinueSwingTime
	local GUI
	local ChatCheck
	local Limit
	local LegitAura
	local FaceTarget
	local AttackCheck
	local MouseOnly
	local TargetFirst
	local tierSorts = {}
	local HitTiming
	local CustomHitReg
	local CustomHits
	local FastHits
	local LegitSwitch
	local Arrows
	local Gloops
	local Fireballs
	local AutoCharge
	local ChargeRate
	local AttackRemote
	local attackRemoteAt = 0
	local lastTargetTime = 0
	local AnimDelay = tick()
	local originalMobileVisible = true
	local FROZEN_THRESHOLD = 10
	local SERVER_REACH = 14.399
	local BALL_VEL = 0.6
	local HIT_PERIOD = 0.296
	local HIGH_SPACING = 0.2855
	local WeaponSpacing = {
		[0.21] = 0.229,
		[0.25] = 0.249,
		[0.28] = 0.278,
		[0.32] = 0.316,
		[0.35] = 0.345,
		[0.4] = 0.341,
		[0.6] = 0.63,
	}
	local kaPeriod = HIT_PERIOD
	local kaLastSrv = 0
	local kaLastRealSend = 0
	local kaSeq = 0
	local kaPrevSend = 0
	local kaFuryActive = false
	local kaLastSwing = 0
	local kaLastAutoSwing = 0
	local oldSwingBuffer
	local weaponCache = {}
	local gatherCache = nil
	local gatherAt = 0
	local _graceTarget = nil
	local _graceUntil = 0
	local _fastAcqTime = 0
	local _fastAcqRes = nil
	local _adCacheSword = nil
	local _adCacheMeta = nil
	local _adCacheTime = 0
	local fast = {
		gen = 0,
		at = 0,
		listAt = 0,
		list = {},
		ready = {},
		rej = {},
		skip = {},
		holdSince = nil,
		glue = setmetatable({}, { __mode = 'k' }),
		acc = 0.9,
		busy = false,
		busyAt = 0,
		hold = 0.05,
		lead = 0,
		pinUntil = 0,
		pinMiss = 0,
		tripN = 0,
		healNoteAt = 0,
		peek = nil,
		noPath = nil,
		sw = {},
		pend = {},
		pendN = 0,
		probeAt = 0,
		probeN = 0,
		ray = RaycastParams.new(),
	}
	local idChars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
	local kindRank = { gloop = 1, arrow = 2, ball = 3, kit = 4 }

	local hs = {
		on = false,
		wasDown = false,
		plan = 0,
		char = nil,
		fr = 1 / 60,
		frames = 17,
		lead = nil,
		samples = {},
		fly = {},
		acc = nil,
		seen = nil,
		seenChar = nil,
		fedAt = -1e9,
		credit = 2,
		miss = 0,
		backupAt = 0,
		pairNext = false,
		baseFrames = 0,
		S = 0,
		sends = {},
		gaps = {},
		rejRun = 0,
		dMax = 0.16,
		expireAfter = 0.55,
		rtt = 0,
		shots = {},
		holdUntil = 0,
		resid = { arrow = 0.013, ball = -0.04 },
		residDef = { arrow = 0.013, ball = -0.04 },
		dLast = 0.02,
		cid = 0,
		feedCid = 0,
		feedAt = -1e9,
		feedSeen = {},
		cidSends = 0,
		viaOwn = false,
		own = { char = nil, last = nil, acc = -1e9, n = 0, drop = 0, cids = {}, targets = 0 },
	}

	local furyObs = { hitChar = nil, hitLast = nil }
	local furyLoop = { delays = {}, matchedFor = 0, dRef = 0.022, fallbackFor = 0 }

	local function furyObserve()
		local me = lplr.Character
		if me and me.Parent then
			local v = me:GetAttribute('LastSwordHitTime')
			if type(v) == 'number' then
				if furyObs.hitChar ~= me then
					furyObs.hitChar, furyObs.hitLast = me, v
				else
					furyObs.hitLast = v
				end
			end
		end
	end

	function furyLoop.ready(nowSrv)
		local last = kaLastSrv
		local since = nowSrv - last
		if last <= 0 or since > 0.6 then
			return true
		end
		local stamp = furyObs.hitLast
		local arrival
		if type(stamp) == 'number' and stamp >= last + 0.01 and stamp <= last + 0.35 then
			arrival = stamp
			if furyLoop.matchedFor ~= last then
				furyLoop.matchedFor = last
				local list = furyLoop.delays
				list[#list + 1] = stamp - last
				if #list > 24 then
					table.remove(list, 1)
				end
				if #list >= 8 then
					local sorted = table.clone(list)
					table.sort(sorted)
					furyLoop.dRef = math.clamp(sorted[math.max(1, math.floor(#sorted * 0.1))], 0.012, 0.045)
				end
			end
		elseif since >= 0.3 then
			arrival = last + 0.04
			if furyLoop.fallbackFor ~= last then
				furyLoop.fallbackFor = last
			end
		end
		if since < 0.19 or not arrival then
			return false
		end
		return nowSrv >= arrival + 0.2 + 0.006 - furyLoop.dRef
	end

	function hs.resume(frames, now)
		if hs.baseFrames ~= frames then
			hs.baseFrames = frames
			hs.frames = frames
			table.clear(hs.gaps)
		end
		local last = hs.sends[#hs.sends]
		if not last or now - last.t > 1.5 then
			hs.S = 0
			hs.rejRun = 0
			hs.holdUntil = 0
			hs.backupAt = 0
			table.clear(hs.sends)
			table.clear(hs.shots)
			table.clear(hs.fly)
		end
	end

	function hs.feedNote(now)
		hs.feedSeen[hs.cid] = true
		hs.feedCid = hs.cid
		hs.feedAt = now
		local old = hs.cid - 400
		if old > 0 and hs.feedSeen[old] then
			hs.feedSeen[old] = nil
		end
	end

	function hs.feedLive(now)
		return hs.feedCid == hs.cid and now - hs.feedAt <= 6
	end

	function hs.estimate(now)
		local samples = hs.samples
		while #samples > 0 and (now - samples[1].t > 20 or #samples > 24) do
			table.remove(samples, 1)
		end
		local fr = hs.fr
		if #samples == 0 then
			hs.lead = hs.lead or math.clamp(hs.rtt / 2 - fr * 0.5, 0.002, 0.5)
			return hs.lead
		end
		local values = table.create(#samples)
		for i, sample in samples do
			values[i] = sample.v
		end
		table.sort(values)
		local median = values[(#values + 1) // 2]
		local fastest, slowest
		local mean, count = 0, 0
		for _, v in values do
			if math.abs(v - median) <= fr * 1.25 then
				fastest = fastest or v
				slowest = v
				mean += v
				count += 1
			end
		end
		mean /= count
		local low, high = slowest - fr, fastest
		local lead = hs.lead or (low + high) / 2
		if high - low <= fr * 0.5 then
			lead = (low + high) / 2
		else
			lead = math.clamp(lead, low + fr * 0.25, high - fr * 0.25)
		end
		hs.lead = math.clamp(lead, 0.001, 0.6)
		return hs.lead
	end

	function hs.sample(v, now)
		local samples = hs.samples
		samples[#samples + 1] = { t = now, v = v }
		local n = #samples
		if hs.lead and n > 3 then
			local fr = hs.fr
			local side = 0
			local low, high = math.huge, -math.huge
			for i = n - 2, n do
				local offset = samples[i].v - hs.lead
				side += offset > fr * 1.75 and 1 or (offset < -fr * 0.75 and -1 or 0)
				low = math.min(low, samples[i].v)
				high = math.max(high, samples[i].v)
			end
			if math.abs(side) == 3 and high - low <= fr * 1.5 then
				for _ = 1, n - 3 do
					table.remove(samples, 1)
				end
				hs.lead = (low + high - fr) / 2
			end
		end
	end

	function hs.processed(v, now)
		local fly = hs.fly
		local lead = hs.lead or hs.rtt / 2
		local down = math.max(now - v, 0)
		local index, best
		for i, s in fly do
			if s.t <= v + 0.002 then
				local miss = math.abs(v - s.t - down)
				if not best or miss < best then
					index, best = i, miss
				end
			end
		end
		if not index then
			return
		end
		for i = 1, index - 1 do
			if fly[i].t <= v + 0.002 and math.abs(v - fly[i].t - down) <= best + 0.03 then
				index = i
				break
			end
		end
		local send = fly[index]
		for _ = 1, index do
			table.remove(fly, 1)
		end
		hs.fedAt = now
		local delta = v - send.t
		if delta > 1.5 then
			return
		end
		hs.sample(delta, now)
		local period = hs.frames * hs.fr
		local accepted = not hs.acc or v - hs.acc >= period - hs.fr * 0.5
		if not send.extra then
			local clean = accepted and (not hs.acc or v - hs.acc <= period + hs.fr * 0.5)
			hs.miss = hs.miss * 0.9 + (clean and 0 or 0.1)
		end
		if accepted then
			hs.acc = v
		end
	end

	function hs.nextSlot(now)
		local fr = hs.fr
		local period = hs.frames * fr
		local fly = hs.fly
		local stale = hs.rtt + 0.3
		while fly[1] and now - fly[1].t > stale do
			table.remove(fly, 1)
		end
		local base = hs.acc
		for _, s in fly do
			if not base or s.slot >= base + period - fr * 0.5 then
				base = s.slot
			end
		end
		return base and base + period
	end

	function hs.track(t, extra)
		local arrive = t + (hs.lead or hs.rtt / 2)
		local slot = arrive + hs.fr * 0.5
		if hs.acc then
			slot = hs.acc + math.ceil((arrive - hs.acc) / hs.fr - 0.05) * hs.fr
		end
		local fly = hs.fly
		fly[#fly + 1] = { t = t, slot = slot, extra = extra }
		if #fly > 8 then
			table.remove(fly, 1)
		end
	end

	function hs.onShot(t, kind, flight)
		local d = hs.dLast
		local shots = hs.shots
		for i = #shots, 1, -1 do
			if t - shots[i].t > 4 then
				table.remove(shots, i)
			end
		end
		local fl = math.max(flight or 0, 0)
		local exp = t + d + fl + hs.resid[kind]
		shots[#shots + 1] = { t = t, kind = kind, exp = exp, flight = fl, done = false }
		local hold = exp + 0.15 - d
		if hold > hs.holdUntil then
			hs.holdUntil = hold
		end
	end

	function hs.shadowed(t)
		for _, sh in hs.shots do
			if t >= sh.t - 0.06 and t <= sh.exp + 0.25 then
				return true
			end
		end
		return false
	end

	function hs.onSend(t, aim)
		hs.cidSends += 1
		hs.sends[#hs.sends + 1] =
			{ t = t, aim = aim, done = false, cid = hs.cid }
		if #hs.sends > 8 then
			table.remove(hs.sends, 1)
		end
		hs.track(t, false)
	end

	function hs.onBackup(t)
		local last = hs.sends[#hs.sends]
		if not last or last.bt then
			return
		end
		last.bt = t
		hs.track(t, true)
	end

	function hs.onStamp(stamp, now, blocked, attr)
		if not hs.viaOwn then
			hs.feedNote(now)
		end
		local d = hs.dLast
		local pm
		local pdev
		for _, sh in hs.shots do
			if not sh.done then
				local dev = math.abs(stamp - sh.exp)
				if dev < 0.07 and (not pdev or dev < pdev) then
					pm, pdev = sh, dev
				end
			end
		end
		if pm then
			local cand
			for i = #hs.sends, 1, -1 do
				local s = hs.sends[i]
				local dt = stamp - s.t
				if dt > hs.dMax then
					break
				end
				if not s.done and dt >= 0.006 then
					cand = s
					break
				end
			end
			local mdev = cand and math.abs(stamp - cand.t - d) or 1
			if pdev <= mdev then
				pm.done = true
				local def = hs.residDef[pm.kind]
				local r = stamp - pm.t - d - pm.flight
				hs.resid[pm.kind] = math.clamp(hs.resid[pm.kind] * 0.7 + r * 0.3, def - 0.06, def + 0.06)
				local hold = stamp + 0.15 - d
				for _, sh in hs.shots do
					if not sh.done then
						hold = math.max(hold, sh.exp + 0.15 - d)
					end
				end
				hs.holdUntil = hold
				return
			end
		end
		if stamp <= hs.S + 0.001 then
			return
		end
		if hs.S > 0 and stamp - hs.S < (hs.frames - 0.6) * hs.fr then
			return
		end
		local match
		for i = #hs.sends, 1, -1 do
			local s = hs.sends[i]
			local dt = stamp - s.t
			if dt > hs.dMax then
				break
			end
			if not s.done and dt >= 0.006 then
				match = s
				break
			end
		end
		if not match then
			return
		end
		match.done = true
		hs.rejRun = 0
		local sentAt = match.t
		if match.bt and stamp - match.bt >= 0.006 and math.abs(stamp - match.bt - d) < math.abs(stamp - sentAt - d) then
			sentAt = match.bt
		end

		if hs.S > 0 and match.aim and match.t - match.aim < 0.006 then
			local k = math.floor((stamp - hs.S) / hs.fr + 0.5)
			if k >= 12 and k <= 40 then
				hs.gaps[#hs.gaps + 1] = k
				if #hs.gaps > 24 then
					table.remove(hs.gaps, 1)
				end
				if #hs.gaps >= 12 then
					local low = 99
					local lowN = 0
					for _, g in hs.gaps do
						if g < low then
							low, lowN = g, 1
						elseif g == low then
							lowN += 1
						end
					end
					if low < hs.frames and low >= 14 and lowN >= 2 then
						hs.frames = low
					end
				end
			end
		end
		hs.S = stamp
	end

	function hs.expire(now)
		for _, sh in hs.shots do
			if not sh.done and now > sh.exp + 0.3 + hs.rtt then
				sh.done = true
			end
		end
		for _, s in hs.sends do
			if not s.done and now - s.t > hs.expireAfter then
				s.done = true
				hs.rejRun += 1
			end
		end
	end

	function hs.aim(now)
		local last = hs.sends[#hs.sends]
		local fr = hs.fr
		local lead = hs.estimate(now)
		local slot = hs.nextSlot(now)
		local aim
		if last and now - hs.fedAt > hs.rtt + 1.5 then
			aim = last.t + (hs.frames + 0.5) * fr
		elseif slot then
			aim = slot - fr * 0.3 - lead
		else
			aim = now
		end
		if last then
			aim = math.max(aim, last.t + 0.03)
		end
		if hs.holdUntil > aim and hs.holdUntil < aim + 0.6 then
			aim = hs.holdUntil
		end
		return aim
	end

	local function quantize240(value)
		return math.ceil(value / (1 / 240)) * (1 / 240)
	end

	local function setAttacking(on)
		ctx.Attacking = on
		getgenv().Attacking = on
	end

	local furyUtil = {}
	task.spawn(function()
		pcall(function()
			local ts = replicatedStorage.TS
			furyUtil.status = require(ts['status-effect']['status-effect-util']).StatusEffectUtil
			furyUtil.kind = require(ts['status-effect']['status-effect-type']).StatusEffectType
			furyUtil.mult = require(ts.balance['black-marketeer-balance']).BlackMarketeerBalance.FURY_POTION_ATTACK_SPEED_MULTIPLIER
		end)
	end)

	local function furyMultiplier()
		local character = lplr.Character
		if not character then
			return 1
		end
		local active
		if furyUtil.status and furyUtil.kind then
			local ok, result = pcall(function()
				return furyUtil.status:isActive(character, furyUtil.kind.FURY_POTION)
			end)
			if ok then
				active = result == true
			end
		end
		if active == nil then
			local expiry = character:GetAttribute('StatusEffect_fury_potion')
			if type(expiry) == 'number' then
				active = expiry > workspace:GetServerTimeNow()
			else
				active = expiry == true
			end
		end
		if not active then
			return 1
		end
		if type(furyUtil.mult) == 'number' and furyUtil.mult > 1 and furyUtil.mult < 2 then
			return 2 - furyUtil.mult
		end
		return 0.8
	end

	local liveSpeed
	do
		local steps = { [0] = 0.35, 0.32, 0.28, 0.25 }
		local util
		liveSpeed = function(sword, speed)
			local name = sword and sword.tool and sword.tool.Name
			if name == 'hero_scissor_sword' or name == 'villain_scissor_sword' then
				local ok, res = pcall(function()
					return ctx.bedwars.ScissorSwordController.comboHandler:getAttackSpeedFromComboCount()
				end)
				if ok and type(res) == 'number' and res > 0 then
					return res
				end
				return speed
			end
			if name ~= 'frosty_hammer' then
				return speed
			end
			if lplr:GetAttribute('HammerHitCount') == 0 then
				return 1
			end
			local level = lplr:GetAttribute('speed')
			if type(level) ~= 'number' then
				level = 0
			end
			if util == nil then
				local ok, res = pcall(function()
					return require(replicatedStorage.TS.games.bedwars.items['frosty-hammer']['frosty-hammer-util']).FrostyHammerUtil
				end)
				util = ok and type(res) == 'table' and res or false
			end
			if util then
				local ok, res = pcall(util.getAttackSpeed, level)
				if ok and type(res) == 'number' then
					return res
				end
			end
			return steps[level] or steps[0]
		end
	end

	local function getAttackDelay(meta, sword)
		local speed = liveSpeed(sword, meta.sword and meta.sword.attackSpeed or 0.3)
		local fury = furyMultiplier()
		if CustomHitReg and CustomHits and CustomHitReg.Enabled and fury >= 1 and CustomHits.Value < 36 then
			local interval = 10 / math.max(CustomHits.Value, 1)
			return quantize240(CustomHits.Value >= 33 and interval / 2 or interval)
		end
		if fury < 1 and math.abs(speed - 0.3) < 0.0001 then
			return 13.5 / 60
		end
		local base = speed == 0.3 and HIGH_SPACING or WeaponSpacing[speed] or speed + 0.03
		local spacing = base * ((HitTiming and tonumber(HitTiming.Value) or 49.55) / 100)
		if spacing > 0.1834 then
			spacing = base
		end
		if fury < 1 then
			return math.max(0.2, quantize240(spacing * fury))
		end
		return quantize240(spacing)
	end

	local function playSwingEffect(info)
		if LegitAura and LegitAura.Enabled then
			return
		end
		local fury = furyMultiplier()
		local swordMeta = type(info) == 'table' and type(info.sword) == 'table' and info.sword or nil
		local effectSpeed = (swordMeta and swordMeta.respectAttackSpeedForEffects and swordMeta.attackSpeed or 0.11) * fury
		local minDelay = fury < 1 and 0.25 or 0.1111111111111111
		AnimDelay = tick() + math.max(effectSpeed, minDelay)
		pcall(function()
			ctx.bedwars.SwordController:playSwordEffect(info, false)
			if type(info) == 'table' and info.displayName and info.displayName:find(' Scythe') then
				ctx.bedwars.ScytheController:playLocalAnimation()
			end
		end)
	end

	local function playFirstPersonSwing(info)
		if LegitAura and LegitAura.Enabled then
			return
		end
		AnimDelay = tick() + 0.1111111111111111
		pcall(function()
			local view = ctx.bedwars.ViewmodelController
			if not view:isVisible() then
				return
			end
			local meta = type(info) == 'table' and type(info.sword) == 'table' and info.sword or nil
			local list = meta and meta.firstPersonSwingAnimations
			local anim = ctx.bedwars.AnimationType.FP_SWING_SWORD
			if type(list) == 'table' and #list > 0 then
				fast.fpSwing = ((fast.fpSwing or 0) % #list) + 1
				anim = list[fast.fpSwing]
			end
			view:playAnimation(anim)
		end)
	end

	local function swingVisual(info, held)
		if Swing.Enabled or (fast.busy and LegitSwitch.Enabled) or AnimDelay >= tick() then
			return
		end
		if held and not (store.hand and store.hand.tool == held) then
			return
		end
		if fast.busy or os.clock() < (fast.hideUntil or 0) then
			playFirstPersonSwing(info)
			return
		end
		playSwingEffect(info)
		if vape.ThreadFix then
			setthreadidentity(8)
		end
	end

	local function shouldContinueSwinging()
		if not ContinueSwinging or not ContinueSwinging.Enabled then
			return false
		end
		if not ContinueSwingTime or lastTargetTime <= 0 then
			return false
		end
		return tick() - lastTargetTime <= ContinueSwingTime.Value
	end

	local function getAttackRemote()
		if AttackRemote then
			return AttackRemote
		end
		local now = os.clock()
		if now - attackRemoteAt < 1 then
			return nil
		end
		attackRemoteAt = now
		pcall(function()
			local names = getgenv().remotes or ctx.remotes
			AttackRemote = ctx.bedwars.Client:Get(names.AttackEntity).instance
		end)
		return AttackRemote
	end

	local kaTokens = 1
	local kaTokenAt = 0


	local kaBudget = getgenv().AeroKaBudget
	if type(kaBudget) ~= 'table' or type(kaBudget.log) ~= 'table' then
		kaBudget = { log = {}, head = 1, count = 0 }
		getgenv().AeroKaBudget = kaBudget
	end
	local function budgetUsed(now)
		while kaBudget.count > 0 and now - kaBudget.log[kaBudget.head] > 60 do
			kaBudget.log[kaBudget.head] = nil
			kaBudget.head += 1
			kaBudget.count -= 1
		end
		return kaBudget.count
	end

	local function budgetPush(now)
		kaBudget.log[kaBudget.head + kaBudget.count] = now
		kaBudget.count += 1
	end

	local function takeToken()
		local now = os.clock()
		kaTokens = math.min(kaTokens + (now - kaTokenAt) * 5, 2)
		kaTokenAt = now
		if kaTokens < 1 or budgetUsed(now) >= 285 then
			return false
		end
		kaTokens -= 1
		budgetPush(now)
		return true
	end

	local kaBackLog = {}
	local kaBackHead = 1
	local kaBackCount = 0
	local function budgetWorst(now)
		budgetUsed(now)
		local per = math.max((hs.frames or 17) * (hs.fr or 1 / 60), 0.15)
		local rate = 1.03 / per
		local log, head, count = kaBudget.log, kaBudget.head, kaBudget.count
		local worst = math.max(rate * 60, count)
		for i = 0, count - 1 do
			local delta = log[head + i] + 60 - now
			if delta > 0 then
				local v = count - i - 1 + rate * delta
				if v > worst then
					worst = v
				end
			end
		end
		return worst
	end

	local function takeBackup()
		local now = os.clock()
		if budgetUsed(now) >= 270 or budgetWorst(now) + 1 > 282 then
			return false
		end
		if kaPeriod < 0.1375 or hs.rtt >= 0.12 then
			while kaBackCount > 0 and now - kaBackLog[kaBackHead] > 60 do
				kaBackLog[kaBackHead] = nil
				kaBackHead += 1
				kaBackCount -= 1
			end
			if kaBackCount >= 275 - 30 / kaPeriod then
				return false
			end
			kaBackLog[kaBackHead + kaBackCount] = now
			kaBackCount += 1
		end
		budgetPush(now)
		hs.credit = math.max(hs.credit - 1, 0)
		return true
	end

	local function pairAllowed()
		local now = os.clock()
		return budgetUsed(now) < 268 and budgetWorst(now) + 2 <= 281
	end

	local function FireAttackRemote(weapon, entityInstance, selfPos, targetPos, reach)
		local remote = getAttackRemote()
		if not remote then
			return false
		end
		local delta = (targetPos - selfPos).Magnitude
		if delta < 0.01 then
			return false
		end
		local dir = CFrame.lookAt(selfPos, targetPos).LookVector
		local pos = selfPos + dir * math.max(delta - ((reach or SERVER_REACH + 0.001) - 0.05), 0)
		remote:FireServer({
			weapon = weapon,
			chargedAttack = { chargeRatio = 0 },
			entityInstance = entityInstance,
			validate = {
				raycast = {
					cameraPosition = { value = pos },
					cursorDirection = { value = dir },
				},
				targetPosition = { value = targetPos },
				selfPosition = { value = pos },
			},
		})
		return true
	end

	local function weaponInstance(tool)
		local cached = weaponCache[tool.Name]
		if cached and cached.Parent then
			return cached
		end
		local found
		pcall(function()
			local inv = replicatedStorage:FindFirstChild('Inventories')
			local mine = inv and inv:FindFirstChild(lplr.Name)
			found = mine and mine:FindFirstChild(tool.Name)
		end)
		if found then
			weaponCache[tool.Name] = found
			return found
		end
		return tool
	end

	local function isMeleeWeapon(toolName)
		if not toolName then
			return false
		end
		local lower = toolName:lower()
		if
			lower:find('hammer')
			or lower:find('tinker')
			or lower:find('chainsaw')
			or lower:find('sword')
			or lower:find('blade')
			or lower:find('scythe')
			or lower:find('dagger')
		then
			return true
		end
		local meta = ctx.bedwars.ItemMeta and ctx.bedwars.ItemMeta[toolName]
		return meta and meta.sword ~= nil
	end

	local kitChecks = {
		['Sophia'] = function()
			return isFrozen(nil, FROZEN_THRESHOLD)
		end,
		['Sigrid'] = function()
			return entitylib.isAlive and lplr.Character and lplr.Character:FindFirstChild('elk') ~= nil
		end,
	}

	local function kitBlocked()
		for _, check in kitChecks do
			local ok, res = pcall(check)
			if ok and res then
				return true
			end
		end
		return false
	end

	local function computeAttackData()
		if not entitylib.isAlive then
			return false
		end
		if MouseOnly and MouseOnly.Enabled and not inputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			return false
		end
		local casting = lplr:GetAttribute('IsCasting')
		if casting ~= nil and casting ~= false and casting ~= 0 and casting ~= '' then
			if casting == true then
				return false
			end
			if type(casting) == 'number' and casting > workspace:GetServerTimeNow() then
				return false
			end
		end
		if ctx.bedwars.SwordController and ctx.bedwars.SwordController.disableSwingState then
			return false
		end
		local stunned = lplr.Character and lplr.Character:GetAttribute('StunnedUntilTime')
		if stunned and stunned > workspace:GetServerTimeNow() then
			return false
		end
		if AttackCheck and AttackCheck.Enabled then
			if kitBlocked() then
				return false
			end
			if tick() - (store.silasAbilityTime or 0) < 2.2 then
				return false
			end
			if tick() - (store.terraStompTime or 0) < 0.7 then
				return false
			end
			if tick() - (store.terraKickTime or 0) < 0.5 then
				return false
			end
		end
		if ChatCheck and ChatCheck.Enabled and inputService:GetFocusedTextBox() then
			return false
		end
		if GUI and GUI.Enabled then
			if ctx.bedwars.AppController:isLayerOpen(ctx.bedwars.UILayers.MAIN) then
				return false
			end
			if vape.IsGuiOpen and vape:IsGuiOpen() then
				return false
			end
		end
		local sword = store.hand
		if not sword or not sword.tool or not isMeleeWeapon(sword.tool.Name) then
			if fast.busy or not (Limit and Limit.Enabled) then
				sword = store.tools.sword
			else
				sword = nil
			end
		end
		if not sword or not sword.tool then
			return false
		end
		local meta = ctx.bedwars.ItemMeta[sword.tool.Name]
		if not meta then
			return false
		end
		if Limit and Limit.Enabled then
			if not isMeleeWeapon(sword.tool.Name) or (ctx.bedwars.DaoController and ctx.bedwars.DaoController.chargingMaid) then
				return false
			end
		end
		if LegitAura and LegitAura.Enabled then
			local now = tick()
			local lastSwing = ctx.bedwars.SwordController and ctx.bedwars.SwordController.lastSwing
			local recentManual = type(lastSwing) == 'number' and now - lastSwing <= 0.25
			local recentAuto = (store.kaAutoSwingSerial or 0) > kaLastAutoSwing and now - (store.kaAutoSwingAt or 0) <= 0.25
			if not recentManual and not recentAuto then
				return false
			end
		end
		return sword, meta
	end

	local function getAttackData()
		local now = os.clock()
		if now - _adCacheTime < 0.02 and _adCacheSword then
			return _adCacheSword, _adCacheMeta
		end
		_adCacheTime = now
		local sword, meta = computeAttackData()
		_adCacheSword = sword
		_adCacheMeta = meta
		return sword, meta
	end

	local function resetSwordCooldown()
		if ctx.bedwars.SwordController then
			ctx.bedwars.SwordController.lastAttack = 0
			ctx.bedwars.SwordController.lastSwing = 0
			if ctx.bedwars.SwordController.lastChargedAttackTimeMap then
				for weaponName in pairs(ctx.bedwars.SwordController.lastChargedAttackTimeMap) do
					ctx.bedwars.SwordController.lastChargedAttackTimeMap[weaponName] = 0
				end
			end
		end
	end

	local function setSwingBuffer(on)
		pcall(function()
			local consts = require(replicatedStorage.TS.combat['combat-constant']).SwordsConstants
			if table.isfrozen(consts) and setreadonly then
				setreadonly(consts, false)
			end
			if on then
				if oldSwingBuffer == nil then
					oldSwingBuffer = consts.swordSwingBufferMultiplier
				end
				consts.swordSwingBufferMultiplier = 0
			elseif oldSwingBuffer ~= nil then
				consts.swordSwingBufferMultiplier = oldSwingBuffer
				oldSwingBuffer = nil
			end
		end)
	end

	local function withinAngle(v)
		if not AngleSlider or AngleSlider.Value >= 360 then
			return true
		end
		if not v or not v.RootPart then
			return false
		end
		local root = entitylib.character and entitylib.character.RootPart
		if not root then
			return true
		end
		local flatLV = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local facing = flatLV.Magnitude > 0.001 and flatLV.Unit or root.CFrame.RightVector
		local flat = (v.RootPart.Position - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude <= 1 then
			return true
		end
		return math.acos(math.clamp(facing:Dot(flat.Unit), -1, 1)) <= math.rad(AngleSlider.Value) / 2
	end

	local function preferAngle(list)
		if not AngleSlider or AngleSlider.Value >= 360 then
			return list
		end
		local inside = {}
		for _, v in list do
			if withinAngle(v) then
				inside[#inside + 1] = v
			end
		end
		return inside
	end

	local function inSight(v)
		if not Targets.Walls.Enabled then
			return true
		end
		local root = entitylib.character.RootPart
		return not entitylib.Wallcheck(root.Position, v.RootPart.Position, true, v)
	end

	local function inReach(v)
		local root = entitylib.character and entitylib.character.RootPart
		if not root or not v or not v.RootPart then
			return false
		end
		return (v.RootPart.Position - root.Position).Magnitude <= AttackRange.Value and inSight(v)
	end

	local function aliveTarget(v)
		if not v or not v.RootPart then
			return false
		end
		local char = v.Character
		if not char or not char.Parent then
			return false
		end
		if v.Health ~= nil and v.Health <= 0 then
			return false
		end
		return true
	end

	local droneSorts = {}
	local function droneLast(base)
		local cached = droneSorts[base]
		if not cached then
			cached = function(a, b)
				local aDrone = a.Entity ~= nil and a.Entity.Character ~= nil and collectionService:HasTag(a.Entity.Character, 'Drone')
				local bDrone = b.Entity ~= nil and b.Entity.Character ~= nil and collectionService:HasTag(b.Entity.Character, 'Drone')
				if aDrone ~= bDrone then
					return bDrone
				end
				return base(a, b)
			end
			droneSorts[base] = cached
		end
		return cached
	end

	local function targetSort()
		local base = droneLast(sortmethods[Sort.Value] or sortmethods['Distance'])
		local first = TargetFirst and TargetFirst.Value or 'sort method'
		if first == 'sort method' then
			return base
		end
		local key = first .. '|' .. tostring(Sort.Value)
		local cached = tierSorts[key]
		if not cached then
			local playersFirst = first == 'players first'
			cached = function(a, b)
				local aPlayer = a.Entity ~= nil and a.Entity.Player ~= nil
				local bPlayer = b.Entity ~= nil and b.Entity.Player ~= nil
				if aPlayer ~= bPlayer then
					return aPlayer == playersFirst
				end
				return base(a, b)
			end
			tierSorts[key] = cached
		end
		return cached
	end

	local function queryTargets(range)
		return entitylib.AllPosition({
			Range = range,
			Wallcheck = Targets.Walls.Enabled or nil,
			Part = 'RootPart',
			Players = Targets.Players.Enabled,
			NPCs = Targets.NPCs.Enabled,
			Limit = 5,
			Sort = targetSort(),
		})
	end

	local function gatherTargets()
		if gatherCache and (tick() - gatherAt) < 0.05 then
			return gatherCache[1], gatherCache[2]
		end
		local attackPlrs = queryTargets(AttackRange.Value)
		local swingPlrs = AttackRange.Value == SwingRange.Value and attackPlrs or queryTargets(SwingRange.Value)
		gatherCache = { swingPlrs, attackPlrs }
		gatherAt = tick()
		return swingPlrs, attackPlrs
	end

	local function resolveTarget()
		local v = store.KillauraTarget
		if aliveTarget(v) and inReach(v) then
			_graceTarget = v
			_graceUntil = tick() + 0.4
			return v
		end
		if _graceTarget and tick() < _graceUntil then
			local g = _graceTarget
			if aliveTarget(g) and inReach(g) then
				return g
			end
		end
		local now = tick()
		if (now - _fastAcqTime) < 0.03 and _fastAcqRes then
			if not (aliveTarget(_fastAcqRes) and inReach(_fastAcqRes)) then
				return nil
			end
			return _fastAcqRes
		end
		_fastAcqTime = now
		_fastAcqRes = nil
		_fastAcqRes = preferAngle(queryTargets(AttackRange.Value))[1]
		return _fastAcqRes
	end

	local function hasNewSwing()
		if not LegitAura or not LegitAura.Enabled then
			return true
		end
		local controller = ctx.bedwars.SwordController
		local swing = controller and controller.lastSwing or 0
		local serial = store.kaAutoSwingSerial or 0
		local manual = type(swing) == 'number' and swing > kaLastSwing and tick() - swing < 0.25
		local automatic = serial > kaLastAutoSwing and tick() - (store.kaAutoSwingAt or 0) < 0.25
		return manual or automatic
	end

	local ping = { at = 0, rtt = 0.1 }

	local function serverNow()
		return workspace:GetServerTimeNow()
	end

	local function rttNow()
		local now = os.clock()
		if now - ping.at > 0.25 then
			ping.at = now
			ping.rtt = math.clamp(lplr:GetNetworkPing() * 2, 0.01, 1)
		end
		return ping.rtt
	end

	local function fastId()
		local out = table.create(8)
		for i = 1, 8 do
			local n = math.random(1, #idChars)
			out[i] = idChars:sub(n, n)
		end
		return table.concat(out)
	end

	local function kindOn(kind)
		if kind == 'gloop' then
			return Gloops.Enabled
		end
		if kind == 'ball' then
			return Fireballs.Enabled
		end
		if kind == 'arrow' then
			return Arrows.Enabled
		end
		return false
	end

	local function gameCooldown(src)
		local cd = tonumber(src.fireDelaySec) or 0.7
		pcall(function()
			local ev = ctx.bedwars.ClientSyncEvents.ProjectileCooldownModifierCheck:fire(cd)
			if ev and type(ev.cooldown) == 'number' then
				cd = ev.cooldown
			end
		end)
		return cd
	end

	local function lastHitAt(ent, lat)
		local sv = serverNow()
		local stamp = ent.Character and ent.Character:GetAttribute('LastDamageTakenTime')
		if type(stamp) ~= 'number' or stamp > sv + 0.1 or stamp < sv - 2 then
			stamp = 0
		end
		local sent = kaLastRealSend > 0 and kaLastRealSend + lat or 0
		return math.max(stamp, sent)
	end

	local function fastList()
		local now = os.clock()
		if now - fast.listAt < 1 then
			return fast.list
		end
		fast.listAt = now
		table.clear(fast.list)
		local inv = store.inventory and store.inventory.inventory
		if not inv then
			return fast.list
		end
		for _, item in inv.items do
			local itype = item.itemType
			local meta = ctx.bedwars.ItemMeta[itype]
			local src = meta and meta.projectileSource
			if src and src.projectileType then
				local kind
				if itype == 'glue_projectile' then
					kind = 'gloop'
				elseif itype:find('fireball') then
					kind = 'ball'
				elseif src.ammoItemTypes and table.find(src.ammoItemTypes, 'arrow') then
					kind = 'arrow'
				else
					kind = 'kit'
				end
				if kindOn(kind) then
					local ammo
					if src.ammoItemTypes then
						for _, want in src.ammoItemTypes do
							for _, have in inv.items do
								if have.itemType == want then
									ammo = want
									break
								end
							end
							if ammo then
								break
							end
						end
					end
					if ammo or not src.ammoItemTypes then
						local ok, ptype = pcall(src.projectileType, ammo)
						local pm = ok and ptype and ctx.bedwars.ProjectileMeta[ptype]
						if pm and pm.launchVelocity and ((kind ~= 'arrow' and kind ~= 'kit') or pm.combat) then
							table.insert(fast.list, {
								item = item,
								id = itype,
								ammo = ammo,
								ptype = ptype,
								pm = pm,
								src = src,
								kind = kind,
								dmg = pm.combat and tonumber(pm.combat.damage) or 0,
							})
						end
					end
				end
			end
		end
		table.sort(fast.list, function(a, b)
			if a.kind ~= b.kind then
				return kindRank[a.kind] < kindRank[b.kind]
			end
			if a.dmg ~= b.dmg then
				return a.dmg > b.dmg
			end
			return a.id < b.id
		end)
		return fast.list
	end

	local peekSpots = function(up, side)
		return {
			up * 0.8,
			up * -0.8,
			side * 0.9,
			side * -0.9,
			up * 1.6,
			up * -1.6,
			side * 0.9 + up * 1.2,
			side * -0.9 + up * 1.2,
			up * 2.1,
			up * -2.4,
			side * 0.9 - up * 1.2,
			side * -0.9 - up * 1.2,
		}
	end

	local function fastAim(e, ent, root)
		local pm, src = e.pm, e.src
		local gravity = tonumber(pm.gravitationalAcceleration)
		if gravity == nil then
			gravity = 196.2
		end
		if gravity < 1 then
			gravity = 0
		end
		local maxCharge = tonumber(src.maxStrengthChargeSec) or 0
		local pct = AutoCharge.Enabled and math.clamp(ChargeRate.Value / 100, 0, 1) or 0
		local draw = maxCharge * pct
		local multi = tonumber(src.multiShotChargeTime)
		if multi and maxCharge > 0 and pct >= 1 then
			draw = math.max(draw, multi)
		end
		local minScalar = tonumber(src.minStrengthScalar) or 1
		local ratio = maxCharge > 0 and math.clamp(draw / maxCharge, 0, 1) or 1
		local over
		if pm.getProjectileOverridesFunction then
			local okOver, gotOver = pcall(pm.getProjectileOverridesFunction, lplr)
			over = okOver and type(gotOver) == 'table' and gotOver or nil
		end
		local baseSpeed = over and tonumber(over.launchVelocityOverride) or tonumber(pm.launchVelocity) or 100
		local speed = baseSpeed * (minScalar + (1 - minScalar) * ratio)
		local eroot = ent.RootPart
		local hip = ent.HipHeight or 2
		local origin = root.Position + Vector3.new(0, 1.5, 0)
		local now = os.clock()
		if fast.noPath and fast.noPath.ent == ent and fast.noPath.id == e.id and now < fast.noPath.till then
			return nil
		end
		local map = workspace:FindFirstChild('Map')
		if map then
			fast.ray.FilterType = Enum.RaycastFilterType.Include
			fast.ray.FilterDescendantsInstances = { map }
		else
			fast.ray.FilterType = Enum.RaycastFilterType.Exclude
			fast.ray.FilterDescendantsInstances = { lplr.Character, ctx.gameCamera, ent.Character }
		end
		local base = eroot.Position + Vector3.new(0, hip * 0.15, 0)
		if e.kind == 'gloop' then
			base = eroot.Position + Vector3.new(0, -hip * 0.6, 0)
		elseif e.kind == 'ball' then
			base = splashAimPoint(eroot, hip) or (eroot.Position + Vector3.new(0, -hip * 0.8, 0))
		elseif e.id:find('headhunter') then
			local head = ent.Character and ent.Character:FindFirstChild('Head')
			if head then
				base = head.Position
			end
		end
		local bow = ctx.bedwars.BowConstantsTable or {}
		local rx = bow.RelX or 0.8
		local ry = bow.RelY or -0.6
		local rz = bow.RelZ or 0
		local rel = src.relativeOverride
		if type(rel) == 'table' then
			rx, ry, rz = rel.relX or 0, rel.relY or 0, rel.relZ or 0
		end
		local tvel = getTargetVelocity(ent, e.ptype)
		local usedVel = tvel
		if e.kind == 'ball' and typeof(tvel) == 'Vector3' then
			usedVel = Vector3.new(tvel.X * BALL_VEL, tvel.Y, tvel.Z * BALL_VEL)
		end
		local shot = {
			plr = ent,
			origin = origin,
			speed = speed,
			gravity = gravity,
			velocity = usedVel,
			playerGravity = getTargetGravity(ent),
			rayCheck = fast.ray,
			rx = rx,
			ry = ry,
			rz = rz,
		}
		local life = tonumber(pm.predictionLifetimeSec) or tonumber(pm.lifetimeSec) or 3
		local calc, flight, spawn = solveShot(shot, base)
		if not (calc and flight) or flight > life then
			return nil
		end
		local pointUsed = base
		local function clear(c, f, s)
			return prediction.IsTrajectoryClear(s, (c - origin).Unit * speed, gravity, f * 0.97, fast.ray)
		end
		if (e.kind == 'arrow' or e.kind == 'kit') and not clear(calc, flight, spawn) then
			local los = (base - origin) * Vector3.new(1, 0, 1)
			local side = los.Magnitude > 0.01 and Vector3.new(-los.Z, 0, los.X).Unit or Vector3.new(1, 0, 0)
			local spots = peekSpots(Vector3.new(0, 1, 0), side)
			local cached = fast.peek
			if cached and cached.ent == ent and now - cached.at < 0.4 then
				table.insert(spots, 1, cached.off)
			end
			local found
			for _, off in spots do
				local c3, f3, s3 = solveShot(shot, base + off)
				if c3 and f3 and f3 <= life and clear(c3, f3, s3) then
					calc, flight, found = c3, f3, off
					pointUsed = base + off
					break
				end
			end
			if not found then
				fast.noPath = { ent = ent, id = e.id, till = now + 0.15 }
				return nil
			end
			fast.peek = { ent = ent, off = found, at = now }
		end
		return {
			dir = (calc - origin).Unit,
			speed = speed,
			flight = flight,
			drawSec = draw,
			origin = origin,
			selfPos = root.Position,
			point = pointUsed,
			peeked = pointUsed ~= base,
			calc = calc,
			grav = gravity,
			life = life,
			pgrav = shot.playerGravity,
			rawVel = tvel,
			velScale = usedVel ~= tvel and BALL_VEL or 1,
			off = pointUsed - eroot.Position,
		}
	end

	local function remoteName(key, fallback)
		local name = ctx.remotes[key]
		return type(name) == 'string' and name ~= '' and name or fallback
	end

	function fast.leadNow()
		return math.max(fast.lead - (os.clock() - (fast.leadAt or 0)) * 0.02, 0)
	end

	local function shotLead()
		return math.clamp(math.max(rttNow() / 2 + 0.055, fast.leadNow()), 0.075, 0.25)
	end

	function fast.pendState(now)
		local oldest
		for id, at in fast.pend do
			if now - at > 30 then
				fast.pend[id] = nil
			elseif not oldest or at < oldest then
				oldest = at
			end
		end
		if not oldest then
			fast.probeN = 0
			return nil
		end
		if now - oldest > math.max(1, rttNow() * 3 + 0.4) then
			if fast.probeN > 0 and now - fast.probeAt < math.min(3 * 2 ^ (fast.probeN - 1), 12) then
				return 'hold'
			end
			return 'probe'
		end
		return nil
	end

	local function fastDone(e, res, localProj, ent, gen)
		local current = gen == nil or gen == fast.gen
		if current then
			fast.acc = fast.acc * 0.9 + (type(res) == 'table' and res.accepted == true and 0.1 or 0)
		end
		if type(res) == 'table' and res.accepted == true then
			if current then
				if e.kind == 'gloop' and ent and ent.Character then
					fast.glue[ent.Character] = os.clock()
				end
				fast.rej[e.id] = nil
				fast.lead = math.max(fast.leadNow() - 0.01, 0)
				fast.leadAt = os.clock()
			end
			if typeof(res.model) == 'Instance' then
				pcall(function()
					res.model.Parent = replicatedStorage
				end)
			end
			local sound = e.src.launchSound
			sound = current and sound and sound[math.random(1, #sound)] or nil
			if sound and ctx.bedwars.SoundManager then
				pcall(function()
					ctx.bedwars.SoundManager:playSound(sound)
				end)
			end
			return
		end
		if localProj and localProj.Parent then
			pcall(function()
				localProj:Destroy()
			end)
		end
		if not current then
			return
		end
		local strikes = (fast.rej[e.id] or 0) + 1
		fast.rej[e.id] = strikes
		fast.lead = math.min(shotLead() + 0.015, 0.25)
		fast.leadAt = os.clock()
		fast.ready[e.id] = math.max(fast.ready[e.id] or 0, os.clock() + math.min(0.6 * 2 ^ (strikes - 1), 2))
	end

	local function sendEquip(item)
		fast.sw[#fast.sw + 1] = os.clock()
		task.spawn(function()
			pcall(function()
				ctx.bedwars.Client:Get(remoteName('EquipItem', 'SetInvItem')):CallServerAsync({ hand = item }):timeout(0.4):await()
			end)
		end)
	end

	local function equip(hand, tool, waitSec)
		if LegitSwitch.Enabled and hand then
			if store.hand and store.hand.tool == tool then
				return os.clock(), true
			end
			local slot = getHotbar(tool)
			if slot ~= nil then
				fast.sw[#fast.sw + 1] = os.clock()
				local began = os.clock()
				local selected = store.inventory.hotbarSlot
				ctx.bedwars.Store:dispatch({ type = 'InventorySelectHotbarSlot', slot = slot })
				local limit = os.clock() + (waitSec or 0.25)
				while hand.Value ~= tool and os.clock() < limit do
					runService.Heartbeat:Wait()
				end
				if hand.Value == tool then
					fast.ack = (fast.ack or 0.1) * 0.7 + math.min(os.clock() - began, 0.25) * 0.3
					return os.clock(), true
				end
				if selected ~= slot and store.inventory.hotbarSlot == slot then
					return os.clock(), false
				end
			end
		end
		sendEquip(tool)
		return os.clock(), false
	end

	local function alignDelay(ent, lat, landIn)
		local ref = lastHitAt(ent, lat)
		if ref <= 0 then
			return 0
		end
		local gap = serverNow() + landIn - ref
		if gap >= 0.12 then
			return 0
		end
		return math.min(0.12 - gap + 0.01, 0.2)
	end

	local function playFireAnimation(src)
		local first = src.firstPerson and src.firstPerson.fireAnimation
		local third = src.thirdPerson and src.thirdPerson.fireAnimation
		if first and first ~= 0 then
			pcall(function()
				ctx.bedwars.ViewmodelController:playAnimation(first, { fadeTime = 0.12 })
			end)
		end
		if third and third ~= 0 then
			pcall(function()
				ctx.bedwars.GameAnimationUtil:playAnimation(lplr, third)
			end)
		end
	end

	local function launchShot(e, tool, aim, real, ent)
		local shotId = fastId()
		local launch = { shotId = fastId(), drawDurationSec = aim.drawSec }
		local vel = aim.dir * aim.speed
		local localProj
		if real then
			playFireAnimation(e.src)
		end
		pcall(function()
			localProj = ctx.bedwars.ProjectileController:createLocalProjectile(
				e.src,
				e.ammo,
				e.ptype,
				aim.origin,
				shotId,
				vel,
				launch,
				nil,
				nil,
				tool
			)
		end)
		fast.ready[e.id] = os.clock() + gameCooldown(e.src) + 0.03
		fast.lastShot = os.clock()
		local timeArg = serverNow() - 0.045
		if hs.on and not kaFuryActive and (e.kind == 'arrow' or e.kind == 'ball') then
			pcall(hs.onShot, timeArg + 0.045, e.kind, aim.flight)
		end
		task.spawn(function()
			local gen = fast.gen
			local sentAt = os.clock()
			fast.pendN += 1
			local pendId = fast.pendN
			fast.pend[pendId] = sentAt
			local ok, res = pcall(function()
				if aim.fire then
					return aim.fire:InvokeServer(tool, e.ammo, e.ptype, aim.origin, aim.selfPos, vel, shotId, launch, timeArg)
				end
				return ctx.bedwars.Client
					:Get(remoteName('FireProjectile', 'ProjectileFire'))
					:CallServer(tool, e.ammo, e.ptype, aim.origin, aim.selfPos, vel, shotId, launch, timeArg)
			end)
			fast.pend[pendId] = nil
			fastDone(e, ok and res or nil, localProj, ent, gen)
		end)
	end

	local function tripAlive(gen, ent)
		return fast.gen == gen and Killaura.Enabled and FastHits.Enabled and entitylib.isAlive and not hs.wasDown and aliveTarget(ent)
	end

	local function pinHand()
		if fast.busy and LegitSwitch.Enabled then
			return
		end
		local held = store.hand and store.hand.tool
		local char = lplr.Character
		local hand = char and char:FindFirstChild('HandInvItem')
		if not (held and hand) or hand.Value == held then
			fast.pinMiss = 0
			return
		end
		fast.pinMiss += 1
		if fast.pinMiss >= (LegitSwitch.Enabled and 6 or 2) then
			fast.pinMiss = 0
			hand.Value = held
		end
	end

	local function burstEquip(remote, item)
		fast.sw[#fast.sw + 1] = os.clock()
		task.spawn(function()
			pcall(function()
				remote:InvokeServer({ hand = item })
			end)
		end)
	end

	local function fastBurst(e, ent)
		local tool = e.item.tool
		local root = entitylib.character and entitylib.character.RootPart
		local back = store.hand and store.hand.tool
		if back == tool or not (back and back.Parent) then
			back = store.tools and store.tools.sword and store.tools.sword.tool
		end
		if not (root and tool and tool.Parent and back and back.Parent and getHotbar(tool) ~= nil) then
			return
		end
		local got, remote, fire = pcall(function()
			return ctx.bedwars.Client:Get(remoteName('EquipItem', 'SetInvItem')).instance,
				ctx.bedwars.Client:Get(remoteName('FireProjectile', 'ProjectileFire')).instance
		end)
		if not (got and typeof(remote) == 'Instance' and typeof(fire) == 'Instance') then
			return
		end
		if not (Killaura.Enabled and FastHits.Enabled) then
			return
		end
		local aim = fastAim(e, ent, root)
		if not aim then
			fast.skip[e.id] = os.clock() + 0.5
			return
		end
		aim.fire = fire
		fast.tripN = (fast.tripN or 0) + 1
		fast.tripCur = fast.tripN
		fast.pinUntil = os.clock() + rttNow() + 0.25
		burstEquip(remote, tool)
		local ok, err = pcall(launchShot, e, tool, aim, false, ent)
		burstEquip(remote, back)
		fast.endAt = os.clock()
		if not ok then
			ctx.core.diagnostics:report('runtime', 'Killaura', err, 'fast hits shot')
		end
		local gen = fast.gen
		task.delay(rttNow() + 0.3, function()
			if fast.gen ~= gen or fast.busy then
				return
			end
			local pub = lplr.Character and lplr.Character:FindFirstChild('PublicHandInvItem')
			local held = store.hand and store.hand.tool
			if pub and pub.Value and held and pub.Value.Name ~= held.Name then
				sendEquip(held)
			end
		end)
	end

	local function fastSend(trip, ent)
		if not LegitSwitch.Enabled then
			fastBurst(trip[1], ent)
			return
		end
		local gen = fast.gen
		local slotRef = fast.slotRef
		fast.slotRef = nil
		fast.busy = true
		fast.busyAt = os.clock()
		local began = fast.busyAt
		fast.pinUntil = math.huge
		fast.tripN = (fast.tripN or 0) + 1
		local tripId = fast.tripN
		fast.tripCur = tripId
		task.spawn(function()
			local char = lplr.Character
			local hand = char and char:FindFirstChild('HandInvItem')
			local back = store.hand and store.hand.tool
			local usedTools = {}
			for _, e in trip do
				usedTools[e.item.tool] = true
				if e.item.tool == back then
					back = nil
				end
			end
			if not (back and back.Parent) then
				back = store.tools and store.tools.sword and store.tools.sword.tool
			end
			local switched = false
			pcall(function()
				for _, e in trip do
					if not tripAlive(gen, ent) then
						break
					end
					local tool = e.item.tool
					if tool and tool.Parent and kindOn(e.kind) and getHotbar(tool) ~= nil then
						local sentAt, real = equip(hand, tool)
						switched = true
						local left = (real and 0.02 or shotLead()) - (os.clock() - sentAt)
						if left > 0 then
							task.wait(left)
						end
						local toReady = (fast.ready[e.id] or 0) - os.clock()
						if toReady > 0 then
							task.wait(toReady)
						end
						local root = entitylib.character and entitylib.character.RootPart
						local aim = root and tripAlive(gen, ent) and fastAim(e, ent, root)
						if aim and slotRef and (e.kind == 'arrow' or e.kind == 'ball') then
							local slot = slotRef + 0.185 - math.max(aim.flight or 0, 0) - hs.resid[e.kind]
							local limit = os.clock() + 0.15
							local hb = 1 / 60
							while serverNow() + hb * 0.5 < slot and os.clock() < limit and tripAlive(gen, ent) do
								hb = math.clamp(runService.Heartbeat:Wait(), 0.004, 0.04)
							end
							aim = fastAim(e, ent, root) or aim
						elseif aim and (e.kind == 'arrow' or e.kind == 'kit') then
							local lat = rttNow() / 2
							local extra = alignDelay(ent, lat, lat + aim.flight)
							if extra > 0.005 then
								task.wait(extra)
								aim = fastAim(e, ent, root) or aim
							end
						end
						if not aim then
							fast.skip[e.id] = os.clock() + 0.5
						elseif tripAlive(gen, ent) then
							launchShot(e, tool, aim, real, ent)
							task.wait(fast.hold)
						end
					end
				end
			end)
			if switched then
				local want = back
				local held = store.hand and store.hand.tool
				if not LegitSwitch.Enabled and held and held.Parent and held ~= want then
					want = held
				end
				if want and want.Parent then
					pcall(equip, hand, want, 0.1)
				end
				task.delay(rttNow() + 0.3, function()
					if fast.gen ~= gen or fast.busy then
						return
					end
					local cur = store.hand and store.hand.tool
					if want and want.Parent and cur and cur ~= want and usedTools[cur] then
						pcall(equip, hand, want)
						return
					end
					local pub = lplr.Character and lplr.Character:FindFirstChild('PublicHandInvItem')
					local now = store.hand and store.hand.tool
					if pub and pub.Value and now and pub.Value.Name ~= now.Name then
						sendEquip(now)
					end
				end)
			end
			local current = fast.tripCur == tripId
			if current then
				fast.pinUntil = os.clock() + rttNow() + 0.25
				fast.hideUntil = os.clock() + 0.06
			end
			if fast.gen == gen then
				if current then
					fast.busy = false
					fast.endAt = os.clock()
					fast.at = os.clock() + 0.1
				end
			end
		end)
	end

	local function probeAim(e, ent, root)
		local cache = fast.probe
		if not cache then
			cache = {}
			fast.probe = cache
		end
		local now = os.clock()
		local old = cache[e.id]
		if old and old.ent == ent and now - old.at < 0.05 then
			return old.ok
		end
		local found = fastAim(e, ent, root)
		local ok = found ~= nil
		cache[e.id] = { ent = ent, at = now, ok = ok, flight = found and found.flight or nil }
		return ok
	end

	local function probeFlight(e)
		local c = fast.probe and fast.probe[e.id]
		return c and c.flight or nil
	end

	local function swordDamage()
		local sw = store.tools and store.tools.sword
		local meta = sw and ctx.bedwars.ItemMeta[sw.itemType]
		return meta and meta.sword and tonumber(meta.sword.damage) or 0
	end

	local function tripWorth(e)
		if e.kind ~= 'arrow' or (e.dmg or 0) <= 0 then
			return true
		end
		local sd = swordDamage()
		if sd <= 0 then
			return true
		end
		if kaLastRealSend <= 0 or serverNow() - kaLastRealSend > 0.5 then
			return true
		end
		local lead = LegitSwitch.Enabled and ((fast.ack or 0.1) + 0.03) or shotLead()
		local cost = math.clamp((lead + 0.1) / 0.283 - 0.35, 0.18, 1)
		local acc = fast.acc
		if acc < 0.9 then
			acc += (0.9 - acc) * math.min((os.clock() - (fast.lastShot or 0)) / 8, 1)
		end
		local worth = e.dmg * acc >= cost * sd * 0.85
		return worth
	end

	local function fireFast(ent)
		local callNow = os.clock()
		if callNow - (fast.lastCall or 0) > 1 then
			fast.engageAt = serverNow()
		end
		fast.lastCall = callNow
		if hs.wasDown then
			return
		end
		if kaLastRealSend <= 0 then
			local firstAt = os.clock()
			fast.noSendSince = fast.noSendSince or firstAt
			if firstAt - fast.noSendSince < 1.5 then
				return
			end
		else
			fast.noSendSince = nil
		end
		if kaLastRealSend ~= fast.seenSend then
			if kaLastRealSend - (fast.seenSend or 0) > 3 then
				fast.engageAt = kaLastRealSend
			end
			fast.seenSend = kaLastRealSend
		end
		local now = os.clock()
		if fast.busy and now - fast.busyAt > 2.5 then
			fast.busy = false
		end
		if LegitSwitch.Enabled and kaSeq == fast.seqAtTrip and now - (fast.endAt or 0) < 0.6 then
			return
		end
		if fast.busy or now < fast.at then
			return
		end
		if fast.engageAt and serverNow() - fast.engageAt < 0.35 then
			return
		end
		local pendState = fast.pendState(now)
		if pendState == 'hold' then
			return
		end
		local waiting = pendState == 'probe'
		local root = entitylib.character and entitylib.character.RootPart
		local eroot = ent.RootPart
		if not (root and eroot and ent.Character) then
			return
		end
		local list = fastList()
		if #list == 0 then
			fast.at = now + 0.5
			return
		end
		local cutoff = now - 60
		while fast.sw[1] and fast.sw[1] < cutoff do
			table.remove(fast.sw, 1)
		end
		if #fast.sw >= 480 then
			return
		end
		local dist = (eroot.Position - root.Position).Magnitude
		local groundedUntil = ent.Character:GetAttribute('StatusEffect_grounded')
		local glued = type(groundedUntil) == 'number' and groundedUntil > serverNow() + 0.15
		if not glued then
			local slow = ent.Character:GetAttribute('GlueSlow')
			glued = slow ~= nil and slow ~= 0 and slow ~= false
		end
		if not glued then
			local at = fast.glue[ent.Character]
			if at and os.clock() - at < 1 then
				glued = true
			end
		end
		local trip = {}
		local picked = {}
		local soonest = math.huge
		for _, e in list do
			if not picked[e.kind] and kindOn(e.kind) and now >= (fast.skip[e.id] or 0) then
				local usable = true
				if getHotbar(e.item.tool) == nil then
					usable = false
				elseif e.kind == 'gloop' then
					usable = not glued and dist <= 45
				elseif e.kind == 'ball' then
					usable = dist <= 60 and (ent.Player ~= nil or Targets.NPCs.Enabled)
				end
				if usable then
					local left = (fast.ready[e.id] or 0) - now
					if left > (LegitSwitch.Enabled and shotLead() or 0) then
						soonest = math.min(soonest, left)
					elseif probeAim(e, ent, root) then
						picked[e.kind] = true
						table.insert(trip, e)
					else
						fast.skip[e.id] = now + 0.15
					end
				end
			end
		end
		if #trip == 0 then
			fast.holdSince = nil
			return
		end
		fast.holdSince = nil
		local hitE
		for _, e in trip do
			if e.kind == 'arrow' then
				hitE = e
				break
			end
		end
		if not hitE then
			for _, e in trip do
				if e.kind == 'ball' then
					hitE = e
					break
				end
			end
		end
		if hitE then
			trip = { hitE }
		end
		for i = #trip, 1, -1 do
			if LegitSwitch.Enabled and not tripWorth(trip[i]) then
				table.remove(trip, i)
			end
		end
		if #trip == 0 then
			fast.at = now + 0.25
			return
		end
		local swordNow = serverNow()
		fast.slotRef = nil
		if not LegitSwitch.Enabled then
			fast.slotRef = nil
			local ref = kaLastRealSend
			if hitE and trip[1] == hitE and hs.on and ref > 0 and swordNow - ref < 0.6 then
				local flight = probeFlight(hitE)
				if flight == nil then
					return
				end
				local slot = ref + (kaFuryActive and 0.15 or 0.185) - math.max(flight, 0) - hs.resid[hitE.kind]
				if swordNow < slot - 0.012 or swordNow > slot + (kaFuryActive and 0.03 or 0.05) then
					return
				end
			end
		elseif hitE and trip[1] == hitE then
			local ref = kaLastRealSend
			if hs.on and not kaFuryActive and ref > 0 and swordNow - ref < 0.6 then
				local flight = probeFlight(hitE)
				if flight == nil then
					return
				end
				local slot = ref + 0.185 - math.max(flight, 0) - hs.resid[hitE.kind]
				local lead0 = LegitSwitch.Enabled and ((fast.ack or 0.1) + 0.03) or shotLead()
				local ideal = math.max(slot - lead0 - 0.01, ref + 0.012)
				if swordNow < ideal - 0.004 or swordNow > ideal + 0.07 then
					return
				end
				fast.slotRef = ref
			end
		elseif kaLastRealSend > 0 and swordNow - kaLastRealSend < 1 then
			local length = #trip * (shotLead() + fast.hold) + 0.01
			local late = length - (kaLastSrv + kaPeriod - swordNow)
			if late > math.max(0.06, length - kaPeriod + 0.03) then
				return
			end
		end
		if waiting then
			fast.probeAt = now
			fast.probeN += 1
		end
		if not pairAllowed() then
			return
		end
		budgetPush(os.clock())
		fast.seqAtTrip = kaSeq
		fast.at = now + 0.1
		targetinfo.Targets[ent] = tick() + 1
		fastSend(trip, ent)
	end

	local function healHand()
		if hs.rejRun < 3 or hs.wasDown or fast.busy then
			return
		end
		local now = os.clock()
		if now < (fast.healAt or 0) or now - (fast.lastShot or 0) > 4 then
			return
		end
		local sword = store.tools and store.tools.sword
		local tool = sword and sword.tool
		if not (tool and tool.Parent) then
			return
		end
		if not hs.feedLive(serverNow()) then
			if now >= (fast.healNoteAt or 0) then
				fast.healNoteAt = now + 1.5
			end
			return
		end
		fast.healAt = now + 1.5
		fast.at = math.max(fast.at or 0, now + 0.6)
		sendEquip(tool)
	end

	local function handWatchdog()
		if fast.busy then
			fast.wdAt = nil
			return
		end
		local now = os.clock()
		if now < (fast.wdNext or 0) then
			return
		end
		fast.wdNext = now + 0.1
		local char = lplr.Character
		local pub = char and char:FindFirstChild('PublicHandInvItem')
		local held = store.hand and store.hand.tool
		if not (pub and held and held.Parent) or (pub.Value and pub.Value.Name == held.Name) then
			fast.wdAt = nil
			return
		end
		fast.wdAt = fast.wdAt or now
		if now - fast.wdAt >= rttNow() + 0.25 and now - (fast.wdSent or 0) >= 0.6 then
			fast.wdSent = now
			sendEquip(held)
		end
	end

	local function resetFast()
		fast.gen = fast.gen + 1
		fast.tripCur = nil
		fast.busy = false
		fast.at, fast.listAt, fast.holdSince = 0, 0, nil
		fast.noSendSince = nil
		fast.wdAt = nil
		fast.pinUntil, fast.pinMiss = 0, 0
		fast.peek, fast.noPath = nil, nil
		table.clear(fast.ready)
		table.clear(fast.rej)
		table.clear(fast.skip)
		table.clear(fast.sw)
		table.clear(fast.pend)
		fast.probeAt = 0
		fast.probeN = 0
	end

	function hs.ownPoll(nowSrv)
		local own = hs.own
		local me = lplr.Character
		if not (me and me.Parent) then
			return
		end
		local v = me:GetAttribute('LastSwordHitTime')
		if type(v) ~= 'number' then
			return
		end
		if own.char ~= me then
			own.char, own.last, own.acc = me, v, -1e9
			return
		end
		if v == own.last then
			return
		end
		own.last = v
		if v - own.acc < hs.frames * hs.fr - 0.004 then
			own.drop += 1
			return
		end
		own.acc = v
		local need = 4
		if next(hs.feedSeen) == nil and own.targets >= 2 then
			need = 1
		end
		if hs.cidSends < need or hs.feedLive(nowSrv) then
			return
		end
		own.n += 1
		if not own.cids[hs.cid] then
			own.targets += 1
		end
		own.cids[hs.cid] = true
		local old = hs.cid - 400
		if old > 0 and own.cids[old] then
			own.cids[old] = nil
		end
		hs.viaOwn = true
		hs.onStamp(v, nowSrv, os.clock() - (fast.lastShot or 0) < 0.8, 'me')
		hs.viaOwn = false
	end

	function hs.serverPoll(nowSrv)
		local me = lplr.Character
		if not (me and me.Parent) then
			return
		end
		local v = me:GetAttribute('LastSwordHitTime')
		if hs.seenChar ~= me then
			hs.seenChar, hs.seen, hs.acc = me, v, nil
			return
		end
		if type(v) ~= 'number' or v == hs.seen then
			return
		end
		hs.seen = v
		hs.processed(v, nowSrv)
	end

	local hsSeen = setmetatable({}, { __mode = 'k' })
	local function hsPoll(nowSrv)
		local char = hs.char
		if not (char and char.Parent) then
			return
		end
		local stamp = char:GetAttribute('LastDamageTakenTime')
		if type(stamp) ~= 'number' then
			return
		end
		local prev = hsSeen[char]
		hsSeen[char] = stamp
		if prev == nil then
			return
		end
		if stamp == prev then
			return
		end
		local by = char:GetAttribute('LastDamagedByUser')
		if by ~= nil and by ~= lplr.UserId then
			return
		end
		hs.onStamp(stamp, nowSrv, os.clock() - (fast.lastShot or 0) < 0.8, by == lplr.UserId and 'me' or 'none')
	end

	local function hsStep(nowSrv, dt, fury)
		if fury then
			furyObserve()
		end
		local furyFrames = fury and math.abs(kaPeriod - 13.5 / 60) < 0.001 and 13
		if not furyFrames and (fury or kaPeriod > 0.1834) then
			hs.on = false
			return nil
		end
		if not fury and CustomHitReg and CustomHitReg.Enabled and CustomHits and CustomHits.Value < 36 then
			hs.on = false
			return nil
		end
		local frames = furyFrames or math.clamp(math.floor(kaPeriod * 120 + 0.5), 12, 22)
		if not hs.on or frames ~= hs.baseFrames then
			hs.on = true
			hs.resume(frames, nowSrv)
		end
		hs.rtt = rttNow()
		hs.dMax = 0.16 + math.max(hs.rtt / 2 - 0.03, 0)
		hs.expireAfter = 0.55 + hs.rtt * 0.5
		hs.serverPoll(nowSrv)
		hsPoll(nowSrv)
		hs.ownPoll(nowSrv)
		hs.expire(nowSrv)
		hs.credit = math.min(hs.credit + math.clamp(dt, 0, 0.5) * math.max(4.5 - 1 / (hs.frames * hs.fr), 0), 4)
		hs.pairNext = hs.miss >= 0.04 and hs.credit >= 1 and pairAllowed()
		hs.plan = hs.aim(nowSrv)
		hs.dLast = hs.lead
		kaLastSrv = hs.plan - kaPeriod
		return nowSrv >= hs.plan - math.clamp(dt * 1.1, 0.002, 0.009)
	end

	local function selfDown()
		local c = lplr.Character
		if not c then
			return false
		end
		local d = c:GetAttribute('Dead')
		local y = c:GetAttribute('Dying')
		return (d ~= nil and d ~= false and d ~= 0 and d ~= '') or (y ~= nil and y ~= false and y ~= 0 and y ~= '')
	end

	local function attemptFire()
		if fast.busy then
			return false
		end
		if hs.wasDown then
			return false
		end
		if not hasNewSwing() then
			return false
		end
		local v = resolveTarget()
		if not v then
			return false
		end
		local sword, meta = getAttackData()
		if not sword or not meta then
			return false
		end
		local char = lplr.Character
		if not char or not char.PrimaryPart then
			return false
		end
		local tchar = v.Character
		if not tchar or not tchar.PrimaryPart then
			return false
		end
		if hs.char ~= tchar then
			hs.cid += 1
			hs.cidSends = 0
		end
		hs.char = tchar
		local selfPos = entitylib.character.RootPart.Position
		local targetPos = tchar.PrimaryPart.Position
		local dist = (targetPos - selfPos).Magnitude
		if dist > math.min(AttackRange.Value, SERVER_REACH + 3.52) then
			return false
		end
		if sword.tool.Name:find('summoner_claw') then
			local clawNow = tick()
			if dist > 0.01 and clawNow - (store.kaClawAt or 0) >= 0.6 then
				store.kaClawAt = clawNow
				pcall(function()
					ctx.bedwars.Client:Get('SummonerClawAttackRequest'):SendToServer({
						position = char.PrimaryPart.Position,
						direction = (targetPos - char.PrimaryPart.Position).Unit,
						clientTime = workspace:GetServerTimeNow(),
					})
				end)
			end
			return false
		end
		local weaponReach = meta.sword and tonumber(meta.sword.attackRange) or nil
		if not takeToken() then
			return false
		end
		if not FireAttackRemote(weaponInstance(sword.tool), tchar, selfPos, targetPos, weaponReach) then
			return false
		end
		local srvNow = workspace:GetServerTimeNow()
		store.attackReach = (dist * 100) // 1 / 100
		store.attackReachUpdate = tick() + 1
		kaPrevSend = kaLastRealSend
		kaLastRealSend = srvNow
		kaSeq += 1
		if hs.on then
			hs.onSend(srvNow, hs.plan)
			hs.backupAt = hs.pairNext and srvNow + hs.fr or 0
		end
		store.kaTargetAt = tick()
		if kaFuryActive then
			kaLastSrv = srvNow
		elseif kaLastSrv > 0 then
			kaLastSrv = math.max(kaLastSrv + kaPeriod, srvNow)
		else
			kaLastSrv = srvNow
		end
		if LegitAura and LegitAura.Enabled then
			kaLastSwing = ctx.bedwars.SwordController and ctx.bedwars.SwordController.lastSwing or kaLastSwing
			kaLastAutoSwing = store.kaAutoSwingSerial or kaLastAutoSwing
		elseif ctx.bedwars.SwordController then
			ctx.bedwars.SwordController.lastAttack = srvNow
		end
		return true
	end

	local function fireBackup()
		local at = hs.backupAt
		hs.backupAt = 0
		local tchar = hs.char
		if not (hs.on and at > 0 and tchar and tchar.Parent and tchar.PrimaryPart) or fast.busy or hs.wasDown then
			return
		end
		local srvNow = workspace:GetServerTimeNow()
		if srvNow - at > 0.05 then
			return
		end
		local sword, meta = getAttackData()
		if not sword or not meta or not entitylib.isAlive then
			return
		end
		if sword.tool.Name:find('summoner_claw') then
			return
		end
		local hum = tchar:FindFirstChildOfClass('Humanoid')
		if hum and hum.Health <= 0 then
			return
		end
		local selfPos = entitylib.character.RootPart.Position
		local targetPos = tchar.PrimaryPart.Position
		local weaponReach = meta.sword and tonumber(meta.sword.attackRange) or nil
		if hs.shadowed(srvNow) then
			return
		end
		if not takeBackup() then
			return
		end
		if FireAttackRemote(weaponInstance(sword.tool), tchar, selfPos, targetPos, weaponReach) then
			hs.onBackup(srvNow)
		end
	end

	local killauraFireLoop
	local function startKillauraFireLoop()
		if killauraFireLoop then
			return
		end
		kaPeriod = HIT_PERIOD
		kaLastSrv = workspace:GetServerTimeNow() - kaPeriod
		kaLastRealSend = 0
		kaPrevSend = 0
		hs.on = false
		kaFuryActive = false
		kaLastSwing = ctx.bedwars.SwordController and ctx.bedwars.SwordController.lastSwing or 0
		kaLastAutoSwing = store.kaAutoSwingSerial or 0
		killauraFireLoop = task.spawn(function()
			local function step()
				local dtHB = runService.Heartbeat:Wait()
				if fast.pinUntil > os.clock() then
					pinHand()
				end
				if FastHits.Enabled then
					pcall(handWatchdog)
					pcall(healHand)
				end
				local sword, meta = getAttackData()
				local fury = furyMultiplier() < 1
				if sword and meta then
					kaPeriod = getAttackDelay(meta, sword)
				else
					kaPeriod = fury and (13.5 / 60) or HIT_PERIOD
				end
				if fury ~= kaFuryActive then
					kaFuryActive = fury
					if kaLastRealSend > 0 then
						kaLastSrv = kaLastRealSend
					end
				end
				local target = fury and kaPeriod or kaPeriod - math.min(1 / 120, kaPeriod * 0.06)
				local nowSrv = workspace:GetServerTimeNow()
				local okDown, down = pcall(selfDown)
				down = okDown and down
				if down then
					hs.backupAt = 0
				end
				hs.wasDown = down
				if hs.backupAt > 0 and nowSrv >= hs.backupAt - 0.006 then
					local gap = hs.backupAt - nowSrv
					if gap > 0 then
						local stop = os.clock() + gap
						repeat
						until os.clock() >= stop
					end
					pcall(fireBackup)
				end
				local okSync, syncDue = pcall(hsStep, nowSrv, dtHB, fury)
				if okSync and syncDue ~= nil then
					if syncDue then
						local gap = hs.plan - workspace:GetServerTimeNow()
						if gap > 0 and gap < 0.0095 then
							local stop = os.clock() + gap
							repeat
							until os.clock() >= stop
						end
						pcall(attemptFire)
					end
				else
					hs.on = false
					local due
					if fury then
						due = furyLoop.ready(nowSrv)
					else
						due = (nowSrv - kaLastSrv) >= target and (kaPeriod > 0.16 or nowSrv - kaPrevSend >= kaPeriod * 2)
					end
					if due then
						pcall(attemptFire)
					end
				end
			end
			while Killaura and Killaura.Enabled do
				local ok, err = pcall(step)
				if not ok then
					ctx.core.diagnostics:report('module', 'Killaura', tostring(err))
					task.wait()
				end
			end
		end)
	end

	local function stopKillauraFireLoop()
		if killauraFireLoop then
			pcall(task.cancel, killauraFireLoop)
			killauraFireLoop = nil
		end
		_graceTarget = nil
		_graceUntil = 0
		_fastAcqTime = 0
		_fastAcqRes = nil
		gatherCache = nil
		table.clear(weaponCache)
	end

	Killaura = vape.Categories.Blatant:CreateModule({
		Name = 'Killaura',
		Function = function(callback)
			if callback then
				if inputService.TouchEnabled then
					pcall(function()
						originalMobileVisible = lplr.PlayerGui.MobileUI['2'].Visible
					end)
				end
				if not (LegitAura and LegitAura.Enabled) then
					resetSwordCooldown()
				end
				lastTargetTime = 0
				gatherCache = nil
				startKillauraFireLoop()
				resetFast()
				local myGen = fast.gen
				if inputService.TouchEnabled then
					pcall(function()
						lplr.PlayerGui.MobileUI['2'].Visible = Limit.Enabled
					end)
				end
				setSwingBuffer(not (LegitAura and LegitAura.Enabled))
				store.kaSwingOnly = LegitAura and LegitAura.Enabled or false
				local cachedSwordType
				local function step()
					if AttackCheck and AttackCheck.Enabled then
						local stunTime = lplr.Character and lplr.Character:GetAttribute('StunnedUntilTime')
						if (stunTime and stunTime > workspace:GetServerTimeNow()) or kitBlocked() then
							setAttacking(false)
							store.KillauraTarget = nil
							_graceUntil = 0
							task.wait(0.3)
							return
						end
					end
					local blade, info = getAttackData()
					if not blade then
						if ctx.Attacking then
							setAttacking(false)
							store.KillauraTarget = nil
						end
						task.wait(0.05)
						return
					end
					local marked = {}
					if entitylib.isAlive then
						local swordName = blade.tool.Name
						if swordName ~= cachedSwordType then
							cachedSwordType = swordName
							if not (LegitAura and LegitAura.Enabled) then
								resetSwordCooldown()
							end
							AnimDelay = 0
						end
						local swingPlrs, attackPlrs = gatherTargets()
						local swingIn = preferAngle(swingPlrs)
						local attackIn = preferAngle(attackPlrs)
						local hasTargets = false
						local chosen = nil
						for _, v in swingIn do
							hasTargets = true
							table.insert(marked, v)
						end
						for _, v in attackIn do
							hasTargets = true
							chosen = chosen or v
							if not table.find(marked, v) then
								table.insert(marked, v)
							end
						end
						if hasTargets then
							lastTargetTime = tick()
						elseif ctx.Attacking then
							setAttacking(false)
							store.KillauraTarget = nil
						end
						if hasTargets then
							if chosen then
								if not ctx.Attacking then
									setAttacking(true)
								end
								store.KillauraTarget = chosen
								store.kaTargetAt = tick()
								targetinfo.Targets[chosen] = tick() + 1
								if FastHits.Enabled then
									pcall(fireFast, chosen)
								end
							end
							swingVisual(info, blade.tool)
						end
					end
					if not ctx.Attacking and shouldContinueSwinging() then
						setAttacking(true)
						swingVisual(info)
					end
					if FaceTarget.Enabled and marked[1] then
						local look = marked[1].RootPart.Position * Vector3.new(1, 0, 1)
						local myRoot = entitylib.character.RootPart
						myRoot.CFrame = CFrame.lookAt(myRoot.Position, Vector3.new(look.X, myRoot.Position.Y + 0.001, look.Z))
					end
					runService.Heartbeat:Wait()
				end
				repeat
					local ok, err = pcall(step)
					if not ok then
						ctx.core.diagnostics:report('module', 'Killaura', tostring(err))
						task.wait(0.2)
					end
				until not Killaura.Enabled or fast.gen ~= myGen
			else
				stopKillauraFireLoop()
				resetFast()
				setSwingBuffer(false)
				store.kaSwingOnly = false
				lastTargetTime = 0
				store.KillauraTarget = nil
				if inputService.TouchEnabled then
					pcall(function()
						lplr.PlayerGui.MobileUI['2'].Visible = originalMobileVisible
					end)
				end
				setAttacking(false)
			end
		end,
		Tooltip = 'hits ppl around u without aimin at em',
	})
	Targets = Killaura:CreateTargets({
		Players = true,
		NPCs = true,
		Walls = true,
	})
	local modes = { 'Cursor', 'Damage', 'Distance' }
	for name in sortmethods do
		if not table.find(modes, name) then
			table.insert(modes, name)
		end
	end
	SwingRange = Killaura:CreateSlider({
		Name = 'swing range',
		Min = 1,
		Max = 24,
		Default = 24,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
	})
	Killaura.ExtraText = function()
		local range = AttackRange and AttackRange.Value or 0
		local target = store.KillauraTarget
		local root = entitylib.isAlive and entitylib.character and entitylib.character.RootPart
		if root and target and target.RootPart then
			local distance = (target.RootPart.Position - root.Position).Magnitude
			return string.format('%d  %d studs', math.floor(range + 0.5), math.floor(distance + 0.5))
		end
		return tostring(range)
	end
	AttackRange = Killaura:CreateSlider({
		Name = 'attack range',
		Min = 1,
		Max = 19,
		Default = 17.5,
		Function = function()
			pcall(function()
				vape:UpdateTextGUI()
			end)
		end,
		Suffix = function(val)
			return val == 1 and 'stud' or 'studs'
		end,
	})
	AngleSlider = Killaura:CreateSlider({
		Name = 'max angle',
		Min = 1,
		Max = 360,
		Default = 125,
		Tooltip = 'only hits ppl inside this angle, 360 hits everyone around u',
	})
	Sort = Killaura:CreateDropdown({
		Name = 'target mode',
		List = modes,
	})
	TargetFirst = Killaura:CreateDropdown({
		Name = 'target first',
		List = { 'sort method', 'players first', 'npcs first' },
		Tooltip = 'players first hits players before npcs even if a guard is closer\nnpcs first does the opposite\nsort method just uses target mode',
	})
	HitTiming = Killaura:CreateDropdown({
		Name = 'hit timing',
		List = { '49.55', '50' },
	})
	CustomHitReg = Killaura:CreateToggle({
		Name = 'custom hitreg',
		Tooltip = 'pick how many hits u get every 10s. the server caps it around 33 so 34 and 35 act like max. off or 36 = normal hitreg',
		Function = function(callback)
			if CustomHits then
				CustomHits.Object.Visible = callback
			end
		end,
	})
	CustomHits = Killaura:CreateSlider({
		Name = 'hits per 10s',
		Min = 1,
		Max = 36,
		Default = 36,
		Darker = true,
		Visible = false,
	})
	MouseOnly = Killaura:CreateToggle({
		Name = 'need mouse down',
		Tooltip = 'only hits while u holdin click',
	})
	Swing = Killaura:CreateToggle({
		Name = 'no swing',
		Tooltip = 'hides ur sword swing',
	})
	GUI = Killaura:CreateToggle({
		Name = 'gui check',
		Default = true,
		Tooltip = 'wont hit while a menu is open',
	})
	FaceTarget = Killaura:CreateToggle({
		Name = 'face target',
		Tooltip = 'turns ur body to who ur hittin',
	})
	Limit = Killaura:CreateToggle({
		Name = 'limit to items',
		Default = true,
		Function = function(callback)
			if inputService.TouchEnabled and Killaura.Enabled then
				pcall(function()
					lplr.PlayerGui.MobileUI['2'].Visible = callback
				end)
			end
		end,
		Tooltip = 'only hits when ur holdin ur sword',
	})
	LegitAura = Killaura:CreateToggle({
		Name = 'swing only',
		Default = true,
		Tooltip = 'only hits when u swing it urself',
		Function = function(enabled)
			kaLastSwing = ctx.bedwars.SwordController and ctx.bedwars.SwordController.lastSwing or 0
			kaLastAutoSwing = store.kaAutoSwingSerial or 0
			store.kaSwingOnly = Killaura.Enabled and enabled or false
			if Killaura.Enabled then
				setSwingBuffer(not enabled)
			end
		end,
	})
	ContinueSwinging = Killaura:CreateToggle({
		Name = 'continue swinging',
		Default = true,
		Tooltip = 'keeps swingin for a lil after they leave ur range',
		Function = function(callback)
			if ContinueSwingTime then
				ContinueSwingTime.Object.Visible = callback
			end
		end,
	})
	ContinueSwingTime = Killaura:CreateSlider({
		Name = 'swing duration',
		Min = 1,
		Max = 3,
		Default = 1,
		Suffix = 's',
		Darker = true,
		Visible = true,
	})
	local abilityWatch = {
		{ name = 'rebellion_shield', key = 'silasAbilityTime' },
		{ name = 'BLOCK_STOMP', key = 'terraStompTime' },
		{ name = 'BLOCK_KICK', key = 'terraKickTime' },
	}
	task.spawn(function()
		while vape.Loaded do
			task.wait(0.05)
			local watching = Killaura.Enabled and AttackCheck and AttackCheck.Enabled
			for _, w in abilityWatch do
				if not watching then
					w.was, w.since = false, 0
				elseif ctx.bedwars.AbilityController then
					local ok, avail = pcall(ctx.bedwars.AbilityController.canUseAbility, ctx.bedwars.AbilityController, w.name)
					if ok then
						avail = avail == true
						if avail and not w.was then
							w.since = tick()
						end
						if w.was and not avail and w.since > 0 and tick() - w.since > 1 then
							store[w.key] = tick()
						end
						w.was = avail
					end
				end
			end
		end
	end)
	AttackCheck = Killaura:CreateToggle({
		Name = 'attack check',
		Tooltip = 'stops ka when ur kit shouldnt be attacking',
		Default = true,
	})
	ChatCheck = Killaura:CreateToggle({
		Name = 'chat check',
		Tooltip = 'wont hit while ur typin in chat',
	})
	local fastOptions = {}
	local function showFast()
		local on = FastHits.Enabled
		for _, option in fastOptions do
			option.Object.Visible = on
		end
		ChargeRate.Object.Visible = on and AutoCharge.Enabled
	end
	FastHits = Killaura:CreateToggle({
		Name = 'fast hits',
		Tooltip = 'shoots ur projectiles at who ur hittin',
		Function = function()
			fast.listAt = 0
			if #fastOptions > 0 then
				showFast()
			end
		end,
	})
	LegitSwitch = Killaura:CreateToggle({
		Name = 'legit switch',
		Darker = true,
		Visible = false,
	})
	Arrows = Killaura:CreateToggle({
		Name = 'arrows',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'bows and crossbows, uses the strongest one ready',
		Function = function()
			fast.listAt = 0
		end,
	})
	Gloops = Killaura:CreateToggle({
		Name = 'gloops',
		Darker = true,
		Visible = false,
		Tooltip = 'throws gloop first till they are glooped, ur gloop or a teammates, then leaves them alone',
		Function = function()
			fast.listAt = 0
		end,
	})
	Fireballs = Killaura:CreateToggle({
		Name = 'fireballs',
		Darker = true,
		Visible = false,
		Tooltip = 'throws a fireball last in the trip, goes again when the game cooldown is done',
		Function = function()
			fast.listAt = 0
		end,
	})
	AutoCharge = Killaura:CreateToggle({
		Name = 'auto charge',
		Default = true,
		Darker = true,
		Visible = false,
		Tooltip = 'charges the shot like a real draw',
		Function = function()
			if #fastOptions > 0 then
				showFast()
			end
		end,
	})
	ChargeRate = Killaura:CreateSlider({
		Name = 'charge rate',
		Suffix = '%',
		Min = 0,
		Max = 100,
		Default = 100,
		Darker = true,
		Visible = false,
	})
	fastOptions = { LegitSwitch, Arrows, Gloops, Fireballs, AutoCharge }
	task.defer(showFast)
end
execute()