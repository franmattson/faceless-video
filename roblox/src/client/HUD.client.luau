-- Player HUD and shop, built in code. Only displays state and sends requests;
-- the server decides every purchase and price.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local state: any = nil

-- ===== Tiny UI helpers =====
local FONT = Enum.Font.FredokaOne
local PURPLE = Color3.fromRGB(45, 30, 75)
local GREEN = Color3.fromRGB(90, 220, 110)
local GOLD = Color3.fromRGB(255, 205, 60)

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local obj = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(obj :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = obj
	end
	obj.Parent = props.Parent
	return obj
end

local function corner(r: number)
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function label(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = FONT
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	return make("TextLabel", props)
end

local function button(props: { [string]: any }): TextButton
	props.Font = FONT
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	props.AutoButtonColor = true
	local b = make("TextButton", props, { corner(10) })
	return b
end

local gui = make("ScreenGui", {
	Name = "GooHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	Parent = player:WaitForChild("PlayerGui"),
})

-- ===== Top bar =====
local bar = make("Frame", {
	Size = UDim2.new(0, 420, 0, 64),
	Position = UDim2.new(0.5, -210, 0, 8),
	BackgroundColor3 = PURPLE,
	BackgroundTransparency = 0.15,
	Parent = gui,
}, { corner(14) })
local cashLabel = label({ Size = UDim2.new(0.5, -10, 0.6, 0), Position = UDim2.new(0, 10, 0, 4), Text = "$0", TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = bar })
local tankLabel = label({ Size = UDim2.new(0.5, -10, 0.6, 0), Position = UDim2.new(0.5, 0, 0, 4), Text = "Tank 0/8", TextColor3 = GREEN, TextXAlignment = Enum.TextXAlignment.Right, Parent = bar })
local infoLabel = label({ Size = UDim2.new(1, -20, 0.32, 0), Position = UDim2.new(0, 10, 0.64, 0), Text = "", TextColor3 = Color3.fromRGB(210, 200, 240), Parent = bar })

local stormLabel = label({
	Size = UDim2.new(0, 420, 0, 28),
	Position = UDim2.new(0.5, -210, 0, 76),
	Text = "",
	TextColor3 = Color3.fromRGB(255, 140, 80),
	Visible = false,
	Parent = gui,
})

-- ===== Notifications =====
local toastHolder = make("Frame", {
	Size = UDim2.new(0, 460, 0, 200),
	Position = UDim2.new(0.5, -230, 1, -260),
	BackgroundTransparency = 1,
	Parent = gui,
}, { make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 4) }) })

local TOAST_COLORS = {
	info = Color3.fromRGB(60, 50, 100),
	good = Color3.fromRGB(40, 120, 60),
	warn = Color3.fromRGB(150, 60, 40),
	rare = Color3.fromRGB(150, 110, 20),
	storm = Color3.fromRGB(170, 60, 20),
}

