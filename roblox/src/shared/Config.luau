--!strict
-- All tunable numbers for Meteor Goo Factory live here.
-- Balance, prices, the skill tree and Robux product ids are all in this one file.

local Config = {}

Config.DATASTORE_NAME = "MeteorGooFactory_v2"
Config.AUTOSAVE_SECONDS = 120
Config.STARTING_CASH = 0

-- ===== Shifts =====
-- Players wait in the lobby (menu), then ride the elevator down for a timed shift.
Config.MAX_FACTORIES = 8 -- one private factory floor per player
Config.BASE_SHIFT_SECONDS = 90
Config.CLOSING_WARNING_SECONDS = 10 -- vents stop this long before the shift ends
-- Elevator cinematics. The server and the client camera both follow these
-- timings (seconds from the start of each ride).
Config.Cinematic = {
	DESCEND = 7.5, -- lobby doors open, ride down, factory doors open, camera reveal
	DOOR_OPEN_AT = 5.4, -- factory elevator door slides open
	ASCEND = 6.5, -- doors shut, ride up, arrive back in the lobby
	TELEPORT_AT = 0.5, -- moved into the elevator (hidden by a fade)
	DOOR_CLOSE_AT = 0.9,
	LOBBY_AT = 4.3, -- moved back to the lobby
}

-- Global leaderboard (all-time cash earned) by the hopper.
Config.LEADERBOARD_STORE = "MeteorGooFactory_TotalEarned_v1"
Config.LEADERBOARD_SIZE = 10
Config.LEADERBOARD_REFRESH = 60
Config.BASE_SPAWN_INTERVAL = 2.2 -- seconds between monsters at the start
Config.MAX_MONSTERS = 30
Config.MONSTER_SPEED = 6

-- ===== Monsters (gloops) =====
-- weight = relative chance at luck 0. Odds are shown in the shop, as Roblox
-- requires for anything paid that changes random outcomes.
-- floor = nil: found on every floor. floor = n: only found on floor Bn.
-- body: the look built by MonsterModels.
Config.Gloops = {
	{ id = "Gloop", name = "Gloop", tier = 1, body = "blob", value = 5, hp = 20, weight = 600, color = Color3.fromRGB(120, 220, 90), size = 2.4, speed = 1.0 },
	{ id = "Fizzpop", name = "Fizzpop", tier = 2, body = "fizzy", value = 18, hp = 45, weight = 250, color = Color3.fromRGB(255, 120, 200), size = 2.5, speed = 1.3 },
	{ id = "Murkling", name = "Murkling", tier = 3, body = "lumpy", value = 60, hp = 120, weight = 100, color = Color3.fromRGB(80, 110, 60), size = 3.0, speed = 0.8 },
	{ id = "Chimeshard", name = "Chimeshard", tier = 4, body = "crystal", value = 250, hp = 260, weight = 38, color = Color3.fromRGB(120, 200, 255), size = 2.7, speed = 1.6 },
	{ id = "Gobbet", name = "Golden Gobbet", tier = 5, body = "royal", value = 1200, hp = 700, weight = 10, color = Color3.fromRGB(255, 205, 60), size = 3.0, speed = 1.9 },
	{ id = "Voidwisp", name = "Void Wisp", tier = 6, body = "ghost", value = 8000, hp = 2000, weight = 2, color = Color3.fromRGB(110, 40, 200), size = 3.2, speed = 2.3 },
	-- Floor signature monsters.
	{ id = "Corky", name = "Corky", floor = 1, tier = 2, body = "corked", value = 25, hp = 60, weight = 120, color = Color3.fromRGB(150, 230, 120), size = 2.6, speed = 1.1 },
	{ id = "Sludgemaw", name = "Sludgemaw", floor = 2, tier = 3, body = "maw", value = 90, hp = 180, weight = 80, color = Color3.fromRGB(110, 170, 50), size = 3.4, speed = 0.9 },
	{ id = "Prismite", name = "Prismite", floor = 3, tier = 4, body = "prism", value = 350, hp = 400, weight = 40, color = Color3.fromRGB(150, 220, 255), size = 2.8, speed = 1.7 },
	{ id = "Coinmunch", name = "Coinmunch", floor = 4, tier = 5, body = "coinmunch", value = 1500, hp = 900, weight = 22, color = Color3.fromRGB(240, 190, 60), size = 3.2, speed = 1.8 },
	{ id = "Riftling", name = "Riftling", floor = 5, tier = 6, body = "rift", value = 10000, hp = 2500, weight = 10, color = Color3.fromRGB(190, 70, 255), size = 3.3, speed = 2.4 },
}

