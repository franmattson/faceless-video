-- Main game loop: plot ownership, meteors, catching, the factory and upgrades.
-- The client only ever asks; the server checks and decides everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)
local Monetization = require(script.Parent.Monetization)
local World = require(script.Parent.World)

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
local BuyUpgradeEvent = remote("BuyUpgrade")
local RebirthEvent = remote("Rebirth")
remotes.Parent = ReplicatedStorage

local plots = World.build()

type Session = {
	plot: World.Plot?,
	carried: { number }, -- gloop species indices in the tank
	queue: { number }, -- gloops waiting in the factory
	lastRequest: number,
	dirty: boolean,
	leaderCash: NumberValue,
	leaderRebirths: IntValue,
}
local sessions: { [Player]: Session } = {}
local plotOwner: { [number]: Player } = {}

-- ===== Derived stats (upgrades + passes + storm) =====
local function level(player: Player, id: string): number
	local data = PlayerData.get(player)
	return if data then data.upgrades[id] or 0 else 0
end

local function tankCapacity(player: Player): number
	local cap = Config.upgradeValue("Backpack", level(player, "Backpack"))
	if Monetization.hasPass(player, "MegaTank") then
		cap *= 2
	end
	return cap
end

local function luck(player: Player): number
	local l = Config.upgradeValue("Luck", level(player, "Luck"))
	if Monetization.hasPass(player, "LuckyCharm") then
		l += 1
	end
	if Monetization.stormActive() then
		l += Config.STORM_LUCK_BONUS
	end
	return l
end

local function meteorInterval(player: Player): number
	local t = Config.upgradeValue("MeteorRate", level(player, "MeteorRate"))
	if Monetization.stormActive() then
		t /= Config.STORM_RATE_MULT
	end
	return t
end

local function cashMultiplier(player: Player): number
	local data = PlayerData.get(player)
	local mult = Config.upgradeValue("Bottler", level(player, "Bottler"))
	if data then
		mult *= 1 + data.rebirths * Config.REBIRTH_MULT_PER
	end
	if Monetization.hasPass(player, "DoubleCash") then
		mult *= 2
	end
	return mult
end

local function averageGloopValue(player: Player): number
	local weights = Config.gloopWeights(luck(player))
	local total, sum = 0, 0
	for i, w in weights do
		total += w
		sum += w * Config.Gloops[i].value
	end
	return sum / total
end

-- Used to size cash packs: what this player earns per minute right now.
local function incomePerMinute(player: Player): number
	local perGloop = averageGloopValue(player) * cashMultiplier(player)
	local interval = math.max(meteorInterval(player), Config.upgradeValue("Conveyor", level(player, "Conveyor")))
	return perGloop * 60 / interval
end
Monetization.setIncomeFunction(incomePerMinute)

local function rollGloop(player: Player): number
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
	local data = PlayerData.get(player)
	if not s or not data then
		return
	end
	s.leaderCash.Value = math.floor(data.cash)
	s.leaderRebirths.Value = data.rebirths
	StateEvent:FireClient(player, {
		cash = data.cash,
		rebirths = data.rebirths,
		rebirthCost = Config.rebirthCost(data.rebirths),
		upgrades = data.upgrades,
		carried = #s.carried,
		capacity = tankCapacity(player),
		queue = #s.queue,
		luck = luck(player),
		cashMult = cashMultiplier(player),
		passes = Monetization.ownedPasses(player),
		stormEndsAt = Monetization.stormEndsAt(),
		serverTime = os.time(),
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

Monetization.setStormCallback(function(buyer: Player)
	notify(nil, buyer.DisplayName .. " started a METEOR STORM! 3x meteors for everyone!", "storm")
	local function refreshAll()
		for player in sessions do
			markDirty(player)
		end
	end
	refreshAll()
	-- Refresh again when the storm ends so luck and timers drop back.
	task.delay(Monetization.stormEndsAt() - os.time() + 1, refreshAll)
end)

-- ===== Gloops =====
local function bob(gloop: BasePart)
	local up = TweenService:Create(
		gloop,
		TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = gloop.Position + Vector3.new(0, 1, 0) }
	)
	up:Play()
end

local function catchGloop(player: Player, gloop: BasePart, species: number)
	local s = sessions[player]
	if not s or gloop:GetAttribute("Taken") then
		return
	end
	if #s.carried >= tankCapacity(player) then
		if not gloop:GetAttribute("FullWarned") then
			gloop:SetAttribute("FullWarned", true)
			notify(player, "Tank full! Unload at the green pad.", "warn")
			task.delay(3, function()
				if gloop.Parent then
					gloop:SetAttribute("FullWarned", nil)
				end
			end)
		end
		return
	end
	gloop:SetAttribute("Taken", true)
	table.insert(s.carried, species)
	gloop:Destroy()
	markDirty(player)
	if species >= Config.RARE_ANNOUNCE_INDEX then
		notify(nil, player.DisplayName .. " caught a " .. Config.Gloops[species].name .. "!", "rare")
	end
end

local function spawnGloop(plot: World.Plot, owner: Player, position: Vector3, species: number)
	local info = Config.Gloops[species]
	local gloop = Instance.new("Part")
	gloop.Name = info.id
	gloop.Shape = Enum.PartType.Ball
	gloop.Size = Vector3.one * info.size
	gloop.Position = position + Vector3.new(0, info.size / 2, 0)
	gloop.Anchored = true
	gloop.CanCollide = false
	gloop.Color = info.color
	gloop.Material = if species >= 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	gloop:SetAttribute("Species", species)
	if species >= 3 then
		local light = Instance.new("PointLight")
		light.Color = info.color
		light.Range = 6 + species * 2
		light.Parent = gloop
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 30)
	gui.StudsOffset = Vector3.new(0, info.size, 0)
	gui.MaxDistance = 60
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = info.color
	label.TextStrokeTransparency = 0.3
	label.Text = info.name
	label.Parent = gui
	gui.Parent = gloop
	gloop.Parent = plot.gloopFolder
	bob(gloop)

	gloop.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if player and player == owner then
			catchGloop(player, gloop, species)
		end
	end)
	Debris:AddItem(gloop, Config.GLOOP_LIFETIME)
