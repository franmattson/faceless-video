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
}

type Phase = "lobby" | "descending" | "shift" | "closing" | "ascending"

type Session = {
	factory: World.Factory?,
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

local function luck(player: Player): number
	local l = skill(player, "luck")
	if Monetization.hasPass(player, "LuckyCharm") then
		l += 1
	end
	if frenzy(player) then
		l += Config.FRENZY_LUCK_BONUS
	end
	return l
end

local function spawnInterval(player: Player): number
	local t = Config.BASE_SPAWN_INTERVAL / (1 + skill(player, "spawnRate"))
	if frenzy(player) then
		t /= Config.FRENZY_RATE_MULT
	end
	return t
end

local function shiftSeconds(player: Player): number
	local t = Config.BASE_SHIFT_SECONDS + skill(player, "shiftSeconds")
	if Monetization.hasPass(player, "LongShifts") then
		t += 60
	end
	return t
end

local function cashMultiplier(player: Player): number
	local mult = 1 + skill(player, "cashMult")
	if Monetization.hasPass(player, "DoubleCash") then
		mult *= 2
	end
	return mult
end

local function averageMonsterValue(player: Player): number
	local weights = Config.gloopWeights(luck(player))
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
	local weights = Config.gloopWeights(luck(player))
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
		carried = #s.carried,
		capacity = tankCapacity(player),
		queue = #s.queue,
		shiftEarned = s.shiftEarned,
		luck = luck(player),
		cashMult = cashMultiplier(player),
		shiftSeconds = shiftSeconds(player),
		passes = Monetization.ownedPasses(player),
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
local function makeMonsterPart(species: number, position: Vector3): BasePart
	local info = Config.Gloops[species]
	local body = Instance.new("Part")
	body.Name = info.id
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.one * info.size
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.Color = info.color
	body.Material = if species >= 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	body.CFrame = CFrame.new(position + Vector3.new(0, info.size / 2, 0))
	-- Two eyes so they read as creatures, not balls.
	for _, side in { -1, 1 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * info.size * 0.28
		eye.Color = Color3.new(1, 1, 1)
		eye.Anchored = true
		eye.CanCollide = false
		eye.CanQuery = false
		eye.CFrame = body.CFrame * CFrame.new(side * info.size * 0.2, info.size * 0.15, -info.size * 0.42)
		eye.Parent = body
	end
	if species >= 3 then
		local light = Instance.new("PointLight")
		light.Color = info.color
		light.Range = 6 + species * 2
		light.Parent = body
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 28)
	gui.StudsOffset = Vector3.new(0, info.size, 0)
	gui.MaxDistance = 50
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = info.color
	label.TextStrokeTransparency = 0.3
	label.Text = info.name
	label.Parent = gui
	gui.Parent = body
	return body
end

local function spawnMonster(player: Player, s: Session)
	local factory = s.factory
	if not factory or #s.monsters >= Config.MAX_MONSTERS then
		return
	end
	local species = rollSpecies(player)
	local vent = factory.vents[math.random(1, #factory.vents)]
	local body = makeMonsterPart(species, vent.Position)
	body.Parent = factory.monsterFolder
	table.insert(s.monsters, { part = body, species = species, target = World.randomFloorPoint(factory) })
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

local function moveMonsters(player: Player, s: Session, dt: number)
	local factory = s.factory
	if not factory then
		return
	end
	local root = rootPart(player)
	local playerPos = root and root.Position
	for _, m in s.monsters do
		local info = Config.Gloops[m.species]
		local pos = m.part.Position
		local flat = Vector3.new(pos.X, 0, pos.Z)
		local speed = Config.MONSTER_SPEED * info.speed
		-- Run from the player when they get close.
		if playerPos then
			local away = flat - Vector3.new(playerPos.X, 0, playerPos.Z)
			if away.Magnitude < 14 and away.Magnitude > 0.01 then
				m.target = World.clampToFloor(factory, flat + away.Unit * 20)
				speed *= 1.6
			end
		end
		local toTarget = m.target - flat
		if toTarget.Magnitude < 1.5 then
			m.target = World.randomFloorPoint(factory)
		else
			local step = toTarget.Unit * math.min(speed * dt, toTarget.Magnitude)
			local nextFlat = flat + step
			local hop = math.abs(math.sin(os.clock() * 8 + m.species)) * 0.6
			local newPos = Vector3.new(nextFlat.X, factory.origin.Y + info.size / 2 + hop, nextFlat.Z)
			placeMonster(m, CFrame.lookAt(newPos, newPos + step))
		end
	end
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
		if (m.part.Position - root.Position).Magnitude > reach + Config.Gloops[m.species].size / 2 then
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
			s.shiftBest = math.max(s.shiftBest, m.species)
			table.remove(s.monsters, i)
			local body = m.part
			for _, child in body:GetChildren() do
				if child:IsA("BasePart") then
					child:Destroy()
				end
			end
			local shrink = TweenService:Create(body, TweenInfo.new(0.25), { Size = Vector3.one * 0.2, Position = root.Position })
			shrink:Play()
			shrink.Completed:Once(function()
				body:Destroy()
			end)
			markDirty(player)
			if m.species >= Config.RARE_ANNOUNCE_INDEX then
				notify(nil, player.DisplayName .. " caught a " .. Config.Gloops[m.species].name .. "!", "rare")
			end
		end
	end
end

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
		if s.shiftBest >= Config.RARE_ANNOUNCE_INDEX - 1 then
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
	})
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
	table.clear(s.carried)
	table.clear(s.queue)
	clearMonsters(s)

	-- Ride down, in step with the client cinematic. The camera is still in the
	-- lobby at first, so moving the character now is never seen.
	setPhase(player, s, "descending", CINE.DESCEND)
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
	notify(player, "Shift started! Catch monsters and unload them before the factory closes.", "info")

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
		if t >= shiftEnds then
			break
		end
		if s.phase == "shift" and t >= shiftEnds - Config.CLOSING_WARNING_SECONDS then
			s.phase = "closing"
			markDirty(player)
			World.setVents(factory, false)
			notify(player, "FACTORY CLOSING! Get to the hopper!", "storm")
		end
		if s.phase == "shift" and clock >= nextSpawn then
			nextSpawn = clock + spawnInterval(player)
			spawnMonster(player, s)
		end
		moveMonsters(player, s, dt)
		catchNearby(player, s)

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
	end
	sessions[player] = nil
	releaseFactory(player)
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

GoToFactoryEvent.OnServerEvent:Connect(function(player)
	if rateLimited(player) then
		return
	end
	local s = sessions[player]
	if not s or s.phase ~= "lobby" then
		return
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