-- Rarity tiers: label colour, Research for the first ever catch of a monster
-- in that tier (Goo-dex bonus), and whether a spawn is announced to the player.
Config.Tiers = {
	{ name = "COMMON", color = Color3.fromRGB(200, 200, 200), firstCatchResearch = 1 },
	{ name = "UNCOMMON", color = Color3.fromRGB(110, 230, 110), firstCatchResearch = 1 },
	{ name = "RARE", color = Color3.fromRGB(80, 170, 255), firstCatchResearch = 2 },
	{ name = "EPIC", color = Color3.fromRGB(190, 90, 255), firstCatchResearch = 3, alert = true },
	{ name = "LEGENDARY", color = Color3.fromRGB(255, 190, 40), firstCatchResearch = 5, alert = true },
	{ name = "MYTHIC", color = Color3.fromRGB(255, 70, 110), firstCatchResearch = 10, alert = true },
}
Config.CELEBRATE_TIER = 3 -- catches at or above this tier get the big banner

-- Knockouts: a monster at 0 HP is stunned for this long, then wakes up at
-- half health and runs again. Only knocked-out monsters can be vacuumed.
Config.KO_SECONDS = 10
Config.WAKE_HP_FRACTION = 0.5

-- ===== Weapons (bought with Cash, in this order) =====
-- kind: "melee" hits monsters in a cone in front of you,
--       "gun" hits the monster nearest your aim line,
--       "explosive" damages everything within splash of the impact.
Config.Weapons = {
	-- ammo: uses per shift (swings for melee, fuel for the chainsaw). nil = never runs out.
	{ id = "Fists", name = "Fists", kind = "melee", damage = 10, cooldown = 0.45, range = 6, cost = 0, desc = "Good old punches" },
	{ id = "Bat", name = "Bat", kind = "melee", damage = 22, cooldown = 0.6, range = 8, cost = 400, ammo = 60, desc = "Bonk. Longer reach" },
	{ id = "Knife", name = "Knife", kind = "melee", damage = 18, cooldown = 0.28, range = 6.5, cost = 1500, ammo = 100, desc = "Fast slashes" },
	{ id = "Pistol", name = "Pistol", kind = "gun", damage = 30, cooldown = 0.4, range = 60, cost = 5000, ammo = 48, desc = "Hit them from across the room" },
	{ id = "SMG", name = "SMG", kind = "gun", damage = 14, cooldown = 0.1, range = 50, cost = 15000, ammo = 240, desc = "Hold to spray" },
	{ id = "AssaultRifle", name = "Assault Rifle", kind = "gun", damage = 32, cooldown = 0.15, range = 80, cost = 45000, ammo = 180, desc = "Hard hitting and fast" },
	{ id = "Chainsaw", name = "Chainsaw", kind = "melee", damage = 26, cooldown = 0.08, range = 9, cost = 120000, ammo = 250, desc = "Shreds everything in front of you" },
	{ id = "RPG", name = "RPG", kind = "explosive", damage = 600, cooldown = 2.5, range = 90, splash = 12, cost = 350000, ammo = 4, desc = "One rocket, whole room" },
}
-- Per-weapon ammo upgrades (bought with Cash in the Weapons tab).
-- Each level adds AMMO_UPGRADE_STEP of the base ammo; cost grows per level.
Config.AMMO_UPGRADE_MAX = 6
Config.AMMO_UPGRADE_STEP = 0.35
Config.AMMO_UPGRADE_COST_FRACTION = 0.3 -- level 1 costs 30% of the weapon's price
Config.AMMO_UPGRADE_GROWTH = 1.9

function Config.weaponAmmo(def, level: number): number?
	if not def.ammo then
		return nil
	end
	return math.floor(def.ammo * (1 + Config.AMMO_UPGRADE_STEP * level))
end

function Config.ammoUpgradeCost(def, level: number): number?
	if not def.ammo or level >= Config.AMMO_UPGRADE_MAX then
		return nil
	end
	return math.floor(math.max(100, def.cost * Config.AMMO_UPGRADE_COST_FRACTION) * Config.AMMO_UPGRADE_GROWTH ^ level)
end

Config.WeaponIndex = {}
for i, w in Config.Weapons do
	Config.WeaponIndex[w.id] = i
end
Config.MELEE_CONE_DOT = 0.35 -- how wide a melee swing reaches (cosine of half angle)
Config.AIM_ASSIST_STUDS = 2.5 -- gun shots snap to a monster this close to the aim line

Config.RARE_ANNOUNCE_TIER = 5 -- catches at or above this tier are shouted to the server

