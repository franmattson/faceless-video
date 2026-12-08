-- Global all-time leaderboard (total cash earned), shown on a board next to
-- every hopper. Scores live in an OrderedDataStore shared by all servers.
-- Before the game is published that store is unavailable, so the board
-- falls back to ranking the players in this server.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Config = require(game.ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Leaderboard = {}

local ok, storeOrErr = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, Config.LEADERBOARD_STORE)
local store: OrderedDataStore? = if ok then storeOrErr else nil

local boards: { Frame } = {}
local nameCache: { [number]: string } = {}

type Entry = { userId: number, score: number }

local function nameFor(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local success, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	nameCache[userId] = if success then name else "Player " .. userId
	return nameCache[userId]
end

local GOLD = Color3.fromRGB(255, 205, 60)
local SILVER = Color3.fromRGB(210, 215, 225)
local BRONZE = Color3.fromRGB(215, 140, 80)

local function draw(board: Frame, title: string, entries: { Entry })
	board:ClearAllChildren()
	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, 0, 0, 70)
	header.BackgroundColor3 = Color3.fromRGB(60, 45, 100)
	header.Font = Enum.Font.FredokaOne
	header.TextScaled = true
	header.TextColor3 = GOLD
	header.Text = title
	header.Parent = board
	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, 0, 0, 28)
	sub.Position = UDim2.new(0, 0, 0, 72)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.FredokaOne
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(180, 170, 210)
	sub.Text = "All-time cash earned"
	sub.Parent = board
	if #entries == 0 then
		local empty = sub:Clone()
		empty.Position = UDim2.new(0, 0, 0, 250)
		empty.Text = "No scores yet. Be the first!"
		empty.Parent = board
		return
	end
	for rank, entry in entries do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -30, 0, 46)
		row.Position = UDim2.new(0, 15, 0, 104 + (rank - 1) * 49)
		row.BackgroundColor3 = if rank % 2 == 1 then Color3.fromRGB(38, 34, 56) else Color3.fromRGB(30, 27, 44)
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if rank == 1 then GOLD elseif rank == 2 then SILVER elseif rank == 3 then BRONZE else Color3.new(1, 1, 1)
		row.Text = ("  #%d  %s   $%s"):format(rank, nameFor(entry.userId), Config.formatNumber(entry.score))
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.Parent = row
		row.Parent = board
	end
end

local function serverEntries(): { Entry }
	local entries = {}
	for _, player in Players:GetPlayers() do
		local d = PlayerData.get(player)
		if d then
			table.insert(entries, { userId = player.UserId, score = math.floor(d.totalEarned) })
		end
	end
	table.sort(entries, function(a, b)
		return a.score > b.score
	end)
	while #entries > Config.LEADERBOARD_SIZE do
		table.remove(entries)
	end
	return entries
end

local function globalEntries(): { Entry }?
	if not store then
		return nil
	end
	local success, pages = pcall(function()
		return store:GetSortedAsync(false, Config.LEADERBOARD_SIZE)
	end)
	if not success then
		return nil
	end
	local entries = {}
	for _, item in pages:GetCurrentPage() do
		local userId = tonumber(string.match(item.key, "%d+"))
		if userId then
			table.insert(entries, { userId = userId, score = item.value })
		end
	end
	return entries
end

-- Push one player's all-time score to the global store.
function Leaderboard.submit(player: Player)
	local d = PlayerData.get(player)
	if not store or not d or d.totalEarned <= 0 then
		return
	end
	pcall(function()
		(store :: OrderedDataStore):SetAsync("u_" .. player.UserId, math.floor(d.totalEarned))
	end)
end

function Leaderboard.refresh()
	local entries = globalEntries()
	local title = "TOP GOO TYCOONS"
	if not entries then
		entries = serverEntries()
		title = "TOP IN THIS SERVER"
	end
	for _, board in boards do
		draw(board, title, entries)
	end
end

function Leaderboard.start(frames: { Frame })
	boards = frames
	task.spawn(function()
		while true do
			Leaderboard.refresh()
			task.wait(Config.LEADERBOARD_REFRESH)
		end
	end)
end

-- After a shift: save the new score, and redraw right away in fallback mode
-- (the global board refreshes on its own timer to stay within limits).
function Leaderboard.onShiftEnd(player: Player)
	task.spawn(function()
		Leaderboard.submit(player)
		if not store then
			Leaderboard.refresh()
		end
	end)
end

Players.PlayerRemoving:Connect(Leaderboard.submit)

return Leaderboard
