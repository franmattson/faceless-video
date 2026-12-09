-- Main game loop. Players start in the lobby menu, ride the elevator down for
-- a timed shift on their own factory floor, then ride back up to spend.
-- The client only ever asks; the server checks and decides everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)
local Monetization = require(script.Parent.Monetization)
local World = require(script.Parent.World)
local Leaderboard = require(script.Parent.Leaderboard)
local Weapons = require(script.Parent.Weapons)
local MonsterModels = require(ReplicatedStorage.Shared.MonsterModels)

-- ===== Remotes =====
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(name: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local StateEvent = remote("State")
local NotifyEvent = remote("Notify")
local SummaryEvent = remote("ShiftSummary")
local GoToFactoryEvent = remote("GoToFactory")
local BuyEquipmentEvent = remote("BuyEquipment")
local UnlockSkillEvent = remote("UnlockSkill")
local AttackEvent = remote("Attack")
local HitEvent = remote("Hit")
local CatchEvent = remote("Catch")
local BuyWeaponEvent = remote("BuyWeapon")
local EquipWeaponEvent = remote("EquipWeapon")
local PrestigeEvent = remote("Prestige")
local UpgradeAmmoEvent = remote("UpgradeAmmo")
remotes.Parent = ReplicatedStorage

local lobby, factories = World.build()
do
	local boards = {}
	for _, factory in factories do
		table.insert(boards, factory.leaderboard)
	end
	Leaderboard.start(boards)
end
local CINE = Config.Cinematic

type Monster = {
	part: BasePart,
	species: number,
	target: Vector3,
	hp: number,
	maxHp: number,
	ko: boolean,
	koUntil: number, -- os.clock time it wakes up
	bar: Frame,
	tag: TextLabel,
	size: number,
	boss: boolean?,
	escapeAt: number?, -- os.clock time a boss gives up and leaves
	nextStomp: number?,
}

type Phase = "lobby" | "descending" | "shift" | "closing" | "ascending"

type Session = {
	factory: World.Factory?,
	floor: number, -- which floor (1 = B1) this or the next shift is on
	phase: Phase,
	phaseEndsAt: number, -- server time (workspace:GetServerTimeNow)
	carried: { number },
	queue: { number },
	monsters: { Monster },
	shiftEarned: number,
	shiftCaught: number,
	shiftLost: number,
	shiftBest: number,
	shiftId: number,
	lastRequest: number,
	lastFullWarn: number,
	lastAttack: number,
	ammo: { [string]: number }, -- ammo left this shift per weapon
	endEarly: boolean,
	roomba: { part: BasePart, label: TextLabel, carrying: { number } }?,
	modifier: string?, -- random shift modifier id (Config.Modifiers)
	frenzyUntil: number, -- os.clock time a free Goo Frenzy ends
	bossResult: string?, -- for the shift summary
	lastBossShift: number, -- d.shifts when the last boss showed up
	dirty: boolean,
	leaderCash: NumberValue,
}
local sessions: { [Player]: Session } = {}
local factoryOwner: { [number]: Player } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

-- ===== Derived stats (equipment + skills + passes + frenzy) =====
local function data(player: Player)
	return PlayerData.get(player)
end

local function equip(player: Player, id: string): number
	local d = data(player)
	return Config.equipmentValue(id, if d then d.equipment[id] or 0 else 0)
end

local function skill(player: Player, stat: string): number
	local d = data(player)
	return if d then Config.skillStat(d.skills, stat) else 0
end

local function frenzy(player: Player): boolean
	local d = data(player)
	return d ~= nil and d.frenzyShifts > 0
end

local function tankCapacity(player: Player): number
	local cap = equip(player, "Tank")
	if Monetization.hasPass(player, "MegaTank") then
		cap *= 2
	end
	return cap
end

local function floorTheme(player: Player)
	local s = sessions[player]
	return Config.Floors[if s then s.floor else 1] or Config.Floors[1]
end

local function luck(player: Player): number
	local l = skill(player, "luck") + floorTheme(player).luck
	if Monetization.hasPass(player, "LuckyCharm") then
		l += 1
	end
	if frenzy(player) then
		l += Config.FRENZY_LUCK_BONUS
	end
	local s = sessions[player]
	if s and os.clock() < s.frenzyUntil then
		l += Config.FRENZY_LUCK_BONUS
	end
	if s and s.modifier == "DoubleRares" then
		l += 1
	end
	return l
end

local function spawnInterval(player: Player): number
	local t = Config.BASE_SPAWN_INTERVAL / (1 + skill(player, "spawnRate"))
	if frenzy(player) then
		t /= Config.FRENZY_RATE_MULT
	end
	local s = sessions[player]
	if s and os.clock() < s.frenzyUntil then
		t /= Config.FRENZY_RATE_MULT
	end
	if s and s.modifier == "Stampede" then
		t /= 1.5
	end
	return t
end

-- Bottomless Mags pass: +50% ammo on every weapon.
local function ammoMultiplier(player: Player): number
	return if Monetization.hasPass(player, "BottomlessMags") then 1.5 else 1
end

local function shiftSeconds(player: Player): number
	local t = Config.BASE_SHIFT_SECONDS + skill(player, "shiftSeconds")
	if Monetization.hasPass(player, "LongShifts") then
		t += 60
	end
	return t
end

local function cashMultiplier(player: Player): number
	local d = data(player)
	local mult = (1 + skill(player, "cashMult")) * floorTheme(player).value
	if d then
		mult *= 1 + d.prestige * Config.PRESTIGE_CASH_BONUS
	end
	if Monetization.hasPass(player, "DoubleCash") then
		mult *= 2
	end
	return mult
end

local function averageMonsterValue(player: Player): number
	local weights = Config.gloopWeights(luck(player), floorTheme(player).index)
	local total, sum = 0, 0
	for i, w in weights do
		total += w
		sum += w * Config.Gloops[i].value
	end
	return sum / total
end

-- Rough cash from one good shift; sizes the Robux cash packs.
Monetization.setIncomeFunction(function(player: Player): number
	local seconds = shiftSeconds(player)
	local catches = math.min(seconds / spawnInterval(player), seconds / 2)
	return averageMonsterValue(player) * cashMultiplier(player) * catches * 0.6
end)

local function rollSpecies(player: Player): number
	local weights = Config.gloopWeights(luck(player), floorTheme(player).index)
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = math.random() * total
	for i, w in weights do
		r -= w
		if r <= 0 then
			return i
		end
	end
	return 1
end

-- ===== State sync =====
local function markDirty(player: Player)
	local s = sessions[player]
	if s then
		s.dirty = true
	end
end
PlayerData.onChanged(markDirty)

-- What's going on this shift, for the HUD.
local function shiftEventText(s: Session): string
	local parts = {}
	for _, mod in Config.Modifiers do
		if mod.id == s.modifier then
			table.insert(parts, mod.name)
		end
	end
	if os.clock() < s.frenzyUntil then
		table.insert(parts, "GOO FRENZY")
	end
	return table.concat(parts, "  +  ")
end

local function sendState(player: Player)
	local s = sessions[player]
	local d = data(player)
	if not s or not d then
		return
	end
	s.leaderCash.Value = math.floor(d.cash)
	StateEvent:FireClient(player, {
		phase = s.phase,
		phaseEndsAt = s.phaseEndsAt,
		cash = d.cash,
		research = d.research,
		shifts = d.shifts,
		frenzyShifts = d.frenzyShifts,
		equipment = d.equipment,
		skills = d.skills,
		weapons = d.weapons,
		weapon = d.weapon,
		ammoLevels = d.ammoLevels,
		dex = d.dex,
		prestige = d.prestige,
		prestigeCost = Config.prestigeCost(d.prestige),
		floor = s.floor,
		maxFloor = Config.maxFloor(d.prestige),
		carried = #s.carried,
		capacity = tankCapacity(player),
		queue = #s.queue,
		shiftEarned = s.shiftEarned,
		luck = luck(player),
		cashMult = cashMultiplier(player),
		shiftSeconds = shiftSeconds(player),
		passes = Monetization.ownedPasses(player),
		event = shiftEventText(s),
	})
end

task.spawn(function()
	while true do
		task.wait(0.15)
		for player, s in sessions do
			if s.dirty then
				s.dirty = false
				sendState(player)
			end
		end
	end
end)

local function notify(player: Player?, text: string, kind: string?)
	if player then
		NotifyEvent:FireClient(player, text, kind or "info")
	else
		NotifyEvent:FireAllClients(text, kind or "info")
	end
end

-- ===== Character helpers =====
local function rootPart(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function moveTo(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function setWalkSpeed(player: Player, speed: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = speed
	end
end

-- ===== Monsters =====
local function makeMonsterPart(species: number, position: Vector3, boss: boolean?): (BasePart, Frame, TextLabel)
	local info = Config.Gloops[species]
	local tier = Config.Tiers[info.tier]
	local spec = info
	if boss then
		spec = table.clone(info)
		spec.size = info.size * Config.Boss.SCALE
	end
	local body = MonsterModels.build(spec, CFrame.new(position + Vector3.new(0, spec.size * 0.55, 0)))
	body.Name = if boss then "Boss" .. info.id else info.id
	if boss then
		local highlight = Instance.new("Highlight")
		highlight.FillColor = Color3.fromRGB(255, 60, 40)
		highlight.OutlineColor = Color3.fromRGB(255, 60, 40)
		highlight.FillTransparency = 0.8
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = body
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 80, 50)
		light.Range = 24
		light.Brightness = 2
		light.Parent = body
	elseif info.tier >= 3 then
		local light = Instance.new("PointLight")
		light.Color = info.color
		light.Range = 6 + info.tier * 2
		light.Parent = body
	end
	if tier.alert and not boss then
		-- Rares glow through walls and sparkle so you can spot and chase them.
		local highlight = Instance.new("Highlight")
		highlight.FillColor = tier.color
		highlight.OutlineColor = tier.color
		highlight.FillTransparency = 0.7
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = body
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(tier.color)
		sparkles.LightEmission = 1
		sparkles.Size = NumberSequence.new(0.4, 0)
		sparkles.Lifetime = NumberRange.new(0.6, 1.2)
		sparkles.Rate = 18
		sparkles.Speed = NumberRange.new(2, 4)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = body
	end

	-- Name, rarity and health bar.
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag"
	gui.Size = if boss then UDim2.fromOffset(260, 60) else UDim2.fromOffset(150, 46)
	gui.StudsOffset = Vector3.new(0, spec.size * 0.9 + 0.6, 0)
	gui.MaxDistance = if tier.alert or boss then 400 else 60
	gui.AlwaysOnTop = tier.alert == true or boss == true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 22)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = tier.color
	label.TextStrokeTransparency = 0.3
	label.Text = if boss then "BOSS: GIANT " .. string.upper(info.name) elseif info.tier >= 3 then tier.name .. " " .. info.name else info.name
	if boss then
		label.TextColor3 = Color3.fromRGB(255, 80, 60)
	end
	label.Parent = gui
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.8, 0, 0, if boss then 18 else 10)
	barBack.Position = UDim2.new(0.1, 0, 0, if boss then 32 else 28)
	barBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	barBack.BorderSizePixel = 0
	barBack.Parent = gui
	local bar = Instance.new("Frame")
	bar.Name = "Fill"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = Color3.fromRGB(90, 230, 90)
	bar.BorderSizePixel = 0
	bar.Parent = barBack
	gui.Parent = body
	return body, bar, label
end

local function spawnMonster(player: Player, s: Session)
	local factory = s.factory
	if not factory or #s.monsters >= Config.MAX_MONSTERS then
		return
	end
	local species = rollSpecies(player)
	local info = Config.Gloops[species]
	local hp = math.floor(info.hp * floorTheme(player).hp)
	local vent = factory.vents[math.random(1, #factory.vents)]
	local body, bar, tag = makeMonsterPart(species, vent.Position)
	body.Parent = factory.monsterFolder
	table.insert(s.monsters, {
		part = body,
		species = species,
		target = World.randomFloorPoint(factory),
		hp = hp,
		maxHp = hp,
		ko = false,
		koUntil = 0,
		bar = bar,
		tag = tag,
		size = info.size,
	})
	local tier = Config.Tiers[info.tier]
	if tier.alert then
		notify(player, ("A %s %s crawled out of a vent!"):format(tier.name, info.name), "rare")
	end
end

local function clearMonsters(s: Session)
	for _, m in s.monsters do
		m.part:Destroy()
	end
	table.clear(s.monsters)
end

-- Monsters are anchored and moved by CFrame; carry the eyes along.
local function placeMonster(m: Monster, cf: CFrame)
	local old = m.part.CFrame
	m.part.CFrame = cf
	for _, child in m.part:GetChildren() do
		if child:IsA("BasePart") then
			child.CFrame = cf * old:ToObjectSpace(child.CFrame)
		end
	end
end

local function updateBar(m: Monster)
	if m.ko then
		local left = math.max(0, m.koUntil - os.clock()) / Config.KO_SECONDS
		m.bar.Size = UDim2.fromScale(left, 1)
		m.bar.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
	else
		local frac = math.clamp(m.hp / m.maxHp, 0, 1)
		m.bar.Size = UDim2.fromScale(frac, 1)
		m.bar.BackgroundColor3 = Color3.fromRGB(255, 70, 60):Lerp(Color3.fromRGB(90, 230, 90), frac)
	end
end

local function knockOut(m: Monster)
	local info = Config.Gloops[m.species]
	m.ko = true
	m.koUntil = os.clock() + Config.KO_SECONDS
	m.part.Color = info.color:Lerp(Color3.fromRGB(90, 90, 90), 0.5)
	m.tag.Text = "KNOCKED OUT"
	m.tag.TextColor3 = Color3.fromRGB(255, 230, 80)
	-- Flop over onto its side.
	local pos = m.part.Position
	placeMonster(m, CFrame.new(pos.X, m.part.Position.Y - info.size * 0.15, pos.Z) * CFrame.Angles(0, math.random() * 6.28, math.rad(80)))
	local stars = Instance.new("ParticleEmitter")
	stars.Name = "KOStars"
	stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stars.Color = ColorSequence.new(Color3.fromRGB(255, 230, 80))
	stars.Size = NumberSequence.new(0.5)
	stars.Lifetime = NumberRange.new(0.5)
	stars.Rate = 12
	stars.Speed = NumberRange.new(1.5)
	stars.Parent = m.part
	updateBar(m)
end

local function wakeUp(m: Monster)
	local info = Config.Gloops[m.species]
	local tier = Config.Tiers[info.tier]
	m.ko = false
	m.hp = math.ceil(m.maxHp * Config.WAKE_HP_FRACTION)
	m.part.Color = info.color
	m.tag.Text = if info.tier >= 3 then tier.name .. " " .. info.name else info.name
	m.tag.TextColor3 = tier.color
	local stars = m.part:FindFirstChild("KOStars")
	if stars then
		stars:Destroy()
	end
	updateBar(m)
end

-- A boss stomp: slows the player down for a moment.
local function stunPlayer(player: Player, s: Session)
	local id = s.shiftId
	setWalkSpeed(player, Config.Boss.STUN_SPEED)
	notify(player, "STOMP! You're stunned!", "warn")
	task.delay(Config.Boss.STUN_SECONDS, function()
		if sessions[player] == s and s.shiftId == id and (s.phase == "shift" or s.phase == "closing") then
			setWalkSpeed(player, equip(player, "Boots"))
		end
	end)
end

local function moveMonsters(player: Player, s: Session, dt: number)
	local factory = s.factory
	if not factory then
		return
	end
	local root = rootPart(player)
	local playerPos = root and root.Position
	for _, m in s.monsters do
		if m.ko then
			if os.clock() >= m.koUntil then
				wakeUp(m)
			else
				updateBar(m)
				continue
			end
		end
		local info = Config.Gloops[m.species]
		local pos = m.part.Position
		local flat = Vector3.new(pos.X, 0, pos.Z)
		local speed = Config.MONSTER_SPEED * info.speed
		if s.modifier == "Stampede" then
			speed *= 1.5
		end
		if m.boss then
			-- Bosses stomp after the player instead of running away.
			speed = Config.MONSTER_SPEED * info.speed * Config.Boss.SPEED
			if playerPos then
				local toPlayer = Vector3.new(playerPos.X, 0, playerPos.Z) - flat
				m.target = World.clampToFloor(factory, Vector3.new(playerPos.X, 0, playerPos.Z))
				if toPlayer.Magnitude < m.size * 0.5 + Config.Boss.STOMP_RANGE and os.clock() >= (m.nextStomp or 0) then
					m.nextStomp = os.clock() + Config.Boss.STOMP_COOLDOWN
					stunPlayer(player, s)
				end
				if toPlayer.Magnitude < m.size * 0.5 + 1 then
					continue -- close enough, just keep stomping
				end
			end
		elseif playerPos then
			local away = flat - Vector3.new(playerPos.X, 0, playerPos.Z)
			if away.Magnitude < 14 and away.Magnitude > 0.01 then
				m.target = World.clampToFloor(factory, flat + away.Unit * 20)
				speed *= 1.6
			end
		end
		local toTarget = m.target - flat
		if toTarget.Magnitude < 1.5 then
			if not m.boss then
				m.target = World.randomFloorPoint(factory)
			end
		else
			local step = toTarget.Unit * math.min(speed * dt, toTarget.Magnitude)
			local nextFlat = flat + step
			local hop = math.abs(math.sin(os.clock() * (if m.boss then 3 else 8) + m.species)) * (if m.boss then 1.5 else 0.6)
			local newPos = Vector3.new(nextFlat.X, factory.origin.Y + m.size * 0.55 + hop, nextFlat.Z)
			placeMonster(m, CFrame.lookAt(newPos, newPos + step))
		end
	end
end

-- Goo-dex: count the catch, and pay Research the first time ever.
local function recordCatch(player: Player, species: number)
	local d = data(player)
	if not d then
		return
	end
	local info = Config.Gloops[species]
	local first = (d.dex[info.id] or 0) == 0
	d.dex[info.id] = (d.dex[info.id] or 0) + 1
	local bonus = 0
	if first then
		bonus = Config.Tiers[info.tier].firstCatchResearch
		d.research += bonus
	end
	CatchEvent:FireClient(player, { species = species, first = first, research = bonus })
	PlayerData.changed(player)
end

local function catchNearby(player: Player, s: Session)
	local root = rootPart(player)
	if not root then
		return
	end
	local reach = equip(player, "Vacuum")
	local cap = tankCapacity(player)
	local i = 1
	while i <= #s.monsters do
		local m = s.monsters[i]
		-- The vacuum only takes knocked-out monsters.
		if not m.ko or (m.part.Position - root.Position).Magnitude > reach + Config.Gloops[m.species].size / 2 then
			i += 1
		elseif #s.carried >= cap then
			if os.clock() - s.lastFullWarn > 3 then
				s.lastFullWarn = os.clock()
				notify(player, "Tank full! Unload at the green pad.", "warn")
			end
			return
		else
			table.insert(s.carried, m.species)
			s.shiftCaught += 1
			if s.shiftBest == 0 or Config.Gloops[m.species].tier > Config.Gloops[s.shiftBest].tier then
				s.shiftBest = m.species
			end
			table.remove(s.monsters, i)
			local body = m.part
			for _, child in body:GetChildren() do
				if child:IsA("BasePart") or child:IsA("BillboardGui") or child:IsA("ParticleEmitter") then
					child:Destroy()
				end
			end
			local shrink = TweenService:Create(body, TweenInfo.new(0.25), { Size = Vector3.one * 0.2, Position = root.Position })
			shrink:Play()
			shrink.Completed:Once(function()
				body:Destroy()
			end)
			recordCatch(player, m.species)
			markDirty(player)
			if Config.Gloops[m.species].tier >= Config.RARE_ANNOUNCE_TIER then
				notify(nil, player.DisplayName .. " caught a " .. Config.Gloops[m.species].name .. "!", "rare")
			end
		end
	end
end

-- ===== Goo Roomba (Robux pass) =====
-- A little robot that scoops up knocked-out monsters and drives them to the hopper.
local ROOMBA_SPEED = 15
local ROOMBA_CAPACITY = 3

local function buildRoomba(at: Vector3): (BasePart, TextLabel)
	local function piece(props: { [string]: any }): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		for k, v in props do
			(p :: any)[k] = v
		end
		return p
	end
	local base = CFrame.new(at)
	local body = piece({
		Name = "Roomba",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 4, 4),
		CFrame = base * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(45, 47, 55),
		Material = Enum.Material.Metal,
	})
	local function child(props: { [string]: any }, offset: CFrame)
		local p = piece(props)
		p.CFrame = base * offset
		p.Parent = body
	end
	-- Glowing goo dome on top, two eyes, a bumper and spinning-brush look.
	child({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, Color = Color3.fromRGB(90, 255, 120), Material = Enum.Material.Neon, Transparency = 0.25 }, CFrame.new(0, 0.6, 0.2))
	for _, x in { -0.55, 0.55 } do
		child({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Color = Color3.new(1, 1, 1) }, CFrame.new(x, 0.75, -1.45))
		child({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3, Color = Color3.fromRGB(20, 20, 24) }, CFrame.new(x, 0.75, -1.7))
	end
	child({ Size = Vector3.new(3.2, 0.4, 0.3), Color = Color3.fromRGB(240, 190, 40) }, CFrame.new(0, -0.1, -1.85))
	for _, x in { -1.3, 1.3 } do
		child({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 1, 1), Color = Color3.fromRGB(200, 60, 60) }, CFrame.new(x, -0.45, -1.3) * CFrame.Angles(0, 0, math.rad(90)))
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(90, 255, 120)
	light.Range = 10
	light.Parent = body
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 26)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.MaxDistance = 80
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(150, 255, 160)
	label.TextStrokeTransparency = 0.3
	label.Text = "ROOMBA 0/" .. ROOMBA_CAPACITY
	label.Parent = gui
	gui.Parent = body
	return body, label