-- ===== Equipment (bought with Cash, many levels) =====
-- cost(level) = baseCost * growth ^ level; value(level) = values[level + 1]
Config.Equipment = {
	Tank = {
		order = 1,
		name = "Goo Tank",
		desc = "How many monsters you can carry",
		baseCost = 50,
		growth = 2.1,
		values = { 8, 14, 22, 32, 45, 60, 80, 105, 140, 200 },
		format = "%d monsters",
	},
	Vacuum = {
		order = 2,
		name = "Vacuum Nozzle",
		desc = "How far away you can suck monsters in",
		baseCost = 75,
		growth = 2.2,
		values = { 5, 6.5, 8, 9.5, 11, 13, 15, 17.5, 20 },
		format = "%.1f stud reach",
	},
	Boots = {
		order = 3,
		name = "Grip Boots",
		desc = "Run faster on the factory floor",
		baseCost = 100,
		growth = 2.3,
		values = { 16, 18, 20, 22, 24, 26, 28, 30 },
		format = "%d speed",
	},
	Conveyor = {
		order = 4,
		name = "Conveyor Motor",
		desc = "How fast the hopper turns monsters into cash",
		baseCost = 80,
		growth = 2.25,
		values = { 1.5, 1.2, 1.0, 0.8, 0.65, 0.5, 0.4, 0.3, 0.22 },
		format = "%.2fs per monster",
	},
}

-- ===== Skill tree (bought with Research, earned each shift) =====
-- requires = node ids that must be owned first. Each node is a one-time unlock.
-- Effects stack by adding up per stat.
Config.SkillTree = {
	-- Shift branch
	overtime1 = { name = "Overtime I", desc = "+20s per shift", cost = 1, requires = {}, stat = "shiftSeconds", amount = 20, col = 1, row = 1 },
	overtime2 = { name = "Overtime II", desc = "+30s per shift", cost = 3, requires = { "overtime1" }, stat = "shiftSeconds", amount = 30, col = 1, row = 2 },
	overtime3 = { name = "Overtime III", desc = "+45s per shift", cost = 8, requires = { "overtime2" }, stat = "shiftSeconds", amount = 45, col = 1, row = 3 },
	-- Vents branch
	vents1 = { name = "Wider Vents", desc = "Monsters spawn 15% faster", cost = 1, requires = {}, stat = "spawnRate", amount = 0.15, col = 2, row = 1 },
	vents2 = { name = "Extra Vents", desc = "Monsters spawn 25% faster", cost = 3, requires = { "vents1" }, stat = "spawnRate", amount = 0.25, col = 2, row = 2 },
	vents3 = { name = "Vent Overdrive", desc = "Monsters spawn 40% faster", cost = 8, requires = { "vents2" }, stat = "spawnRate", amount = 0.4, col = 2, row = 3 },
	-- Luck branch
	luck1 = { name = "Goo Sniffer", desc = "+25% luck", cost = 2, requires = {}, stat = "luck", amount = 0.25, col = 3, row = 1 },
	luck2 = { name = "Rare Radar", desc = "+50% luck", cost = 5, requires = { "luck1" }, stat = "luck", amount = 0.5, col = 3, row = 2 },
	luck3 = { name = "Void Lure", desc = "+100% luck", cost = 12, requires = { "luck2" }, stat = "luck", amount = 1.0, col = 3, row = 3 },
	-- Value branch
	value1 = { name = "Better Bottles", desc = "+25% cash", cost = 2, requires = {}, stat = "cashMult", amount = 0.25, col = 4, row = 1 },
	value2 = { name = "Fancy Labels", desc = "+50% cash", cost = 5, requires = { "value1" }, stat = "cashMult", amount = 0.5, col = 4, row = 2 },
	value3 = { name = "Goo Brand", desc = "+100% cash", cost = 12, requires = { "value2" }, stat = "cashMult", amount = 1.0, col = 4, row = 3 },
	-- Capstone needs one from two branches
	autoUnload = { name = "Pipe Network", desc = "Your tank empties into the hopper from anywhere", cost = 15, requires = { "overtime3", "vents3" }, stat = "autoUnload", amount = 1, col = 2, row = 4 },
}
Config.SKILL_COLUMNS = { "Shift", "Vents", "Luck", "Value" }

-- Research earned at the end of a shift.
Config.RESEARCH_PER_CAUGHT = 1 / 8
Config.RESEARCH_PER_RARE = 1 -- extra per monster at or above RARE_ANNOUNCE_INDEX - 1

