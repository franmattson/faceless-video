-- Game passes and developer products. Everything is granted on the server.
-- ProcessReceipt only returns PurchaseGranted after the grant is saved,
-- and remembers receipt ids so a purchase is never granted twice.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Config = require(game.ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)

local Monetization = {}

local owned: { [Player]: { [string]: boolean } } = {}
local stormEndsAt = 0
local incomePerMinute: (Player) -> number = function()
	return 0
end
local onStorm: (Player) -> () = function() end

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

function Monetization.stormActive(): boolean
	return os.time() < stormEndsAt
end

function Monetization.stormEndsAt(): number
	return stormEndsAt
end

-- The game loop tells us how to value a cash pack and what to do when a storm starts.
function Monetization.setIncomeFunction(fn: (Player) -> number)
	incomePerMinute = fn
end

function Monetization.setStormCallback(fn: (Player) -> ())
	onStorm = fn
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
	end
end)

local function grantProduct(player: Player, productKey: string): boolean
	local product = Config.Products[productKey]
	if product.kind == "cash" then
		local amount = math.max(product.minimum, math.floor(incomePerMinute(player) * product.minutes))
		PlayerData.addCash(player, amount)
		return true
	elseif product.kind == "storm" then
		stormEndsAt = math.max(stormEndsAt, os.time()) + product.seconds
		onStorm(player)
		return true
	end
	return false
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