end

local function moveRoombaPart(body: BasePart, to: Vector3, facing: Vector3)
	local old = body.CFrame
	local flatFacing = Vector3.new(facing.X, 0, facing.Z)
	local look = if flatFacing.Magnitude > 0.01 then CFrame.lookAt(to, to + flatFacing) else CFrame.new(to) * (old - old.Position)
	-- The body cylinder is rotated 90 degrees; keep that in its own frame.
	local newCF = look * CFrame.Angles(0, 0, math.rad(90))
	for _, c in body:GetChildren() do
		if c:IsA("BasePart") then
			c.CFrame = newCF * old:ToObjectSpace(c.CFrame)
		end
	end
	body.CFrame = newCF
end

local function spawnRoomba(player: Player, s: Session)
	local factory = s.factory
	if not factory or not Monetization.hasPass(player, "GooRoomba") then
		return
	end
	local start = (factory.elevatorSpawn * CFrame.new(4, 0, -6)).Position
	local at = Vector3.new(start.X, factory.origin.Y + 0.6, start.Z)
	local body, label = buildRoomba(at)
	body.Parent = factory.model
	s.roomba = { part = body, label = label, carrying = {} }
end

local function removeRoomba(s: Session)
	if s.roomba then
		s.roomba.part:Destroy()
		s.roomba = nil
	end