-- ===== Prestige and factory floors =====
-- Prestiging resets cash, equipment and weapons (skills, Research, the Goo-dex
-- and anything bought with Robux stay) and unlocks the next floor down.
-- Deeper floors: monsters are worth more, have more health, and rares are likelier.
Config.Floors = {
	{ name = "Bottling Floor", decor = "bottling", wall = Color3.fromRGB(85, 88, 95), wallMat = Enum.Material.Concrete, floor = Color3.fromRGB(55, 58, 62), floorMat = Enum.Material.DiamondPlate, light = Color3.fromRGB(210, 255, 210), ambient = Color3.fromRGB(40, 45, 45), fog = Color3.fromRGB(10, 14, 10), value = 1, hp = 1, luck = 0 },
	{ name = "Sludge Works", decor = "sludge", wall = Color3.fromRGB(70, 80, 55), wallMat = Enum.Material.CorrodedMetal, floor = Color3.fromRGB(45, 55, 38), floorMat = Enum.Material.Slate, light = Color3.fromRGB(170, 255, 110), ambient = Color3.fromRGB(35, 50, 25), fog = Color3.fromRGB(20, 40, 10), value = 3, hp = 2, luck = 0.25 },
	{ name = "Crystal Caverns", decor = "crystal", wall = Color3.fromRGB(60, 70, 100), wallMat = Enum.Material.Slate, floor = Color3.fromRGB(45, 50, 70), floorMat = Enum.Material.Rock, light = Color3.fromRGB(140, 210, 255), ambient = Color3.fromRGB(30, 40, 65), fog = Color3.fromRGB(10, 20, 45), value = 9, hp = 4, luck = 0.5 },
	{ name = "Gold Vault", decor = "vault", wall = Color3.fromRGB(120, 95, 55), wallMat = Enum.Material.Marble, floor = Color3.fromRGB(200, 190, 170), floorMat = Enum.Material.Marble, light = Color3.fromRGB(255, 220, 140), ambient = Color3.fromRGB(60, 50, 30), fog = Color3.fromRGB(40, 30, 10), value = 27, hp = 8, luck = 0.8 },
	{ name = "The Void", decor = "void", wall = Color3.fromRGB(40, 20, 70), wallMat = Enum.Material.Glass, floor = Color3.fromRGB(15, 10, 25), floorMat = Enum.Material.Glass, light = Color3.fromRGB(200, 120, 255), ambient = Color3.fromRGB(40, 20, 60), fog = Color3.fromRGB(20, 0, 35), value = 81, hp = 16, luck = 1.2 },
}
Config.PRESTIGE_BASE_COST = 250000
Config.PRESTIGE_COST_GROWTH = 6 -- each prestige costs 6x the last
Config.PRESTIGE_CASH_BONUS = 0.25 -- +25% cash on every floor per prestige, forever

for i, floor in Config.Floors do
	floor.index = i
end

function Config.prestigeCost(prestige: number): number
	return math.floor(Config.PRESTIGE_BASE_COST * Config.PRESTIGE_COST_GROWTH ^ prestige)
end

