-- Game passes and developer products. Everything is granted on the server.
-- ProcessReceipt only returns PurchaseGranted after the grant is saved,
-- and remembers receipt ids so a purchase is never granted twice.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Config = require(game.ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Monetization = {}

local owned: { [Player]: { [string]: boolean } } = {}
local incomePerShift: (Player) -> number = function()
	return 0
end

local passCallbacks: { (Player, string) -> () } = {}

-- Called whenever we learn a player owns a pass (on join or right after buying).
function Monetization.onPassOwned(callback: (Player, string) -> ())
	table.insert(passCallbacks, callback)
end

local function passOwned(player: Player, passKey: string)
	for _, cb in passCallbacks do
		task.spawn(cb, player, passKey)
	end
end

local passKeyById: { [number]: string } = {}
for passKey, pass in Config.GamePasses do
	if pass.id ~= 0 then
		passKeyById[pass.id] = passKey
	end
end

local productKeyById: { [number]: string } = {}
for productKey, product in Config.Products do
	if product.id ~= 0 then
		productKeyById[product.id] = productKey
	end
end

function Monetization.hasPass(player: Player, passKey: string): boolean
	local t = owned[player]
	return t ~= nil and t[passKey] == true
end

function Monetization.ownedPasses(player: Player): { [string]: boolean }
	return owned[player] or {}
end

local ammoRefill: (Player) -> boolean = function()
	return false
end

-- The game loop refills ammo; returns false when the player is not on a shift.
function Monetization.setAmmoRefill(fn: (Player) -> boolean)
	ammoRefill = fn
end

-- The game loop tells us what one shift is worth, to size cash packs.
function Monetization.setIncomeFunction(fn: (Player) -> number)
	incomePerShift = fn
end

function Monetization.loadPasses(player: Player)
	local t = {}
	owned[player] = t
	for passKey, pass in Config.GamePasses do
		if pass.id ~= 0 then
			task.spawn(function()
				local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
				if ok and has then
					t[passKey] = true
					PlayerData.changed(player)
					passOwned(player, passKey)
				end
			end)
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	local passKey = passKeyById[passId]
	if purchased and passKey and owned[player] then
		owned[player][passKey] = true
		PlayerData.changed(player)
		passOwned(player, passKey)
	end
end)

-- Studio-only testing: pretend this player owns every game pass.
function Monetization.devGrantAllPasses(player: Player)
	if not game:GetService("RunService"):IsStudio() or not owned[player] then
		return
	end
	for passKey in Config.GamePasses do
		if not owned[player][passKey] then
			owned[player][passKey] = true
			passOwned(player, passKey)
		end
	end
	PlayerData.changed(player)
end

local function grantProduct(player: Player, productKey: string): boolean
	local product = Config.Products[productKey]
	local data = PlayerData.get(player)
	if not data then
		return false
	end
	if product.kind == "cash" then
		local amount = math.max(product.minimum, math.floor(incomePerShift(player) * product.shifts))
		PlayerData.addCash(player, amount)
	elseif product.kind == "research" then
		data.research += product.amount
	elseif product.kind == "ammo" then
		-- Only grantable mid-shift; otherwise Roblox holds the purchase and retries.
		return ammoRefill(player)
	elseif product.kind == "frenzy" then
		data.frenzyShifts += product.shifts
	else
		return false
	end
	PlayerData.changed(player)
	return true
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries on next join
	end
	local data = PlayerData.get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local receiptId = tostring(receipt.PurchaseId)
	if data.receipts[receiptId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local productKey = productKeyById[receipt.ProductId]
	if not productKey then
		warn("[Monetization] unknown product id", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not grantProduct(player, productKey) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.receipts[receiptId] = true
	table.insert(data.receiptOrder, receiptId)
	if not PlayerData.save(player) then
		-- The grant is in memory but not saved yet. Ask Roblox to retry later:
		-- the receipt id above stops a second grant in this server, and if the
		-- server dies before any save, the retry grants it again on the next one.
		warn("[Monetization] could not save right after receipt", receiptId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

Players.PlayerRemoving:Connect(function(player)
	owned[player] = nil
end)

return Monetization
