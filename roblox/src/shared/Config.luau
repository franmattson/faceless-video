--!strict
-- All tunable numbers for Meteor Goo Factory live here.
-- Change balance, prices and Robux product ids in this one file.

local Config = {}

Config.DATASTORE_NAME = "MeteorGooFactory_v1"
Config.AUTOSAVE_SECONDS = 120
Config.STARTING_CASH = 0

-- Plots: one per player, laid out in a ring around the spawn.
Config.MAX_PLOTS = 6
Config.PLOT_SIZE = 110
Config.PLOT_RING_RADIUS = 150

-- Meteors and gloops
Config.MAX_GLOOPS_PER_PLOT = 25
Config.GLOOP_LIFETIME = 75 -- seconds before an uncollected gloop evaporates
Config.METEOR_FALL_TIME = 1.4

-- Gloop species. weight = relative chance at luck 0.
-- Odds are shown to players in the shop (Roblox rule for anything that changes random odds).
Config.Gloops = {
	{ id = "Gloop", name = "Gloop", value = 5, weight = 600, color = Color3.fromRGB(120, 220, 90), size = 2.2 },
	{ id = "Fizzpop", name = "Fizzpop", value = 18, weight = 250, color = Color3.fromRGB(255, 120, 200), size = 2.4 },
	{ id = "Murkling", name = "Murkling", value = 60, weight = 100, color = Color3.fromRGB(80, 110, 60), size = 2.8 },
	{ id = "Chimeshard", name = "Chimeshard", value = 250, weight = 38, color = Color3.fromRGB(120, 200, 255), size = 2.6 },
	{ id = "Gobbet", name = "Golden Gobbet", value = 1200, weight = 10, color = Color3.fromRGB(255, 205, 60), size = 3.0 },
	{ id = "Voidwisp", name = "Void Wisp", value = 8000, weight = 2, color = Color3.fromRGB(110, 40, 200), size = 3.4 },
}
-- Gloops at or above this index trigger a server-wide "rare catch" shout.
Config.RARE_ANNOUNCE_INDEX = 5

-- Upgrades bought with in-game Cash. cost(level) = baseCost * growth ^ level
-- value(level) = values[level + 1] (level 0 is the free starting value)
Config.Upgrades = {
	Backpack = {
		order = 1,
		name = "Bigger Goo Tank",
		desc = "Carry more gloops at once",
		baseCost = 50,
		growth = 2.1,
		values = { 8, 14, 22, 32, 45, 60, 80, 105, 140, 200 },
		format = "%d gloops",
	},
	Conveyor = {
		order = 2,
		name = "Faster Conveyor",
		desc = "Factory processes gloops faster",
		baseCost = 80,
		growth = 2.25,
		values = { 2.0, 1.6, 1.3, 1.05, 0.85, 0.7, 0.55, 0.45, 0.35, 0.25 },
		format = "%.2fs per gloop",
	},
	MeteorRate = {
		order = 3,
		name = "Meteor Magnet",
		desc = "Meteors land on your plot more often",
		baseCost = 120,
		growth = 2.3,
		values = { 7.0, 5.8, 4.8, 4.0, 3.3, 2.7, 2.2, 1.8, 1.5, 1.2 },
		format = "every %.1fs",
	},
	Luck = {
		order = 4,
		name = "Lucky Antenna",
		desc = "Rarer gloops fall more often",
		baseCost = 400,
		growth = 2.6,
		values = { 0, 0.15, 0.3, 0.5, 0.75, 1.0, 1.4, 1.9, 2.5 },
		format = "+%.0f%% luck",
		percent = true,
	},
	Bottler = {
		order = 5,
		name = "Goo Bottler",
		desc = "Bottled goo sells for more",
		baseCost = 300,
		growth = 4.0,
		values = { 1, 1.5, 2.25, 3.4, 5, 7.5 },
		format = "x%.2f sell value",
	},
}

-- Recycle (rebirth): reset upgrades and cash for a permanent cash multiplier.
Config.REBIRTH_BASE_COST = 250000
Config.REBIRTH_COST_GROWTH = 3
Config.REBIRTH_MULT_PER = 0.5 -- +50% cash per rebirth

-- ===== Robux =====
-- Create these on the Creator Dashboard, then paste the numeric ids here.
-- An id of 0 means "not set up yet": the shop shows it as Coming soon.
Config.GamePasses = {
	DoubleCash = { id = 0, name = "2x Cash", desc = "Every bottle sells for double, forever", price = 199 },
	AutoVacuum = { id = 0, name = "Auto Vacuum", desc = "Gloops on your plot fly into the hopper by themselves", price = 299 },
	MegaTank = { id = 0, name = "Mega Tank", desc = "Carry twice as many gloops", price = 99 },
	LuckyCharm = { id = 0, name = "Lucky Charm", desc = "+100% luck on every meteor", price = 249 },
}

-- Developer products (can be bought again and again).
-- Cash packs scale with the buyer's own income so they stay useful late game.
Config.Products = {
	CashSmall = { id = 0, name = "Pile of Cash", desc = "10 minutes of income", kind = "cash", minutes = 10, minimum = 500, price = 25 },
	CashLarge = { id = 0, name = "Vault of Cash", desc = "1 hour of income", kind = "cash", minutes = 60, minimum = 5000, price = 99 },
	MeteorStorm = { id = 0, name = "Meteor Storm", desc = "Everyone in the server gets 3x meteors and +50% luck for 5 minutes", kind = "storm", seconds = 300, price = 49 },
}
Config.STORM_RATE_MULT = 3
Config.STORM_LUCK_BONUS = 0.5

function Config.upgradeCost(id: string, level: number): number?
	local u = Config.Upgrades[id]
	if not u or level >= #u.values - 1 then
		return nil -- maxed
	end
	return math.floor(u.baseCost * u.growth ^ level)
end

function Config.upgradeValue(id: string, level: number): number
	local u = Config.Upgrades[id]
	return u.values[math.clamp(level + 1, 1, #u.values)]
end

function Config.rebirthCost(rebirths: number): number
	return math.floor(Config.REBIRTH_BASE_COST * Config.REBIRTH_COST_GROWTH ^ rebirths)
end

-- Chance table after luck. Luck boosts every non-common weight by (1 + luck * tier/2).
function Config.gloopWeights(luck: number): { number }
	local weights = {}
	for i, g in Config.Gloops do
		local boost = if i == 1 then 1 else 1 + luck * (i - 1) / 2
		weights[i] = g.weight * boost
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

return Config