function Config.maxFloor(prestige: number): number
	return math.min(prestige + 1, #Config.Floors)
end

-- ===== Robux =====
-- Create these on the Creator Dashboard, then paste the numeric ids here.
-- An id of 0 means "not set up yet": the shop shows it as Coming soon.
Config.GamePasses = {
	StarterPack = { id = 0, name = "Starter Pack", desc = "Bat, Knife AND Pistol, $10,000, 10 Research, 3 Frenzy shifts and the exclusive Goo Glow weapon skin. One time only!", price = 149 },
	DoubleCash = { id = 0, name = "2x Cash", desc = "Every monster sells for double, forever", price = 199 },
	AutoVacuum = { id = 0, name = "Hopper Drone", desc = "Every 5s a drone flies your tank to the hopper", price = 199 },
	MegaTank = { id = 0, name = "Mega Tank", desc = "Carry twice as many monsters", price = 99 },
	LuckyCharm = { id = 0, name = "Lucky Charm", desc = "+100% luck on every spawn", price = 249 },
	LongShifts = { id = 0, name = "Double Overtime", desc = "+60s on every shift", price = 149 },
	GooRoomba = { id = 0, name = "Goo Roomba", desc = "A robot buddy that scoops up knocked-out monsters and drives them to the hopper", price = 399 },
	BottomlessMags = { id = 0, name = "Bottomless Mags", desc = "+50% ammo on every weapon, forever", price = 199 },
}

-- What the Starter Pack pass gives, once, the first time we see you own it.
Config.STARTER_PACK = {
	weapons = { "Bat", "Knife", "Pistol" },
	cash = 10000,
	research = 10,
	frenzyShifts = 3,
	skin = "Goo Glow", -- exclusive glowing goo look on every weapon
}

-- Developer products (can be bought again and again).
Config.Products = {
	CashSmall = { id = 0, name = "Pile of Cash", desc = "About 3 shifts of cash", kind = "cash", shifts = 3, minimum = 500, price = 25 },
	CashLarge = { id = 0, name = "Vault of Cash", desc = "About 15 shifts of cash", kind = "cash", shifts = 15, minimum = 5000, price = 99 },
	Research = { id = 0, name = "Research Grant", desc = "+5 Research for the skill tree", kind = "research", amount = 5, price = 49 },
	AmmoRefill = { id = 0, name = "Ammo Refill", desc = "Refill every weapon right now (during a shift)", kind = "ammo", shiftOnly = true, price = 19 },
	Frenzy = { id = 0, name = "Monster Frenzy", desc = "Your next 3 shifts: 3x spawns and +50% luck", kind = "frenzy", shifts = 3, price = 49 },
}
Config.FRENZY_RATE_MULT = 3
Config.FRENZY_LUCK_BONUS = 0.5

-- ===== Random shift events (free, no Robux) =====
-- Boss: a giant version of the floor's signature monster drops in mid-shift.
Config.Boss = {
	CHANCE = 0.125, -- per shift (about 1 in 8)
	MIN_SHIFTS = 5, -- no bosses in a player's first few shifts
	-- never two shifts in a row
	WINDOW = { 0.3, 0.6 }, -- when it can appear, as a fraction of the shift
	SCALE = 3, -- size vs. the normal monster
	HP_MULT = 3, -- vs. the normal monster's floor-scaled health
	MIN_HP = 900,
	ESCAPE_SECONDS = 75, -- runs back into the vent if not beaten in time
	SPEED = 0.55, -- vs. the normal monster's speed
	STOMP_RANGE = 5, -- extra studs past its body
	STOMP_COOLDOWN = 3,
	STUN_SECONDS = 1.5,
	STUN_SPEED = 5,
	CASH_MULT = 40, -- reward = signature value x this x your cash multiplier
	MINIONS = 5, -- knocked-out minis it bursts into
	RESEARCH = 2, -- + floor number
}
-- Goo Frenzy: a free surprise burst of triple spawns.
Config.RandomFrenzy = { CHANCE = 0.35, SECONDS = 20, WINDOW = { 0.2, 0.75 } }
-- Shift modifiers, announced as the doors open.
Config.MODIFIER_CHANCE = 0.3
Config.Modifiers = {
	{ id = "DoubleRares", name = "DOUBLE RARES", desc = "+100% luck this shift" },
	{ id = "Stampede", name = "STAMPEDE", desc = "Monsters spawn faster and run faster" },
	{ id = "GoldRush", name = "GOLD RUSH", desc = "Everything sells for 1.5x this shift" },
	{ id = "Blackout", name = "BLACKOUT", desc = "The power's out! Use your flashlight. Everything sells for 1.5x" },
}

-- ===== Helpers =====
function Config.equipmentCost(id: string, level: number): number?
	local e = Config.Equipment[id]
	if not e or level >= #e.values - 1 then
		return nil -- maxed
	end
	return math.floor(e.baseCost * e.growth ^ level)
end

function Config.equipmentValue(id: string, level: number): number
	local e = Config.Equipment[id]
	return e.values[math.clamp(level + 1, 1, #e.values)]
end

-- Sum of one stat across the owned skill nodes.
function Config.skillStat(skills: { [string]: boolean }, stat: string): number
	local total = 0
	for id, node in Config.SkillTree do
		if skills[id] and node.stat == stat then
			total += node.amount
		end
	end
	return total
end

function Config.canUnlock(skills: { [string]: boolean }, id: string): boolean
	local node = Config.SkillTree[id]
	if not node or skills[id] then
		return false
	end
	for _, req in node.requires do
		if not skills[req] then
			return false
		end
	end
	return true
end

-- Chance table on a floor after luck. Luck boosts every non-common weight by
-- (1 + luck * (tier - 1) / 2). Other floors' signature monsters get weight 0.
function Config.gloopWeights(luck: number, floor: number?): { number }
	local weights = {}
	for i, g in Config.Gloops do
		if g.floor and g.floor ~= (floor or 1) then
			weights[i] = 0
		else
			local boost = 1 + luck * (g.tier - 1) / 2
			weights[i] = g.weight * boost
		end
	end
	return weights
end

function Config.formatNumber(n: number): string
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	while math.abs(n) >= 1000 and i < #suffixes do
		n /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(math.floor(n))
	end
	return string.format("%.2f%s", n, suffixes[i])
end

function Config.formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Config
