-- Loads, caches and saves each player's progress.
-- Every change to money goes through this module so saving stays consistent.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Config = require(game.ReplicatedStorage.Shared.Config)

-- GetDataStore throws in a place that was never published. Play on without
-- saving then, instead of crashing before the map is built.
local storeOk, storeOrErr = pcall(DataStoreService.GetDataStore, DataStoreService, Config.DATASTORE_NAME)
local store: DataStore? = if storeOk then storeOrErr else nil
if not store then
	warn("[PlayerData] saving is off (publish the place and enable Studio API access):", storeOrErr)
end

local PlayerData = {}

export type Data = {
	cash: number,
	totalEarned: number,
	research: number,
	shifts: number,
	frenzyShifts: number, -- shifts left on a bought Monster Frenzy
	equipment: { [string]: number },
	skills: { [string]: boolean },
	weapons: { [string]: boolean },
	weapon: string, -- weapon you start each shift holding
	ammoLevels: { [string]: number }, -- ammo upgrade level per weapon
	dex: { [string]: number }, -- catches per monster id (Goo-dex)
	starterClaimed: boolean,
	prestige: number,
	receipts: { [string]: boolean }, -- developer-product receipts already granted
	receiptOrder: { string },
}

local sessions: { [Player]: Data } = {}
local loadFailed: { [Player]: boolean } = {}
local changedCallbacks: { (Player) -> () } = {}

local function defaultData(): Data
	local equipment = {}
	for id in Config.Equipment do
		equipment[id] = 0
	end
	return {
		cash = Config.STARTING_CASH,
		totalEarned = 0,
		research = 0,
		shifts = 0,
		frenzyShifts = 0,
		equipment = equipment,
		skills = {},
		weapons = { Fists = true },
		weapon = "Fists",
		ammoLevels = {},
		dex = {},
		starterClaimed = false,
		prestige = 0,
		receipts = {},
		receiptOrder = {},
	}
end

local function reconcile(saved: any): Data
	local data = defaultData()
	if type(saved) ~= "table" then
		return data
	end
	data.cash = tonumber(saved.cash) or data.cash
	data.totalEarned = tonumber(saved.totalEarned) or 0
	data.research = tonumber(saved.research) or 0
	data.shifts = tonumber(saved.shifts) or 0
	data.frenzyShifts = tonumber(saved.frenzyShifts) or 0
	if type(saved.equipment) == "table" then
		for id in Config.Equipment do
			data.equipment[id] = tonumber(saved.equipment[id]) or 0
		end
	end
	if type(saved.skills) == "table" then
		for id in Config.SkillTree do
			data.skills[id] = saved.skills[id] == true or nil
		end
	end
	if type(saved.weapons) == "table" then
		for id in Config.WeaponIndex do
			if saved.weapons[id] == true then
				data.weapons[id] = true
			end
		end
	end
	if type(saved.weapon) == "string" and data.weapons[saved.weapon] then
		data.weapon = saved.weapon
	end
	if type(saved.ammoLevels) == "table" then
		for id in Config.WeaponIndex do
			data.ammoLevels[id] = tonumber(saved.ammoLevels[id])
		end
	end
	if type(saved.dex) == "table" then
		for _, g in Config.Gloops do
			data.dex[g.id] = tonumber(saved.dex[g.id])
		end
	end
	data.starterClaimed = saved.starterClaimed == true
	data.prestige = tonumber(saved.prestige) or 0
	if type(saved.receiptOrder) == "table" then
		for _, r in saved.receiptOrder do
			data.receipts[r] = true
			table.insert(data.receiptOrder, r)
		end
	end
	return data
end

local function key(player: Player): string
	return "p_" .. player.UserId
end

local function retry<T>(fn: () -> T, attempts: number): (boolean, T | string)
	local lastErr
	for i = 1, attempts do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		task.wait(1.5 * i)
	end
	return false, tostring(lastErr)
end

function PlayerData.load(player: Player): Data?
	local ok, result
	if store then
		ok, result = retry(function()
			return store:GetAsync(key(player))
		end, 4)
	else
		ok, result = false, "no datastore"
	end
	if not ok then
		-- Never overwrite a real save with defaults: play on, but do not save.
		warn("[PlayerData] load failed for", player.Name, result)
		loadFailed[player] = true
	end
	if not player.Parent then
		return nil
	end
	local data = reconcile(if ok then result else nil)
	sessions[player] = data
	return data
end

function PlayerData.get(player: Player): Data?
	return sessions[player]
end

function PlayerData.save(player: Player): boolean
	local data = sessions[player]
	if not data or loadFailed[player] or not store then
		return false
	end
	-- Keep only the most recent receipts so the save never grows without bound.
	while #data.receiptOrder > 50 do
		local old = table.remove(data.receiptOrder, 1)
		data.receipts[old] = nil
	end
	local payload = {
		cash = data.cash,
		totalEarned = data.totalEarned,
		research = data.research,
		shifts = data.shifts,
		frenzyShifts = data.frenzyShifts,
		equipment = data.equipment,
		skills = data.skills,
		weapons = data.weapons,
		weapon = data.weapon,
		ammoLevels = data.ammoLevels,
		dex = data.dex,
		starterClaimed = data.starterClaimed,
		prestige = data.prestige,
		receiptOrder = data.receiptOrder,
	}
	local ok, err = retry(function()
		return (store :: DataStore):UpdateAsync(key(player), function()
			return payload
		end)
	end, 3)
	if not ok then
		warn("[PlayerData] save failed for", player.Name, err)
	end
	return ok
end

function PlayerData.release(player: Player)
	PlayerData.save(player)
	sessions[player] = nil
	loadFailed[player] = nil
end

function PlayerData.onChanged(callback: (Player) -> ())
	table.insert(changedCallbacks, callback)
end

function PlayerData.changed(player: Player)
	for _, cb in changedCallbacks do
		task.spawn(cb, player)
	end
end

function PlayerData.addCash(player: Player, amount: number)
	local data = sessions[player]
	if not data then
		return
	end
	data.cash += amount
	if amount > 0 then
		data.totalEarned += amount
	end
	PlayerData.changed(player)
end

function PlayerData.trySpend(player: Player, amount: number): boolean
	local data = sessions[player]
	if not data or data.cash < amount then
		return false
	end
	data.cash -= amount
	PlayerData.changed(player)
	return true
end

-- Autosave loop and shutdown save.
task.spawn(function()
	while true do
		task.wait(Config.AUTOSAVE_SECONDS)
		for player in sessions do
			task.spawn(PlayerData.save, player)
		end
	end
end)

game:BindToClose(function()
	local pending = 0
	for player in sessions do
		pending += 1
		task.spawn(function()
			PlayerData.save(player)
			pending -= 1
		end)
	end
	local start = os.clock()
	while pending > 0 and os.clock() - start < 25 do
		task.wait(0.2)
	end
end)

Players.PlayerRemoving:Connect(PlayerData.release)

return PlayerData