end

local function updateRoomba(player: Player, s: Session, dt: number)
	local r = s.roomba
	local factory = s.factory
	if not r or not factory then
		return
	end
	local pos = r.part.Position
	local flat = Vector3.new(pos.X, 0, pos.Z)

	-- Pick a target: the hopper when full (or nothing left to grab), else the nearest knocked-out monster.
	local nearest, nearestDist = nil, math.huge
	for i, m in s.monsters do
		if m.ko then
			local mp = m.part.Position
			local d = (Vector3.new(mp.X, 0, mp.Z) - flat).Magnitude
			if d < nearestDist then
				nearest, nearestDist = i, d
			end
		end
	end
	local target: Vector3
	local goingHome = #r.carrying >= ROOMBA_CAPACITY or (#r.carrying > 0 and not nearest)
	if goingHome then
		local pad = factory.unloadPad.Position
		target = Vector3.new(pad.X, 0, pad.Z)
		if (target - flat).Magnitude < 4 then
			for _, species in r.carrying do
				table.insert(s.queue, species)
			end
			table.clear(r.carrying)
			markDirty(player)
		end
	elseif nearest then
		local m = s.monsters[nearest]
		local mp = m.part.Position
		target = Vector3.new(mp.X, 0, mp.Z)
		if nearestDist < 2.8 then
			table.remove(s.monsters, nearest)
			m.part:Destroy()
			table.insert(r.carrying, m.species)
			s.shiftCaught += 1
			if s.shiftBest == 0 or Config.Gloops[m.species].tier > Config.Gloops[s.shiftBest].tier then
				s.shiftBest = m.species
			end
			recordCatch(player, m.species)
			if Config.Gloops[m.species].tier >= Config.RARE_ANNOUNCE_TIER then
				notify(nil, player.DisplayName .. "'s Roomba caught a " .. Config.Gloops[m.species].name .. "!", "rare")
			end
			markDirty(player)
		end
	else
		-- Nothing to do: idle near the hopper.
		local pad = factory.unloadPad.Position
		target = Vector3.new(pad.X + 6, 0, pad.Z + 4)
	end
	r.label.Text = ("ROOMBA %d/%d"):format(#r.carrying, ROOMBA_CAPACITY)

	local toTarget = target - flat
	if toTarget.Magnitude > 0.5 then
		local step = toTarget.Unit * math.min(ROOMBA_SPEED * dt, toTarget.Magnitude)
		local nextFlat = flat + step
		moveRoombaPart(r.part, Vector3.new(nextFlat.X, factory.origin.Y + 0.6, nextFlat.Z), step)
	end
end

-- ===== Random boss =====
-- The floor's signature monster, or a Murkling if a floor has none.
local function signatureSpecies(floor: number): number
	for i, info in Config.Gloops do
		if info.floor == floor then
			return i
		end
	end
	return 3
end

local function spawnBoss(player: Player, s: Session)
	local factory = s.factory
	if not factory then
		return
	end
	local species = signatureSpecies(s.floor)
	local info = Config.Gloops[species]
	local hp = math.max(Config.Boss.MIN_HP, math.floor(info.hp * floorTheme(player).hp * Config.Boss.HP_MULT))
	local vent = factory.vents[math.random(1, #factory.vents)]
	local body, bar, tag = makeMonsterPart(species, vent.Position, true)
	body.Parent = factory.monsterFolder
	table.insert(s.monsters, {
		part = body,
		species = species,
		target = World.randomFloorPoint(factory),
		hp = hp,
		maxHp = hp,
		ko = false,
		koUntil = 0,
		bar = bar,
		tag = tag,
		size = info.size * Config.Boss.SCALE,
		boss = true,
		escapeAt = os.clock() + Config.Boss.ESCAPE_SECONDS,
		nextStomp = os.clock() + 4,
	})
	s.bossResult = "Escaped"
	notify(player, ("BOSS INCOMING! A GIANT %s broke out! Beat it in %ds!"):format(string.upper(info.name), Config.Boss.ESCAPE_SECONDS), "storm")
	markDirty(player)
end

local function removeMonster(s: Session, m: Monster)
	local i = table.find(s.monsters, m)
	if i then
		table.remove(s.monsters, i)
	end
	m.part:Destroy()
end

local function defeatBoss(player: Player, s: Session, m: Monster)
	local factory = s.factory
	local info = Config.Gloops[m.species]
	local pos = m.part.Position
	removeMonster(s, m)
	local cash = math.floor(info.value * Config.Boss.CASH_MULT * cashMultiplier(player) * (if s.modifier == "GoldRush" or s.modifier == "Blackout" then 1.5 else 1))
	local research = Config.Boss.RESEARCH + s.floor
	s.shiftEarned += cash
	PlayerData.addCash(player, cash)
	local d = data(player)
	if d then
		d.research += research
		PlayerData.changed(player)
	end
	s.bossResult = ("Beat the Giant %s (+$%s, +%d Research)"):format(info.name, Config.formatNumber(cash), research)
	notify(player, ("BOSS DOWN! +$%s and +%d Research. Grab the minis it dropped!"):format(Config.formatNumber(cash), research), "rare")
	notify(nil, ("%s beat a Giant %s!"):format(player.DisplayName, info.name), "rare")
	-- It bursts into knocked-out minis to vacuum up.
	if factory then
		for _ = 1, Config.Boss.MINIONS do
			local offset = Vector3.new(math.random(-8, 8), 0, math.random(-8, 8))
			local spot = World.clampToFloor(factory, Vector3.new(pos.X, 0, pos.Z) + offset)
			local body, bar, tag = makeMonsterPart(m.species, Vector3.new(spot.X, factory.origin.Y, spot.Z))
			body.Parent = factory.monsterFolder
			local hp = math.floor(info.hp * floorTheme(player).hp)
			local mini: Monster = {
				part = body,
				species = m.species,
				target = spot,
				hp = 0,
				maxHp = hp,
				ko = false,
				koUntil = 0,
				bar = bar,
				tag = tag,
				size = info.size,
			}
			table.insert(s.monsters, mini)
			knockOut(mini)
		end
	end
	markDirty(player)
end

local function updateBoss(player: Player, s: Session)
	for _, m in s.monsters do
		if m.boss and os.clock() >= (m.escapeAt or math.huge) then
			removeMonster(s, m)
			notify(player, "The boss escaped back into the vents!", "warn")
			return
		end
	end
end

-- ===== Combat =====
local function damageMonster(player: Player, s: Session, m: Monster, amount: number)
	if m.ko then
		return
	end
	m.hp -= amount
	-- Flash white for a moment.
	local info = Config.Gloops[m.species]
	m.part.Color = Color3.new(1, 1, 1)
	task.delay(0.08, function()
		if m.part.Parent then
			m.part.Color = if m.ko then info.color:Lerp(Color3.fromRGB(90, 90, 90), 0.5) else info.color
		end
	end)
	local knocked = m.hp <= 0
	local hitPos = m.part.Position + Vector3.new(0, m.size / 2, 0)
	if knocked and m.boss then
		defeatBoss(player, s, m)
	elseif knocked then
		knockOut(m)
	else
		updateBar(m)
	end
	HitEvent:FireClient(player, {
		position = hitPos,
		damage = amount,
		ko = knocked,
		tier = if m.boss then 6 else info.tier,
	})
end

local function removeWeaponTools(player: Player)
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("WeaponId") then
					item:Destroy()
				end
			end
		end
	end
end

local function findTool(player: Player, id: string): Tool?
	for _, container in { player.Character, player:FindFirstChildOfClass("Backpack") } do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("WeaponId") == id then
					return item
				end
			end
		end
	end
	return nil
end

local function hasAmmo(s: Session, id: string): boolean
	local left = s.ammo[id]
	return left == nil or left > 0
end

-- Best owned weapon that still has ammo (fists always qualify).
local function bestArmed(player: Player, s: Session): string
	local d = data(player)
	for i = #Config.Weapons, 1, -1 do
		local id = Config.Weapons[i].id
		if d and d.weapons[id] and hasAmmo(s, id) then
			return id
		end
	end
	return "Fists"
end

local function equipWeapon(player: Player, id: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = findTool(player, id)
	if humanoid and tool then
		humanoid:EquipTool(tool)
	end
end

local function maxAmmo(player: Player, def): number?
	local d = data(player)
	local base = Config.weaponAmmo(def, if d then d.ammoLevels[def.id] or 0 else 0)
	return base and math.floor(base * ammoMultiplier(player))
end

-- Fill each owned weapon's ammo (for a new shift, or an Ammo Refill).
local function refillAmmo(player: Player, s: Session)
	local d = data(player)
	table.clear(s.ammo)
	if not d then
		return
	end
	for _, def in Config.Weapons do
		if d.weapons[def.id] and def.ammo then
			s.ammo[def.id] = maxAmmo(player, def) :: number
		end
	end
end

-- Put every owned weapon that still has ammo in the hotbar, holding the
-- preferred one (or the best one left).
local function giveLoadout(player: Player, s: Session)
	local d = data(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not d or not backpack then
		return
	end
	removeWeaponTools(player)
	for _, def in Config.Weapons do
		if d.weapons[def.id] and hasAmmo(s, def.id) then
			local tool = Weapons.buildTool(def.id)
			if d.starterClaimed then
				Weapons.applyGooSkin(tool)
			end
			if def.ammo then
				tool:SetAttribute("Ammo", s.ammo[def.id])
				tool:SetAttribute("MaxAmmo", maxAmmo(player, def))
			end
			tool.Parent = backpack
		end
	end
	equipWeapon(player, if hasAmmo(s, d.weapon) then d.weapon else bestArmed(player, s))
end

-- Ammo Refill product: top every weapon back up mid-shift.
Monetization.setAmmoRefill(function(player: Player): boolean
	local s = sessions[player]
	if not s or (s.phase ~= "shift" and s.phase ~= "closing") then
		return false
	end
	refillAmmo(player, s)
	giveLoadout(player, s)
	notify(player, "Ammo refilled!", "good")
	return true
end)

-- ===== Factory =====
local function sendDownConveyor(factory: World.Factory, species: number)
	local info = Config.Gloops[species]
	local jar = Instance.new("Part")
	jar.Shape = Enum.PartType.Cylinder
	jar.Size = Vector3.new(2.2, 1.6, 1.6)
	jar.Anchored = true
	jar.CanCollide = false
	jar.Color = info.color
	jar.Material = Enum.Material.Glass
	jar.Transparency = 0.2
	jar.CFrame = CFrame.new(factory.conveyorStart) * CFrame.Angles(0, 0, math.rad(90))
	jar.Parent = factory.model
	local move = TweenService:Create(jar, TweenInfo.new(2.5, Enum.EasingStyle.Linear), {
		CFrame = CFrame.new(factory.conveyorEnd) * CFrame.Angles(0, 0, math.rad(90)),
	})
	move:Play()
	move.Completed:Once(function()
		jar:Destroy()
	end)
end

local function sell(player: Player, s: Session, species: number)
	local value = Config.Gloops[species].value * cashMultiplier(player)
	if s.modifier == "GoldRush" or s.modifier == "Blackout" then
		value *= 1.5
	end
	s.shiftEarned += value
	PlayerData.addCash(player, value)
end

local function processOne(player: Player, s: Session)
	local species = table.remove(s.queue, 1)
	if species and s.factory then
		sendDownConveyor(s.factory, species)
		sell(player, s, species)
	end
end

local function unload(player: Player, s: Session, quiet: boolean?)
	if #s.carried == 0 then
		return
	end
	for _, species in s.carried do
		table.insert(s.queue, species)
	end
	if not quiet then
		notify(player, ("Unloaded %d monsters into the hopper"):format(#s.carried), "good")
	end
	table.clear(s.carried)
	markDirty(player)
end

-- ===== Shift flow =====
local function setPhase(player: Player, s: Session, phase: Phase, duration: number)
	s.phase = phase
	s.phaseEndsAt = now() + duration
	player:SetAttribute("Phase", phase)
	markDirty(player)
end

local function endShift(player: Player, s: Session)
	local factory = s.factory
	if not factory then
		return
	end
	local id = s.shiftId
	-- The factory shuts. Whatever is still in the tank is lost;
	-- whatever made it into the hopper gets sold.
	setPhase(player, s, "ascending", CINE.ASCEND)
	setWalkSpeed(player, 0)
	removeWeaponTools(player)
	factory.endShiftPrompt.Enabled = false
	if s.roomba then
		-- Whatever the Roomba is holding still makes it to the hopper.
		for _, species in s.roomba.carrying do
			table.insert(s.queue, species)
		end
		removeRoomba(s)
	end
	clearMonsters(s)
	s.shiftLost += #s.carried
	table.clear(s.carried)
	for _, species in s.queue do
		sell(player, s, species)
	end
	table.clear(s.queue)

	local d = data(player)
	local research = 0
	if d then
		research = math.floor(s.shiftCaught * Config.RESEARCH_PER_CAUGHT)
		if s.shiftBest > 0 and Config.Gloops[s.shiftBest].tier >= 4 then
			research += Config.RESEARCH_PER_RARE
		end
		d.research += research
		d.shifts += 1
		if d.frenzyShifts > 0 then
			d.frenzyShifts -= 1
		end
		PlayerData.changed(player)
	end
	SummaryEvent:FireClient(player, {
		earned = s.shiftEarned,
		caught = s.shiftCaught,
		lost = s.shiftLost,
		best = if s.shiftBest > 0 then Config.Gloops[s.shiftBest].name else "None",
		research = research,
		boss = s.bossResult,
	})
	s.modifier = nil
	s.frenzyUntil = 0
	player:SetAttribute("Blackout", false)
	markDirty(player)
	Leaderboard.onShiftEnd(player)

	-- Ride up, in step with the client cinematic.
	local function still(): boolean
		return sessions[player] == s and s.shiftId == id
	end
	task.delay(CINE.TELEPORT_AT, function()
		if still() then
			moveTo(player, factory.elevatorSpawn)
		end
	end)
	task.delay(CINE.DOOR_CLOSE_AT, function()
		if still() then
			World.setDoor(factory, false)
		end
	end)
	task.delay(CINE.LOBBY_AT, function()
		if still() then
			moveTo(player, lobby.spawnCFrame)
		end
	end)
	task.delay(CINE.ASCEND, function()
		if still() then
			setPhase(player, s, "lobby", 0)
			setWalkSpeed(player, 16)
			task.spawn(PlayerData.save, player)
		end
	end)
end

local function runShift(player: Player, s: Session)
	local factory = s.factory
	if not factory then
		return
	end
	s.shiftId += 1
	local id = s.shiftId
	s.shiftEarned, s.shiftCaught, s.shiftLost, s.shiftBest = 0, 0, 0, 0
	s.modifier = nil
	s.frenzyUntil = 0
	s.bossResult = nil
	table.clear(s.carried)
	table.clear(s.queue)
	clearMonsters(s)

	-- Ride down, in step with the client cinematic. The camera is still in the
	-- lobby at first, so moving the character now is never seen.
	setPhase(player, s, "descending", CINE.DESCEND)
	World.applyFloor(factory, s.floor)
	World.setDoor(factory, false, true)
	World.setVents(factory, true)
	setWalkSpeed(player, 0)
	moveTo(player, factory.elevatorSpawn)
	task.wait(CINE.DOOR_OPEN_AT)
	if sessions[player] ~= s or s.shiftId ~= id then
		return
	end
	World.setDoor(factory, true)
	task.wait(CINE.DESCEND - CINE.DOOR_OPEN_AT)
	if sessions[player] ~= s or s.shiftId ~= id then
		return
	end

	-- The shift starts.
	setPhase(player, s, "shift", shiftSeconds(player))
	local shiftEnds = s.phaseEndsAt
	setWalkSpeed(player, equip(player, "Boots"))
	refillAmmo(player, s)
	giveLoadout(player, s)
	s.endEarly = false
	factory.endShiftPrompt.Enabled = true
	spawnRoomba(player, s)
	notify(player, "Shift started! Knock monsters out, vacuum them up, unload before closing.", "info")

	-- Random events. Bosses are rare: never in your first few shifts, never twice in a row.
	local d = data(player)
	local length = shiftEnds - now()
	local shiftsDone = if d then d.shifts else 0
	local bossAt: number? = nil
	if shiftsDone >= Config.Boss.MIN_SHIFTS and s.lastBossShift ~= shiftsDone - 1 and math.random() < Config.Boss.CHANCE then
		local w = Config.Boss.WINDOW
		bossAt = os.clock() + length * (w[1] + math.random() * (w[2] - w[1]))
		s.lastBossShift = shiftsDone
	end
	local frenzyAt: number? = nil
	if math.random() < Config.RandomFrenzy.CHANCE then
		local w = Config.RandomFrenzy.WINDOW
		frenzyAt = os.clock() + length * (w[1] + math.random() * (w[2] - w[1]))
	end
	if math.random() < Config.MODIFIER_CHANCE then
		local mod = Config.Modifiers[math.random(1, #Config.Modifiers)]
		s.modifier = mod.id
		-- Blackout kills the lights the moment you step off the elevator (client side).
		player:SetAttribute("Blackout", mod.id == "Blackout")
		task.delay(if mod.id == "Blackout" then 0 else 1.5, function()
			if sessions[player] == s and s.shiftId == id then
				notify(player, ("SHIFT EVENT: %s! %s"):format(mod.name, mod.desc), "rare")
			end
		end)
	end
	markDirty(player)

	local nextSpawn = 0
	local nextProcess = 0
	local nextDrone = os.clock() + 5
	local last = os.clock()
	for _ = 1, 4 do
		spawnMonster(player, s)
	end
	while sessions[player] == s and s.shiftId == id do
		local t = now()
		local clock = os.clock()
		local dt = clock - last
		last = clock
		if t >= shiftEnds or s.endEarly then
			break
		end
		if s.phase == "shift" and t >= shiftEnds - Config.CLOSING_WARNING_SECONDS then
			s.phase = "closing"
			markDirty(player)
			World.setVents(factory, false)
			notify(player, "FACTORY CLOSING! Get to the hopper!", "storm")
		end
		if bossAt and s.phase == "shift" and clock >= bossAt then
			bossAt = nil
			spawnBoss(player, s)
		end
		if frenzyAt and s.phase == "shift" and clock >= frenzyAt then
			frenzyAt = nil
			s.frenzyUntil = clock + Config.RandomFrenzy.SECONDS
			nextSpawn = 0
			notify(player, ("GOO FRENZY! Triple spawns for %d seconds!"):format(Config.RandomFrenzy.SECONDS), "storm")
			markDirty(player)
			task.delay(Config.RandomFrenzy.SECONDS, function()
				markDirty(player)
			end)
		end
		updateBoss(player, s)
		if s.phase == "shift" and clock >= nextSpawn then
			nextSpawn = clock + spawnInterval(player)
			spawnMonster(player, s)
		end
		moveMonsters(player, s, dt)
		catchNearby(player, s)
		updateRoomba(player, s, dt)

		if #s.carried > 0 then
			local root = rootPart(player)
			local onPad = root ~= nil and (root.Position - factory.unloadPad.Position).Magnitude < 9
			if onPad then
				unload(player, s)
			elseif skill(player, "autoUnload") > 0 then
				unload(player, s, true)
			elseif Monetization.hasPass(player, "AutoVacuum") and clock >= nextDrone then
				nextDrone = clock + 5
				unload(player, s, true)
			end
		end
		if clock >= nextProcess then
			nextProcess = clock + equip(player, "Conveyor")
			if #s.queue > 0 then
				processOne(player, s)
				markDirty(player)
			end
		end
		task.wait(0.1)
	end
	if sessions[player] == s and s.shiftId == id then
		endShift(player, s)
	end
end

-- ===== Player lifecycle =====
local function claimFactory(player: Player): World.Factory?
	for i, factory in factories do
		if not factoryOwner[i] then
			factoryOwner[i] = player
			return factory
		end
	end
	return nil
end

local function releaseFactory(player: Player)
	for i, owner in factoryOwner do
		if owner == player then
			factoryOwner[i] = nil
			factories[i].monsterFolder:ClearAllChildren()
			World.setDoor(factories[i], false, true)
		end
	end
end

local function onPlayerAdded(player: Player)
	local d = PlayerData.load(player)
	if not d then
		return
	end
	Monetization.loadPasses(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cash = Instance.new("NumberValue")
	cash.Name = "Cash"
	cash.Parent = leaderstats
	leaderstats.Parent = player

	local factory = claimFactory(player)
	player:SetAttribute("FactoryIndex", if factory then factory.index else nil)
	local s: Session = {
		factory = factory,
		floor = Config.maxFloor(d.prestige),
		phase = "lobby",
		phaseEndsAt = 0,
		carried = {},
		queue = {},
		monsters = {},
		shiftEarned = 0,
		shiftCaught = 0,
		shiftLost = 0,
		shiftBest = 0,
		shiftId = 0,
		lastRequest = 0,
		lastFullWarn = 0,
		lastAttack = 0,
		ammo = {},
		endEarly = false,
		frenzyUntil = 0,
		lastBossShift = -10,
		dirty = true,
		leaderCash = cash,
	}
	sessions[player] = s

	local function onCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		task.defer(function()
			if not character.Parent then
				return
			end
			-- Respawning mid-shift puts you back at the elevator.
			if (s.phase == "shift" or s.phase == "closing") and s.factory then
				character:PivotTo(s.factory.elevatorSpawn)
				humanoid.WalkSpeed = equip(player, "Boots")
				giveLoadout(player, s)
			elseif s.phase == "lobby" then
				character:PivotTo(lobby.spawnCFrame)
			end
		end)
		-- Dying drops whatever is in your tank.
		humanoid.Died:Connect(function()
			if #s.carried > 0 then
				s.shiftLost += #s.carried
				table.clear(s.carried)
				markDirty(player)
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	local s = sessions[player]
	if s then
		clearMonsters(s)
		removeRoomba(s)
	end
	sessions[player] = nil
	releaseFactory(player)
end)

-- ===== Starter Pack: granted once per account =====
Monetization.onPassOwned(function(player: Player, passKey: string)
	if passKey ~= "StarterPack" then
		return
	end
	local d = data(player)
	if not d or d.starterClaimed then
		return
	end
	local pack = Config.STARTER_PACK
	d.starterClaimed = true
	for _, id in pack.weapons do
		d.weapons[id] = true
	end
	d.weapon = pack.weapons[#pack.weapons]
	d.research += pack.research
	d.frenzyShifts += pack.frenzyShifts
	PlayerData.addCash(player, pack.cash)
	PlayerData.save(player)
	notify(player, "Starter Pack unlocked! Enjoy your new gear.", "rare")
end)

-- ===== Requests from clients =====
local function rateLimited(player: Player): boolean
	local s = sessions[player]
	if not s then
		return true
	end
	local t = os.clock()
	if t - s.lastRequest < 0.15 then
		return true
	end
	s.lastRequest = t
	return false
end

GoToFactoryEvent.OnServerEvent:Connect(function(player, floor)
	if rateLimited(player) then
		return
	end
	local s = sessions[player]
	local d = data(player)
	if not s or not d or s.phase ~= "lobby" then
		return
	end
	if type(floor) == "number" and floor == floor then
		s.floor = math.clamp(math.floor(floor), 1, Config.maxFloor(d.prestige))
	end
	if not s.factory then
		s.factory = claimFactory(player)
		if not s.factory then
			notify(player, "Every factory floor is busy. Try another server!", "warn")
			return
		end
		player:SetAttribute("FactoryIndex", s.factory.index)
	end
	task.spawn(runShift, player, s)
end)

BuyEquipmentEvent.OnServerEvent:Connect(function(player, id)
	if rateLimited(player) or type(id) ~= "string" or not Config.Equipment[id] then
		return
	end
	local d = data(player)
	if not d then
		return
	end
	local current = d.equipment[id] or 0
	local cost = Config.equipmentCost(id, current)
	if not cost then
		notify(player, "Already maxed!", "warn")
		return
	end
	if not PlayerData.trySpend(player, cost) then
		notify(player, "Not enough cash", "warn")
		return
	end
	d.equipment[id] = current + 1
	PlayerData.changed(player)
	notify(player, Config.Equipment[id].name .. " upgraded!", "good")
end)

UnlockSkillEvent.OnServerEvent:Connect(function(player, id)
	if rateLimited(player) or type(id) ~= "string" then
		return
	end
	local d = data(player)
	local node = Config.SkillTree[id]
	if not d or not node then
		return
	end
	if not Config.canUnlock(d.skills, id) then
		notify(player, "Unlock the skills below it first", "warn")
		return
	end
	if d.research < node.cost then
		notify(player, "Not enough Research. Work more shifts!", "warn")
		return
	end
	d.research -= node.cost
	d.skills[id] = true
	PlayerData.changed(player)
	notify(player, node.name .. " unlocked!", "good")
end)

AttackEvent.OnServerEvent:Connect(function(player, aim)
	local s = sessions[player]
	local d = data(player)
	if not s or not d or (s.phase ~= "shift" and s.phase ~= "closing") then
		return
	end
	if typeof(aim) ~= "Vector3" or aim ~= aim or aim.Magnitude > 1e6 then
		return
	end
	-- Attack with whatever is in hand (bare hands = fists).
	local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local heldId = held and held:GetAttribute("WeaponId")
	local id = if type(heldId) == "string" and d.weapons[heldId] then heldId else "Fists"
	local def = Weapons.def(id)
	local t = os.clock()
	if t - s.lastAttack < def.cooldown * 0.85 or not hasAmmo(s, id) then
		return
	end
	s.lastAttack = t
	if def.ammo then
		s.ammo[id] -= 1
		if held then
			held:SetAttribute("Ammo", s.ammo[id])
		end
		if s.ammo[id] <= 0 then
			-- Out of ammo: drop it and switch to the best weapon left.
			task.delay(def.cooldown, function()
				if held then
					held:Destroy()
				end
				local nextId = bestArmed(player, s)
				equipWeapon(player, nextId)
				notify(player, ("%s is out of ammo! Switched to %s."):format(def.name, Weapons.def(nextId).name), "warn")
			end)
		end
	end
	local root = rootPart(player)
	local factory = s.factory
	if not root or not factory then
		return
	end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local targets = {}
	local alive = {}
	for _, m in s.monsters do
		if not m.ko then
			table.insert(targets, { position = m.part.Position, radius = m.size / 2 })
			table.insert(alive, m)
		end
	end
	local ignore = { player.Character :: Instance, factory.monsterFolder, factory.unloadPad }
	local hits, impact = Weapons.resolve(id, origin, aim, targets, ignore)
	if def.kind == "explosive" then
		local boom = Instance.new("Explosion")
		boom.Position = impact
		boom.BlastRadius = 0
		boom.BlastPressure = 0
		boom.DestroyJointRadiusPercent = 0
		boom.Parent = workspace
	end
	for _, hit in hits do
		damageMonster(player, s, alive[hit.index], hit.damage)
	end
end)

BuyWeaponEvent.OnServerEvent:Connect(function(player, id)
	if rateLimited(player) or type(id) ~= "string" then
		return
	end
	local d = data(player)
	local index = Config.WeaponIndex[id]
	if not d or not index or d.weapons[id] then
		return
	end
	-- Weapons unlock in order.
	local previous = Config.Weapons[index - 1]
	if previous and not d.weapons[previous.id] then
		notify(player, "Buy the " .. previous.name .. " first", "warn")
		return
	end
	local def = Config.Weapons[index]
	if not PlayerData.trySpend(player, def.cost) then
		notify(player, "Not enough cash", "warn")
		return
	end
	d.weapons[id] = true
	d.weapon = id
	PlayerData.changed(player)
	notify(player, def.name .. " bought and equipped!", "good")
end)

EquipWeaponEvent.OnServerEvent:Connect(function(player, id)
	if rateLimited(player) or type(id) ~= "string" then
		return
	end
	local d = data(player)
	local s = sessions[player]
	if not d or not s or not d.weapons[id] then
		return
	end
	d.weapon = id
	PlayerData.changed(player)
	if (s.phase == "shift" or s.phase == "closing") and hasAmmo(s, id) then
		equipWeapon(player, id)
	end
end)

-- Ammo upgrades: more ammo per shift for one weapon.
UpgradeAmmoEvent.OnServerEvent:Connect(function(player, id)
	if rateLimited(player) or type(id) ~= "string" then
		return
	end
	local d = data(player)
	local index = Config.WeaponIndex[id]
	if not d or not index or not d.weapons[id] then
		return
	end
	local def = Config.Weapons[index]
	local level = d.ammoLevels[id] or 0
	local cost = Config.ammoUpgradeCost(def, level)
	if not cost then
		notify(player, "Ammo already maxed!", "warn")
		return
	end
	if not PlayerData.trySpend(player, cost) then
		notify(player, "Not enough cash", "warn")
		return
	end
	d.ammoLevels[id] = level + 1
	PlayerData.changed(player)
	notify(player, ("%s ammo upgraded to %d per shift"):format(def.name, Config.weaponAmmo(def, level + 1)), "good")
end)

-- End Shift Early buttons, one per factory.
for i, factory in factories do
	factory.endShiftPrompt.Triggered:Connect(function(player)
		local s = sessions[player]
		if s and factoryOwner[i] == player and (s.phase == "shift" or s.phase == "closing") then
			s.endEarly = true
		end
	end)
end


PrestigeEvent.OnServerEvent:Connect(function(player)
	if rateLimited(player) then
		return
	end
	local s = sessions[player]
	local d = data(player)
	if not s or not d or s.phase ~= "lobby" then
		return
	end
	local cost = Config.prestigeCost(d.prestige)
	if d.cash < cost then
		notify(player, "You need $" .. Config.formatNumber(cost) .. " to prestige", "warn")
		return
	end
	-- Reset the run. Skills, Research, the Goo-dex and Robux items stay.
	d.prestige += 1
	d.cash = 0
	for id in d.equipment do
		d.equipment[id] = 0
	end
	d.weapons = { Fists = true }
	d.weapon = "Fists"
	d.ammoLevels = {}
	if d.starterClaimed then
		for _, id in Config.STARTER_PACK.weapons do
			d.weapons[id] = true
			d.weapon = id
		end
	end
	s.floor = Config.maxFloor(d.prestige)
	PlayerData.changed(player)
	PlayerData.save(player)
	local floor = Config.Floors[s.floor]
	notify(nil, ("%s reached Prestige %d!"):format(player.DisplayName, d.prestige), "rare")
	notify(player, ("Floor B%d unlocked: %s"):format(s.floor, floor.name), "good")
end)