end

local function dropMeteor(plot: World.Plot, owner: Player)
	if #plot.gloopFolder:GetChildren() >= Config.MAX_GLOOPS_PER_PLOT then
		return
	end
	local target = World.randomLandingSpot(plot)
	local species = rollGloop(owner)
	local rock = Instance.new("Part")
	rock.Shape = Enum.PartType.Ball
	rock.Size = Vector3.one * 3
	rock.Anchored = true
	rock.CanCollide = false
	rock.Material = Enum.Material.Basalt
	rock.Color = Color3.fromRGB(60, 40, 30)
	rock.Position = target + Vector3.new(math.random(-20, 20), 140, math.random(-20, 20))
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Color = Config.Gloops[species].color
	fire.Parent = rock
	rock.Parent = plot.model
	local fall = TweenService:Create(rock, TweenInfo.new(Config.METEOR_FALL_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target })
	fall:Play()
	fall.Completed:Once(function()
		rock:Destroy()
		local boom = Instance.new("Explosion")
		boom.Position = target
		boom.BlastPressure = 0
		boom.BlastRadius = 0
		boom.DestroyJointRadiusPercent = 0
		boom.Parent = workspace
		if sessions[owner] and plotOwner[plot.index] == owner then
			spawnGloop(plot, owner, target, species)
		end
	end)
end

-- ===== Factory =====
local function sendDownConveyor(plot: World.Plot, species: number)
	local info = Config.Gloops[species]
	local jar = Instance.new("Part")
	jar.Shape = Enum.PartType.Cylinder
	jar.Size = Vector3.new(2.2, 1.6, 1.6)
	jar.Anchored = true
	jar.CanCollide = false
	jar.Color = info.color
	jar.Material = Enum.Material.Glass
	jar.Transparency = 0.2
	jar.CFrame = CFrame.new(plot.conveyorStart) * CFrame.Angles(0, 0, math.rad(90))
	jar.Parent = plot.model
	local move = TweenService:Create(jar, TweenInfo.new(2.5, Enum.EasingStyle.Linear), {
		CFrame = CFrame.new(plot.conveyorEnd) * CFrame.Angles(0, 0, math.rad(90)),
	})
	move:Play()
	move.Completed:Once(function()
		jar:Destroy()
	end)
end

local function processOne(player: Player, s: Session)
	local species = table.remove(s.queue, 1)
	if not species or not s.plot then
		return
	end
	sendDownConveyor(s.plot, species)
	local value = Config.Gloops[species].value * cashMultiplier(player)
	PlayerData.addCash(player, value)
end