local function toast(text: string, kind: string)
	local t = label({
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 0.1,
		BackgroundColor3 = TOAST_COLORS[kind] or TOAST_COLORS.info,
		Text = "  " .. text .. "  ",
		Parent = toastHolder,
	})
	corner(8).Parent = t
	task.delay(4, function()
		local fade = TweenService:Create(t, TweenInfo.new(0.5), { BackgroundTransparency = 1, TextTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		t:Destroy()
	end)
end
Remotes.Notify.OnClientEvent:Connect(toast)

-- ===== Shop =====
local shopButton = button({
	Size = UDim2.new(0, 120, 0, 50),
	Position = UDim2.new(0, 12, 0.5, -60),
	BackgroundColor3 = GREEN,
	Text = "UPGRADES",
	Parent = gui,
})
local robuxButton = button({
	Size = UDim2.new(0, 120, 0, 50),
	Position = UDim2.new(0, 12, 0.5, 0),
	BackgroundColor3 = GOLD,
	TextColor3 = PURPLE,
	Text = "SHOP",
	Parent = gui,
})

local function panel(title: string): (Frame, ScrollingFrame)
	local frame = make("Frame", {
		Size = UDim2.new(0, 460, 0, 420),
		Position = UDim2.new(0.5, -230, 0.5, -200),
		BackgroundColor3 = PURPLE,
		Visible = false,
		Parent = gui,
	}, { corner(16) })
	label({ Size = UDim2.new(1, -70, 0, 40), Position = UDim2.new(0, 16, 0, 8), Text = title, TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	local close = button({ Size = UDim2.new(0, 40, 0, 40), Position = UDim2.new(1, -50, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X", Parent = frame })
	close.MouseButton1Click:Connect(function()
		frame.Visible = false
	end)
	local list = make("ScrollingFrame", {
		Size = UDim2.new(1, -24, 1, -64),
		Position = UDim2.new(0, 12, 0, 56),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = frame,
	}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	return frame, list
end

local function row(list: ScrollingFrame, order: number, title: string, desc: string, buttonColor: Color3): (TextLabel, TextLabel, TextButton)
	local r = make("Frame", {
		Size = UDim2.new(1, -8, 0, 72),
		BackgroundColor3 = Color3.fromRGB(70, 55, 110),
		LayoutOrder = order,
		Parent = list,
	}, { corner(10) })
	local titleLabel = label({ Size = UDim2.new(0.62, 0, 0.45, 0), Position = UDim2.new(0, 10, 0, 4), Text = title, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
	local descLabel = label({ Size = UDim2.new(0.62, 0, 0.38, 0), Position = UDim2.new(0, 10, 0.52, 0), Text = desc, TextColor3 = Color3.fromRGB(200, 190, 230), TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
	local b = button({ Size = UDim2.new(0.32, 0, 0.7, 0), Position = UDim2.new(0.66, 0, 0.15, 0), BackgroundColor3 = buttonColor, Text = "", Parent = r })
	return titleLabel, descLabel, b
end

-- Upgrade panel
local upgradeFrame, upgradeList = panel("Factory Upgrades")
local upgradeRows = {}
for id, u in Config.Upgrades do
	local titleLabel, descLabel, b = row(upgradeList, u.order, u.name, u.desc, GREEN)
	b.MouseButton1Click:Connect(function()
		Remotes.BuyUpgrade:FireServer(id)
	end)
	upgradeRows[id] = { title = titleLabel, desc = descLabel, button = b }
end
local _, rebirthDesc, rebirthButton = row(upgradeList, 100, "Recycle Factory", "", Color3.fromRGB(180, 80, 220))
rebirthButton.MouseButton1Click:Connect(function()
	Remotes.Rebirth:FireServer()
end)

-- Robux panel
local robuxFrame, robuxList = panel("Goo Shop")
local passButtons = {}
local order = 0
for key, pass in Config.GamePasses do
	order += 1
	local _, _, b = row(robuxList, order, pass.name, pass.desc, GOLD)
	b.TextColor3 = PURPLE
	b.Text = if pass.id == 0 then "Coming soon" else "R$ " .. pass.price
	b.MouseButton1Click:Connect(function()
		if pass.id ~= 0 and not (state and state.passes[key]) then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		end
	end)
	passButtons[key] = b
end
for _, product in Config.Products do
	order += 1
	local _, _, b = row(robuxList, 50 + order, product.name, product.desc, Color3.fromRGB(80, 200, 255))
	b.Text = if product.id == 0 then "Coming soon" else "R$ " .. product.price
	b.MouseButton1Click:Connect(function()
		if product.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.id)
		end
	end)
end
-- Odds disclosure for luck items.
local oddsLabel = label({
	Size = UDim2.new(1, -8, 0, 120),
	LayoutOrder = 999,
	TextScaled = false,
	TextSize = 14,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = robuxList,
})

local function oddsText(luckValue: number): string
	local weights = Config.gloopWeights(luckValue)
	local total = 0
	for _, w in weights do
		total += w
	end
	local lines = { ("Meteor odds at your luck (%.0f%%):"):format(luckValue * 100) }
	for i, g in Config.Gloops do
		table.insert(lines, ("%s: %.2f%%"):format(g.name, weights[i] / total * 100))
	end
	return table.concat(lines, "   ")
end

shopButton.MouseButton1Click:Connect(function()
	upgradeFrame.Visible = not upgradeFrame.Visible
	robuxFrame.Visible = false
end)
robuxButton.MouseButton1Click:Connect(function()
	robuxFrame.Visible = not robuxFrame.Visible
	upgradeFrame.Visible = false
end)

-- ===== Render state =====
local function render()
	if not state then
		return
	end
	cashLabel.Text = "$" .. Config.formatNumber(state.cash)
	tankLabel.Text = ("Tank %d/%d"):format(state.carried, state.capacity)
	tankLabel.TextColor3 = if state.carried >= state.capacity then Color3.fromRGB(255, 90, 90) else GREEN
	infoLabel.Text = ("Hopper: %d  |  Cash x%.2f  |  Luck +%.0f%%"):format(state.queue, state.cashMult, state.luck * 100)

	for id, r in upgradeRows do
		local u = Config.Upgrades[id]
		local lvl = state.upgrades[id] or 0
		local cost = Config.upgradeCost(id, lvl)
		local shown = Config.upgradeValue(id, lvl)
		if u.percent then
			shown *= 100
		end
		r.title.Text = ("%s (Lv %d)"):format(u.name, lvl)
		r.desc.Text = "Now: " .. string.format(u.format, shown)
		if cost then
			r.button.Text = "$" .. Config.formatNumber(cost)
			r.button.BackgroundColor3 = if state.cash >= cost then GREEN else Color3.fromRGB(110, 110, 120)
		else
			r.button.Text = "MAX"
			r.button.BackgroundColor3 = Color3.fromRGB(110, 110, 120)
		end
	end
	rebirthDesc.Text = ("Reset upgrades for +%d%% cash forever (now %d)"):format(Config.REBIRTH_MULT_PER * 100, state.rebirths)
	rebirthButton.Text = "$" .. Config.formatNumber(state.rebirthCost)

	for key, b in passButtons do
		if state.passes[key] then
			b.Text = "Owned"
		end
	end
	oddsLabel.Text = oddsText(state.luck)
end

Remotes.State.OnClientEvent:Connect(function(newState)
	state = newState
	state.clientOffset = newState.serverTime - os.time()
	render()
end)

-- Storm countdown
task.spawn(function()
	while true do
		task.wait(0.5)
		if state then
			local left = state.stormEndsAt - (os.time() + state.clientOffset)
			stormLabel.Visible = left > 0
			if left > 0 then
				stormLabel.Text = ("METEOR STORM  %d:%02d"):format(left // 60, left % 60)
			end
		end
	end
end)