local function unload(player: Player)
	local s = sessions[player]
	if not s or #s.carried == 0 then
		return
	end
	for _, species in s.carried do
		table.insert(s.queue, species)
	end
	notify(player, ("Unloaded %d gloops into the hopper"):format(#s.carried), "good")
	table.clear(s.carried)
	markDirty(player)
end

local function autoVacuum(player: Player, s: Session)
	local plot = s.plot
	if not plot or #s.queue >= 300 then
		return
	end
	for _, gloop in plot.gloopFolder:GetChildren() do
		local species = gloop:GetAttribute("Species")
		if gloop:IsA("BasePart") and species and not gloop:GetAttribute("Taken") then
			gloop:SetAttribute("Taken", true)
			table.insert(s.queue, species)
			local fly = TweenService:Create(gloop, TweenInfo.new(0.6), { Position = plot.hopper.Position, Size = Vector3.one * 0.5 })
			fly:Play()
			fly.Completed:Once(function()
				gloop:Destroy()
			end)
		end
	end
	markDirty(player)
end

-- One loop per owned plot: meteors, factory and vacuum all tick here.
local function runPlot(player: Player, s: Session)
	local nextMeteor = os.clock() + 1
	local nextProcess = os.clock()
	local nextVacuum = os.clock()
	while sessions[player] == s do
		local now = os.clock()
		if now >= nextMeteor then
			nextMeteor = now + meteorInterval(player)
			if s.plot then
				dropMeteor(s.plot, player)
			end
		end
		if now >= nextProcess then
			nextProcess = now + Config.upgradeValue("Conveyor", level(player, "Conveyor"))
			if #s.queue > 0 then
				processOne(player, s)
			end
		end
		if now >= nextVacuum then
			nextVacuum = now + 1
			if Monetization.hasPass(player, "AutoVacuum") then
				autoVacuum(player, s)
			end
		end
		task.wait(0.1)
	end
end

-- ===== Player lifecycle =====
local function claimPlot(player: Player): World.Plot?
	for i, plot in plots do
		if not plotOwner[i] then
			plotOwner[i] = player
			plot.signLabel.Text = player.DisplayName .. "'s Goo Factory"
			return plot
		end
	end
	return nil
end

local function releasePlot(player: Player)
	for i, owner in plotOwner do
		if owner == player then
			plotOwner[i] = nil
			plots[i].signLabel.Text = "Empty plot"
			plots[i].gloopFolder:ClearAllChildren()
		end
	end
end

local function onPlayerAdded(player: Player)
	local data = PlayerData.load(player)
	if not data then
		return
	end
	Monetization.loadPasses(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local cash = Instance.new("NumberValue")
	cash.Name = "Cash"
	cash.Parent = leaderstats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Recycles"
	rebirths.Parent = leaderstats
	leaderstats.Parent = player

	local s: Session = {
		plot = claimPlot(player),
		carried = {},
		queue = {},
		lastRequest = 0,
		dirty = true,
		leaderCash = cash,
		leaderRebirths = rebirths,
	}
	sessions[player] = s

	local plot = s.plot
	if not plot then
		notify(player, "This server is full of factories. Try another server!", "warn")
		return
	end

	local padDebounce = false
	plot.depositPad.Touched:Connect(function(hit)
		if padDebounce then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		if character and Players:GetPlayerFromCharacter(character) == player then
			padDebounce = true
			unload(player)
			task.delay(0.5, function()
				padDebounce = false
			end)
		end
	end)

	local function onCharacter(character: Model)
		-- Wait a frame so the default spawn finishes, then move to the plot.
		task.defer(function()
			if character.Parent and s.plot then
				character:PivotTo(s.plot.spawnCFrame)
			end
		end)
		-- Dying spills the tank: a small, fair penalty.
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			table.clear(s.carried)
			markDirty(player)
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end

	task.spawn(runPlot, player, s)
	notify(player, "Catch the gloops that fall from the sky, then unload them at the green pad!", "info")
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
	releasePlot(player)
end)

-- ===== Requests from clients =====
local function rateLimited(player: Player): boolean
	local s = sessions[player]
	if not s then
		return true
	end
	local now = os.clock()
	if now - s.lastRequest < 0.15 then
		return true
	end
	s.lastRequest = now
	return false
end

BuyUpgradeEvent.OnServerEvent:Connect(function(player, upgradeId)
	if rateLimited(player) or type(upgradeId) ~= "string" or not Config.Upgrades[upgradeId] then
		return
	end
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local current = data.upgrades[upgradeId] or 0
	local cost = Config.upgradeCost(upgradeId, current)
	if not cost then
		notify(player, "Already maxed!", "warn")
		return
	end
	if not PlayerData.trySpend(player, cost) then
		notify(player, "Not enough cash", "warn")
		return
	end
	data.upgrades[upgradeId] = current + 1
	PlayerData.changed(player)
	notify(player, Config.Upgrades[upgradeId].name .. " upgraded!", "good")
end)

RebirthEvent.OnServerEvent:Connect(function(player)
	if rateLimited(player) then
		return
	end
	local data = PlayerData.get(player)
	local s = sessions[player]
	if not data or not s then
		return
	end
	local cost = Config.rebirthCost(data.rebirths)
	if data.cash < cost then
		notify(player, "You need " .. Config.formatNumber(cost) .. " cash to recycle", "warn")
		return
	end
	data.cash = 0
	data.rebirths += 1
	for id in data.upgrades do
		data.upgrades[id] = 0
	end
	table.clear(s.carried)
	table.clear(s.queue)
	PlayerData.changed(player)
	PlayerData.save(player)
	notify(nil, player.DisplayName .. " recycled their factory! (x" .. data.rebirths .. ")", "rare")
end)
