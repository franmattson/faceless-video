-- Lobby menu, shift HUD and shop, built in code. Only displays state and
-- sends requests; the server decides every purchase and price.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MonsterModels = require(ReplicatedStorage.Shared.MonsterModels)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local state: any = nil

-- ===== Tiny UI helpers =====
local FONT = Enum.Font.FredokaOne
local BG = Color3.fromRGB(28, 24, 40)
local PANEL = Color3.fromRGB(45, 38, 66)
local CARD = Color3.fromRGB(66, 56, 96)
local GREEN = Color3.fromRGB(90, 220, 110)
local GOLD = Color3.fromRGB(255, 205, 60)
local BLUE = Color3.fromRGB(90, 190, 255)
local GREY = Color3.fromRGB(105, 105, 115)
local WHITE = Color3.new(1, 1, 1)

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
	props.TextColor3 = props.TextColor3 or WHITE
	if props.TextScaled == nil then
		props.TextScaled = true
	end
	return make("TextLabel", props)
end

local function button(props: { [string]: any }): TextButton
	props.Font = FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextScaled = true
	props.AutoButtonColor = true
	return make("TextButton", props, { corner(10) })
end

local gui = make("ScreenGui", {
	Name = "GooMenu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	Parent = player:WaitForChild("PlayerGui"),
})

-- ===================================================================
-- LOBBY MENU
-- ===================================================================
local menu = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.25,
	Parent = gui,
})

-- Fit the fixed-size menu on small screens (phones, Studio's play window):
-- shrink everything with a UIScale, and grow the frame by the same factor so
-- it still covers the whole screen.
local DESIGN_SIZE = Vector2.new(1060, 720)
local function fitToScreen(frame: Frame)
	local scale = make("UIScale", { Parent = frame })
	local function update()
		local view = camera.ViewportSize
		local s = math.clamp(math.min(view.X / DESIGN_SIZE.X, view.Y / DESIGN_SIZE.Y), 0.35, 1)
		scale.Scale = s
		frame.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	update()
end
fitToScreen(menu)

label({ Size = UDim2.new(1, 0, 0, 60), Position = UDim2.new(0, 0, 0, 18), Text = "METEOR GOO FACTORY", TextColor3 = GREEN, Parent = menu })
local walletLabel = label({ Size = UDim2.new(1, 0, 0, 32), Position = UDim2.new(0, 0, 0, 80), Text = "", TextColor3 = GOLD, Parent = menu })

local body = make("Frame", {
	Size = UDim2.new(0, 820, 1, -300),
	Position = UDim2.new(0.5, -410, 0, 124),
	BackgroundColor3 = PANEL,
	Parent = menu,
}, { corner(16) })

local tabsBar = make("Frame", { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 0, 10), BackgroundTransparency = 1, Parent = body }, {
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }),
})
local pages = make("Frame", { Size = UDim2.new(1, -24, 1, -70), Position = UDim2.new(0, 12, 0, 62), BackgroundTransparency = 1, ClipsDescendants = true, Parent = body })

local goButton = button({
	Size = UDim2.new(0, 360, 0, 74),
	Position = UDim2.new(0.5, -180, 1, -110),
	BackgroundColor3 = GREEN,
	TextColor3 = BG,
	Text = "GO TO FACTORY  ▼",
	Parent = menu,
})
-- Starter Pack offer, shown until bought.
local starter = make("Frame", {
	Size = UDim2.new(0, 300, 0, 74),
	Position = UDim2.new(0.5, 200, 1, -110),
	BackgroundColor3 = Color3.fromRGB(120, 70, 20),
	Parent = menu,
}, { corner(12), make("UIStroke", { Color = GOLD, Thickness = 2 }) })
label({ Size = UDim2.new(0.6, -6, 0.5, 0), Position = UDim2.new(0, 10, 0, 4), Text = "STARTER PACK", TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Parent = starter })
label({ Size = UDim2.new(0.6, -6, 0.38, 0), Position = UDim2.new(0, 10, 0.55, 0), Text = "3 weapons, $10K, Goo skin", TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Parent = starter })
local starterPass = Config.GamePasses.StarterPack
local starterButton = button({
	Size = UDim2.new(0.38, -6, 0.7, 0),
	Position = UDim2.new(0.62, 0, 0.15, 0),
	BackgroundColor3 = GOLD,
	TextColor3 = BG,
	Text = if starterPass.id == 0 then "Soon" else "R$ " .. starterPass.price,
	Parent = starter,
})
starterButton.MouseButton1Click:Connect(function()
	if starterPass.id ~= 0 then
		MarketplaceService:PromptGamePassPurchase(player, starterPass.id)
	end
end)

-- Floor picker above the Go button.
local selectedFloor = 1
local lastMaxFloor = 0
local floorPicker = make("Frame", { Size = UDim2.new(0, 360, 0, 34), Position = UDim2.new(0.5, -180, 1, -150), BackgroundTransparency = 1, Parent = menu })
local floorPrev = button({ Size = UDim2.new(0, 40, 1, 0), BackgroundColor3 = CARD, Text = "<", Parent = floorPicker })
local floorNext = button({ Size = UDim2.new(0, 40, 1, 0), Position = UDim2.new(1, -40, 0, 0), BackgroundColor3 = CARD, Text = ">", Parent = floorPicker })
local floorLabel = label({ Size = UDim2.new(1, -90, 1, 0), Position = UDim2.new(0, 45, 0, 0), Text = "B1  Bottling Floor", Parent = floorPicker })
local renderFloor: () -> () = function() end
local rerender: () -> () = function() end
floorPrev.MouseButton1Click:Connect(function()
	selectedFloor = math.max(1, selectedFloor - 1)
	rerender()
end)
floorNext.MouseButton1Click:Connect(function()
	selectedFloor = math.min(if state then state.maxFloor else 1, selectedFloor + 1)
	rerender()
end)

local shiftInfo = label({ Size = UDim2.new(0, 500, 0, 24), Position = UDim2.new(0.5, -250, 1, -32), Text = "", TextColor3 = Color3.fromRGB(200, 190, 230), Parent = menu })

local tabButtons = {}
local pageFrames = {}
local function showTab(name: string)
	for n, f in pageFrames do
		f.Visible = n == name
		tabButtons[n].BackgroundColor3 = if n == name then GREEN else CARD
		tabButtons[n].TextColor3 = if n == name then BG else WHITE
	end
end
local function addTab(name: string, scroll: boolean): any
	local b = button({ Size = UDim2.new(1 / 6, -9, 1, 0), BackgroundColor3 = CARD, Text = name, Parent = tabsBar })
	local page
	if scroll then
		page = make("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScrollBarThickness = 6,
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.new(),
			Visible = false,
			Parent = pages,
		}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	else
		page = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = pages })
	end
	tabButtons[name] = b
	pageFrames[name] = page
	b.MouseButton1Click:Connect(function()
		showTab(name)
	end)
	return page
end

local function row(list: Instance, order: number, title: string, desc: string, buttonColor: Color3): (TextLabel, TextLabel, TextButton)
	local r = make("Frame", { Size = UDim2.new(1, -10, 0, 70), BackgroundColor3 = CARD, LayoutOrder = order, Parent = list }, { corner(10) })
	local t = label({ Size = UDim2.new(0.64, 0, 0.46, 0), Position = UDim2.new(0, 12, 0, 4), Text = title, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
	local d = label({ Size = UDim2.new(0.64, 0, 0.36, 0), Position = UDim2.new(0, 12, 0.54, 0), Text = desc, TextColor3 = Color3.fromRGB(200, 190, 230), TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
	local b = button({ Size = UDim2.new(0.3, 0, 0.7, 0), Position = UDim2.new(0.68, 0, 0.15, 0), BackgroundColor3 = buttonColor, Text = "", Parent = r })
	return t, d, b
end

-- ----- Equipment tab -----
local equipPage = addTab("EQUIPMENT", true)
local equipRows = {}
for id, e in Config.Equipment do
	local t, d, b = row(equipPage, e.order, e.name, e.desc, GREEN)
	b.MouseButton1Click:Connect(function()
		Remotes.BuyEquipment:FireServer(id)
	end)
	equipRows[id] = { title = t, desc = d, button = b }
end

-- ----- Weapons tab -----
local weaponPage = addTab("WEAPONS", true)
local weaponRows = {}
for i, w in Config.Weapons do
	local stats = if w.kind == "melee" then "melee" elseif w.kind == "gun" then "gun" else "explosive"
	local dps = math.floor(w.damage / w.cooldown)
	local t, d, b = row(weaponPage, i, w.name, ("%s  •  %d dmg  •  %d dmg/s  •  %s"):format(w.desc, w.damage, dps, stats), GREEN)
	b.MouseButton1Click:Connect(function()
		if state and state.weapons[w.id] then
			Remotes.EquipWeapon:FireServer(w.id)
		else
			Remotes.BuyWeapon:FireServer(w.id)
		end
	end)
	-- Ammo upgrade button (not for fists, which never run out).
	local ammoButton
	if w.ammo then
		b.Size = UDim2.new(0.17, 0, 0.7, 0)
		b.Position = UDim2.new(0.81, 0, 0.15, 0)
		t.Size = UDim2.new(0.6, 0, 0.46, 0)
		d.Size = UDim2.new(0.6, 0, 0.36, 0)
		ammoButton = button({ Size = UDim2.new(0.17, 0, 0.7, 0), Position = UDim2.new(0.625, 0, 0.15, 0), BackgroundColor3 = BLUE, TextColor3 = BG, Text = "", Parent = b.Parent })
		ammoButton.MouseButton1Click:Connect(function()
			Remotes.UpgradeAmmo:FireServer(w.id)
		end)
	end
	weaponRows[w.id] = { title = t, desc = d, button = b, ammo = ammoButton }
end

-- ----- Skill tree tab -----
local skillPage = addTab("SKILL TREE", false)
local researchLabel = label({ Size = UDim2.new(1, 0, 0, 26), Text = "", TextColor3 = BLUE, Parent = skillPage })
local tree = make("Frame", { Size = UDim2.new(1, 0, 1, -32), Position = UDim2.new(0, 0, 0, 32), BackgroundTransparency = 1, Parent = skillPage })
local COLS, ROWS = #Config.SKILL_COLUMNS, 4
local function nodeCenter(col: number, rowIndex: number): UDim2
	return UDim2.fromScale((col - 0.5) / COLS, 0.08 + (rowIndex - 1) / ROWS * 0.95 + 0.1)
end
for col, name in Config.SKILL_COLUMNS do
	label({ Size = UDim2.new(1 / COLS, -8, 0, 20), Position = UDim2.new((col - 1) / COLS, 4, 0, 0), Text = name, TextColor3 = Color3.fromRGB(190, 180, 220), Parent = tree })
end
local skillButtons = {}
-- Lines from each node to the nodes it needs.
for id, node in Config.SkillTree do
	for _, req in node.requires do
		local other = Config.SkillTree[req]
		local a, b = nodeCenter(node.col, node.row), nodeCenter(other.col, other.row)
		local line = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = GREY,
			BorderSizePixel = 0,
			ZIndex = 1,
			Parent = tree,
		})
		local function layout()
			local size = tree.AbsoluteSize
			local ax, ay = a.X.Scale * size.X, a.Y.Scale * size.Y
			local bx, by = b.X.Scale * size.X, b.Y.Scale * size.Y
			local length = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
			-- AbsoluteSize is after the menu's UIScale; offsets get scaled again, so undo it.
			local uiScale = menu:FindFirstChildOfClass("UIScale")
			local k = if uiScale then uiScale.Scale else 1
			line.Size = UDim2.fromOffset(length / k, 4)
			line.Position = UDim2.fromScale((a.X.Scale + b.X.Scale) / 2, (a.Y.Scale + b.Y.Scale) / 2)
			line.Rotation = math.deg(math.atan2(by - ay, bx - ax))
		end
		tree:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
		layout()
		line:SetAttribute("To", id)
	end
end
for id, node in Config.SkillTree do
	local b = button({
		Size = UDim2.new(1 / COLS, -24, 0, 62),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = nodeCenter(node.col, node.row),
		BackgroundColor3 = GREY,
		Text = "",
		ZIndex = 2,
		Parent = tree,
	})
	label({ Size = UDim2.new(1, -8, 0.5, 0), Position = UDim2.new(0, 4, 0, 2), Text = node.name, ZIndex = 3, Parent = b })
	local sub = label({ Size = UDim2.new(1, -8, 0.4, 0), Position = UDim2.new(0, 4, 0.55, 0), Text = node.desc, TextColor3 = Color3.fromRGB(230, 230, 240), ZIndex = 3, Parent = b })
	b.MouseButton1Click:Connect(function()
		Remotes.UnlockSkill:FireServer(id)
	end)
	skillButtons[id] = { button = b, sub = sub }
end

-- ----- Goo-dex tab -----
local dexPage = addTab("GOO-DEX", false)
local dexHeader = label({ Size = UDim2.new(1, 0, 0, 26), Text = "", TextColor3 = BLUE, Parent = dexPage })
local dexGrid = make("ScrollingFrame", {
	Size = UDim2.new(1, 0, 1, -34),
	Position = UDim2.new(0, 0, 0, 34),
	BackgroundTransparency = 1,
	ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = dexPage,
}, {
	make("UIGridLayout", { CellSize = UDim2.new(0.25, -8, 0, 190), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})

local function foundOn(g): string
	return if g.floor then ("Found on: Floor B%d only"):format(g.floor) else "Found on: every floor"
end

local dexCards = {}
for i, g in Config.Gloops do
	local tier = Config.Tiers[g.tier]
	local card = make("Frame", { BackgroundColor3 = CARD, LayoutOrder = (g.floor or 0) * 10 + g.tier, Parent = dexGrid }, { corner(12) })
	make("UIStroke", { Color = tier.color, Thickness = 2, Parent = card })
	-- 3D preview of the monster itself.
	local view = make("ViewportFrame", {
		Size = UDim2.new(1, -16, 0, 92),
		Position = UDim2.new(0, 8, 0, 6),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 170, 170),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1),
		Parent = card,
	})
	local model = MonsterModels.build(g, CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(200), 0))
	model.Parent = view
	local vcam = Instance.new("Camera")
	vcam.FieldOfView = 40
	vcam.CFrame = CFrame.lookAt(Vector3.new(0, g.size * 0.35, -g.size * 2.4), Vector3.zero)
	vcam.Parent = view
	view.CurrentCamera = vcam
	local name = label({ Size = UDim2.new(1, -10, 0, 22), Position = UDim2.new(0, 5, 0, 100), Text = "???", Parent = card })
	label({ Size = UDim2.new(1, -10, 0, 16), Position = UDim2.new(0, 5, 0, 123), Text = tier.name, TextColor3 = tier.color, Parent = card })
	local found = label({ Size = UDim2.new(1, -10, 0, 16), Position = UDim2.new(0, 5, 0, 141), Text = foundOn(g), TextColor3 = if g.floor then Config.Floors[g.floor].light else Color3.fromRGB(200, 190, 230), Parent = card })
	local info = label({ Size = UDim2.new(1, -10, 0, 16), Position = UDim2.new(0, 5, 0, 160), Text = "", TextColor3 = Color3.fromRGB(200, 190, 230), Parent = card })
	local _ = i
	dexCards[g.id] = { view = view, name = name, info = info, found = found, gloop = g }
end

-- ----- Prestige tab -----
local prestigePage = addTab("PRESTIGE", false)
local prestigeTitle = label({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0, 6), Text = "", TextColor3 = GOLD, Parent = prestigePage })
local prestigeBody = label({
	Size = UDim2.new(1, -30, 0, 190),
	Position = UDim2.new(0, 15, 0, 54),
	TextScaled = false,
	TextSize = 19,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = prestigePage,
})
local prestigeButton = button({ Size = UDim2.new(0, 320, 0, 60), Position = UDim2.new(0.5, -160, 1, -74), BackgroundColor3 = Color3.fromRGB(180, 80, 220), Text = "", Parent = prestigePage })
local prestigeArmed = false
prestigeButton.MouseButton1Click:Connect(function()
	if not state or state.cash < state.prestigeCost then
		return
	end
	if not prestigeArmed then
		-- Second click confirms, so nobody resets by accident.
		prestigeArmed = true
		prestigeButton.Text = "CLICK AGAIN TO CONFIRM"
		task.delay(3, function()
			prestigeArmed = false
		end)
		return
	end
	prestigeArmed = false
	Remotes.Prestige:FireServer()
end)

local shopPage = addTab("SHOP", true)
local passButtons = {}
local order = 0
for key, pass in Config.GamePasses do
	order += 1
	local _, _, b = row(shopPage, order, pass.name, pass.desc, GOLD)
	b.TextColor3 = BG
	b.Text = if pass.id == 0 then "Coming soon" else "R$ " .. pass.price
	b.MouseButton1Click:Connect(function()
		if pass.id ~= 0 and not (state and state.passes[key]) then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		end
	end)
	passButtons[key] = b
end
for _, product in Config.Products do
	if product.shiftOnly then
		continue -- bought from the shift HUD instead
	end
	order += 1
	local _, _, b = row(shopPage, 50 + order, product.name, product.desc, BLUE)
	b.TextColor3 = BG
	b.Text = if product.id == 0 then "Coming soon" else "R$ " .. product.price
	b.MouseButton1Click:Connect(function()
		if product.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.id)
		end
	end)
end
-- Odds disclosure for items that change luck.
local oddsLabel = label({
	Size = UDim2.new(1, -10, 0, 90),
	LayoutOrder = 999,
	TextScaled = false,
	TextSize = 15,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(200, 190, 230),
	Text = "",
	Parent = shopPage,
})

showTab("EQUIPMENT")

goButton.MouseButton1Click:Connect(function()
	Remotes.GoToFactory:FireServer(selectedFloor)
end)

-- ===================================================================
-- SHIFT HUD
-- ===================================================================
local hud = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
fitToScreen(hud)
local timerLabel = label({ Size = UDim2.new(0, 300, 0, 70), Position = UDim2.new(0.5, -150, 0, 40), Text = "1:30", Parent = hud })
local phaseLabel = label({ Size = UDim2.new(0, 400, 0, 26), Position = UDim2.new(0.5, -200, 0, 110), Text = "", TextColor3 = Color3.fromRGB(255, 120, 80), Parent = hud })
local statsBar = make("Frame", {
	Size = UDim2.new(0, 520, 0, 56),
	Position = UDim2.new(0.5, -260, 1, -76),
	BackgroundColor3 = BG,
	BackgroundTransparency = 0.2,
	Parent = hud,
}, { corner(14) })
local tankLabel = label({ Size = UDim2.new(0.34, 0, 0.8, 0), Position = UDim2.new(0, 10, 0.1, 0), Text = "", TextColor3 = GREEN, Parent = statsBar })
local hopperLabel = label({ Size = UDim2.new(0.3, 0, 0.8, 0), Position = UDim2.new(0.35, 0, 0.1, 0), Text = "", Parent = statsBar })
local earnedLabel = label({ Size = UDim2.new(0.33, -10, 0.8, 0), Position = UDim2.new(0.66, 0, 0.1, 0), Text = "", TextColor3 = GOLD, Parent = statsBar })

-- Elevator cover: a dark screen while riding up or down.
local cover = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 20, Parent = gui })
local coverLabel = label({ Size = UDim2.new(1, 0, 0, 50), Position = UDim2.new(0, 0, 0.5, -25), Text = "", ZIndex = 21, TextTransparency = 1, Parent = cover })

-- ===================================================================
-- SHIFT SUMMARY + TOASTS
-- ===================================================================
local summary = make("Frame", {
	Size = UDim2.new(0, 420, 0, 340),
	Position = UDim2.new(0.5, -210, 0.5, -170),
	BackgroundColor3 = PANEL,
	Visible = false,
	ZIndex = 10,
	Parent = gui,
}, { corner(16) })
label({ Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0, 0, 0, 12), Text = "SHIFT COMPLETE", TextColor3 = GREEN, ZIndex = 11, Parent = summary })
local summaryText = label({
	Size = UDim2.new(1, -40, 0, 210),
	Position = UDim2.new(0, 20, 0, 62),
	TextScaled = false,
	TextSize = 22,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
	ZIndex = 11,
	Parent = summary,
})
local summaryOk = button({ Size = UDim2.new(0, 160, 0, 44), Position = UDim2.new(0.5, -80, 1, -60), BackgroundColor3 = GREEN, TextColor3 = BG, Text = "NICE", ZIndex = 11, Parent = summary })
summaryOk.MouseButton1Click:Connect(function()
	summary.Visible = false
end)

Remotes.ShiftSummary.OnClientEvent:Connect(function(s)
	local lines = {
		"Cash earned: $" .. Config.formatNumber(s.earned),
		"Monsters caught: " .. s.caught,
		"Best catch: " .. s.best,
		"Research earned: " .. s.research,
	}
	if s.boss then
		table.insert(lines, "Boss: " .. s.boss)
	end
	if s.lost > 0 then
		table.insert(lines, ("Lost in your tank: %d (unload before closing!)"):format(s.lost))
	end
	summaryText.Text = table.concat(lines, "\n")
	summary:SetAttribute("Pending", true) -- shown when we reach the lobby
end)

local toastHolder = make("Frame", {
	Size = UDim2.new(0, 480, 0, 220),
	Position = UDim2.new(0.5, -240, 1, -320),
	BackgroundTransparency = 1,
	ZIndex = 30,
	Parent = gui,
}, { make("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 4) }) })
local TOAST_COLORS = {
	info = Color3.fromRGB(60, 50, 100),
	good = Color3.fromRGB(40, 120, 60),
	warn = Color3.fromRGB(150, 60, 40),
	rare = Color3.fromRGB(150, 110, 20),
	storm = Color3.fromRGB(190, 50, 20),
}
Remotes.Notify.OnClientEvent:Connect(function(text: string, kind: string)
	local t = label({
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 0.1,
		BackgroundColor3 = TOAST_COLORS[kind] or TOAST_COLORS.info,
		Text = "  " .. text .. "  ",
		ZIndex = 30,
		Parent = toastHolder,
	})
	corner(8).Parent = t
	task.delay(4, function()
		local fade = TweenService:Create(t, TweenInfo.new(0.5), { BackgroundTransparency = 1, TextTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		t:Destroy()
	end)
end)

-- ===================================================================
-- CAMERA + ELEVATOR CINEMATICS
-- The server moves the character on the same timeline (Config.Cinematic),
-- so every teleport happens while the camera is elsewhere or the screen is black.
-- ===================================================================
local CINE = Config.Cinematic
local gooWorld = workspace:WaitForChild("GooWorld")
local lobbyModel = gooWorld:WaitForChild("Lobby")
local menuCameraPart = lobbyModel:WaitForChild("MenuCamera") :: BasePart
local doorL = lobbyModel:WaitForChild("ElevatorDoorL") :: BasePart
local doorR = lobbyModel:WaitForChild("ElevatorDoorR") :: BasePart
local doorLClosed, doorRClosed = doorL.CFrame, doorR.CFrame
local lobbyDoorCenter = (doorLClosed.Position + doorRClosed.Position) / 2

-- Camera rig: a base CFrame that can glide between shots, plus shake on top.
local cinematicOn = false
local cinematicToken = 0
local shake = 0
local camFrom, camTo = CFrame.identity, CFrame.identity
local camStart, camDuration = 0, 0
local camEasing = Enum.EasingStyle.Quad

local function cut(cf: CFrame)
	camFrom, camTo, camDuration = cf, cf, 0
end

local function glide(to: CFrame, duration: number, easing: Enum.EasingStyle?)
	camFrom = camera.CFrame
	camTo = to
	camStart = os.clock()
	camDuration = duration
	camEasing = easing or Enum.EasingStyle.Quad
end

RunService:BindToRenderStep("GooCinematic", Enum.RenderPriority.Camera.Value + 1, function()
	if not cinematicOn then
		return
	end
	local base = camTo
	if camDuration > 0 then
		local a = math.clamp((os.clock() - camStart) / camDuration, 0, 1)
		base = camFrom:Lerp(camTo, TweenService:GetValue(a, camEasing, Enum.EasingDirection.InOut))
	end
	local offset = CFrame.identity
	if shake > 0 then
		local t = os.clock() * 18
		offset = CFrame.new(math.noise(t, 0.3) * shake, math.noise(0.7, t) * shake, 0)
			* CFrame.Angles(0, 0, math.noise(t, t) * shake * 0.03)
	end
	camera.CFrame = base * offset
end)

local function slideLobbyDoors(open: boolean, duration: number)
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	TweenService:Create(doorL, info, { CFrame = if open then doorLClosed * CFrame.new(-5.7, 0, 0) else doorLClosed }):Play()
	TweenService:Create(doorR, info, { CFrame = if open then doorRClosed * CFrame.new(5.7, 0, 0) else doorRClosed }):Play()
end

local function blackout(on: boolean, duration: number)
	cover.Visible = true
	local goal = if on then 0 else 1
	TweenService:Create(cover, TweenInfo.new(duration), { BackgroundTransparency = goal }):Play()
	local tween = TweenService:Create(coverLabel, TweenInfo.new(duration), { TextTransparency = goal })
	tween:Play()
	if not on then
		tween.Completed:Once(function()
			if cover.BackgroundTransparency >= 1 then
				cover.Visible = false
			end
		end)
	end
end

-- Floor counter shown on the black screen while the elevator moves.
local function floorCounter(token: number, floors: { string }, step: number)
	for _, floor in floors do
		if cinematicToken ~= token then
			return
		end
		coverLabel.Text = floor
		coverLabel.TextTransparency = 0
		task.wait(step)
	end
end

-- Each floor tints the lighting on this client only.
local Lighting = game:GetService("Lighting")
local LOBBY_AMBIENT, LOBBY_FOG = Lighting.Ambient, Lighting.FogColor
local function applyFloorLighting(floor: number?)
	local theme = floor and Config.Floors[floor]
	Lighting.Ambient = if theme then theme.ambient else LOBBY_AMBIENT
	Lighting.FogColor = if theme then theme.fog else LOBBY_FOG
	Lighting.FogEnd = if theme then 220 else 400
end

local function myFactoryAnchor(): CFrame?
	local index = player:GetAttribute("FactoryIndex")
	local factory = index and gooWorld:FindFirstChild("Factory" .. index)
	local anchor = factory and factory:FindFirstChild("CamAnchor") :: BasePart?
	return anchor and anchor.CFrame
end

-- Shots relative to the factory elevator mouth (+Z is into the elevator).
local function elevatorShot(anchor: CFrame): CFrame
	return CFrame.lookAt((anchor * CFrame.new(0, 7, 13.5)).Position, (anchor * CFrame.new(0, 4, -15)).Position)
end
local function revealShot(anchor: CFrame): CFrame
	return CFrame.lookAt((anchor * CFrame.new(0, 16, -4)).Position, (anchor * CFrame.new(0, 0, -55)).Position)
end
local function lobbyDoorShot(): CFrame
	return CFrame.lookAt(lobbyDoorCenter + Vector3.new(0, 1, 7), lobbyDoorCenter + Vector3.new(0, 0.5, -5))
end

local function startCinematic(): number
	cinematicToken += 1
	cinematicOn = true
	camera.CameraType = Enum.CameraType.Scriptable
	cut(camera.CFrame)
	return cinematicToken
end

local function stopCinematic()
	cinematicToken += 1
	cinematicOn = false
	shake = 0
	if cover.Visible then
		blackout(false, 0.3)
	end
end

-- Lobby -> factory floor.
local function playDescend()
	local token = startCinematic()
	local function alive()
		return cinematicToken == token
	end
	cut(menuCameraPart.CFrame)
	slideLobbyDoors(true, 1.1)
	glide(lobbyDoorShot(), 1.6, Enum.EasingStyle.Sine)
	task.wait(1.4)
	if not alive() then return end
	coverLabel.Text = ""
	blackout(true, 0.4)
	task.wait(0.4)
	if not alive() then return end
	slideLobbyDoors(false, 0.01)
	shake = 0.25
	local down = { "LOBBY" }
	for i = 1, (if state then state.floor else 1) do
		table.insert(down, "B" .. i)
	end
	floorCounter(token, down, 1.8 / #down)
	if not alive() then return end

	local anchor = myFactoryAnchor()
	if anchor then
		cut(elevatorShot(anchor))
	end
	applyFloorLighting(if state then state.floor else 1)
	local theme = Config.Floors[if state then state.floor else 1]
	coverLabel.Text = theme.name:upper()
	blackout(false, 0.5)
	shake = 0.12
	-- Wait for the door to open (server does it at DOOR_OPEN_AT).
	task.wait(math.max(0, CINE.DOOR_OPEN_AT - (1.8 + 0.45 * 4)))
	if not alive() then return end
	shake = 0.05
	if anchor then
		task.wait(0.5)
		if not alive() then return end
		glide(revealShot(anchor), 1.2, Enum.EasingStyle.Sine)
		task.wait(1.1)
		if not alive() then return end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local behind = root.CFrame * CFrame.new(0, 4, 11)
			glide(CFrame.lookAt(behind.Position, root.Position + Vector3.new(0, 1.5, 0)), 0.5)
		end
	end
	shake = 0
end

-- Factory floor -> lobby.
local function playAscend()
	local token = startCinematic()
	local function alive()
		return cinematicToken == token
	end
	shake = 0.3
	coverLabel.Text = "SHIFT OVER"
	blackout(true, 0.35)
	task.wait(CINE.TELEPORT_AT + 0.1)
	if not alive() then return end

	local anchor = myFactoryAnchor()
	if anchor then
		cut(elevatorShot(anchor))
	end
	shake = 0.08
	blackout(false, 0.35)
	-- Door slides shut in front of us (server, at DOOR_CLOSE_AT).
	task.wait(1.7)
	if not alive() then return end
	coverLabel.Text = ""
	blackout(true, 0.35)
	task.wait(0.35)
	if not alive() then return end
	shake = 0.25
	local up = {}
	for i = (if state then state.floor else 1), 1, -1 do
		table.insert(up, "B" .. i)
	end
	table.insert(up, "LOBBY")
	floorCounter(token, up, 1.6 / #up)
	if not alive() then return end

	-- Arrive: doors open on the lobby, then the camera pulls back to the menu view.
	shake = 0
	applyFloorLighting(nil)
	slideLobbyDoors(true, 0.01)
	cut(lobbyDoorShot())
	blackout(false, 0.4)
	glide(menuCameraPart.CFrame, 1.7, Enum.EasingStyle.Sine)
	task.wait(0.9)
	if not alive() then return end
	slideLobbyDoors(false, 1.0)
end

local function applyCamera(phase: string)
	if phase == "descending" or phase == "ascending" then
		return -- the cinematic owns the camera
	end
	stopCinematic()
	if phase == "lobby" then
		applyFloorLighting(nil)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = menuCameraPart.CFrame
	else
		camera.CameraType = Enum.CameraType.Custom
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end
applyCamera("lobby")
player.CharacterAdded:Connect(function()
	task.defer(function()
		applyCamera(if state then state.phase else "lobby")
	end)
end)

-- ===================================================================
-- RENDER
-- ===================================================================
local lastPhase = ""
local function onPhaseChanged(phase: string)
	menu.Visible = phase == "lobby"
	hud.Visible = phase == "shift" or phase == "closing"
	if phase == "descending" then
		task.spawn(playDescend)
	elseif phase == "ascending" then
		task.spawn(playAscend)
	end
	applyCamera(phase)
	if phase == "lobby" and summary:GetAttribute("Pending") then
		summary:SetAttribute("Pending", nil)
		summary.Visible = true
	end
end

local function render()
	if not state then
		return
	end
	if state.phase ~= lastPhase then
		lastPhase = state.phase
		onPhaseChanged(state.phase)
	end

	walletLabel.Text = ("$%s     Research %d     Shifts worked %d"):format(Config.formatNumber(state.cash), state.research, state.shifts)
	local extras = {}
	if state.frenzyShifts > 0 then
		table.insert(extras, ("Frenzy: %d shifts left"):format(state.frenzyShifts))
	end
	shiftInfo.Text = ("Next shift: %s"):format(Config.formatTime(state.shiftSeconds)) .. (if #extras > 0 then "   |   " .. table.concat(extras, "  ") else "")

	for id, r in equipRows do
		local e = Config.Equipment[id]
		local lvl = state.equipment[id] or 0
		local cost = Config.equipmentCost(id, lvl)
		r.title.Text = ("%s  (Lv %d)"):format(e.name, lvl)
		r.desc.Text = "Now: " .. string.format(e.format, Config.equipmentValue(id, lvl))
		if cost then
			r.button.Text = "$" .. Config.formatNumber(cost)
			r.button.BackgroundColor3 = if state.cash >= cost then GREEN else GREY
		else
			r.button.Text = "MAX"
			r.button.BackgroundColor3 = GREY
		end
	end

	local ammoMult = if state.passes.BottomlessMags then 1.5 else 1
	for i, w in Config.Weapons do
		local r = weaponRows[w.id]
		local prev = Config.Weapons[i - 1]
		local level = state.ammoLevels[w.id] or 0
		local ammoNow = Config.weaponAmmo(w, level)
		r.title.Text = if ammoNow then ("%s  (%d ammo per shift)"):format(w.name, math.floor(ammoNow * ammoMult)) else w.name .. "  (never runs out)"
		if r.ammo then
			local cost = Config.ammoUpgradeCost(w, level)
			r.ammo.Visible = state.weapons[w.id] == true
			if cost then
				r.ammo.Text = "+AMMO $" .. Config.formatNumber(cost)
				r.ammo.BackgroundColor3 = if state.cash >= cost then BLUE else GREY
			else
				r.ammo.Text = "AMMO MAX"
				r.ammo.BackgroundColor3 = GREY
			end
		end
		if state.weapon == w.id then
			r.button.Text = "EQUIPPED"
			r.button.BackgroundColor3 = BLUE
		elseif state.weapons[w.id] then
			r.button.Text = "EQUIP"
			r.button.BackgroundColor3 = GREEN
		elseif prev and not state.weapons[prev.id] then
			r.button.Text = "Locked"
			r.button.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
		else
			r.button.Text = "$" .. Config.formatNumber(w.cost)
			r.button.BackgroundColor3 = if state.cash >= w.cost then GOLD else GREY
		end
	end

	local found = 0
	for id, c in dexCards do
		local count = state.dex[id] or 0
		if count > 0 then
			found += 1
			c.view.ImageColor3 = Color3.new(1, 1, 1)
			c.name.Text = c.gloop.name
			c.info.Text = ("Caught %d  •  %d HP  •  $%s"):format(count, c.gloop.hp, Config.formatNumber(c.gloop.value))
		else
			-- Undiscovered: a black silhouette.
			c.view.ImageColor3 = Color3.new(0, 0, 0)
			c.name.Text = "???"
			c.info.Text = "+" .. Config.Tiers[c.gloop.tier].firstCatchResearch .. " Research on first catch"
		end
	end
	dexHeader.Text = ("Goo-dex: %d / %d discovered"):format(found, #Config.Gloops)

	researchLabel.Text = ("Research: %d   (earn it by working shifts)"):format(state.research)
	for id, sb in skillButtons do
		local node = Config.SkillTree[id]
		if state.skills[id] then
			sb.button.BackgroundColor3 = GREEN
			sb.sub.Text = "Unlocked"
		elseif Config.canUnlock(state.skills, id) then
			sb.button.BackgroundColor3 = if state.research >= node.cost then BLUE else Color3.fromRGB(70, 100, 140)
			sb.sub.Text = node.desc .. "  •  " .. node.cost .. " RP"
		else
			sb.button.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
			sb.sub.Text = "Locked  •  " .. node.cost .. " RP"
		end
	end
	for _, child in tree:GetChildren() do
		local to = child:GetAttribute("To")
		if to then
			(child :: Frame).BackgroundColor3 = if state.skills[to] then GREEN else GREY
		end
	end

	if state.maxFloor ~= lastMaxFloor then
		-- New floor unlocked (or first load): jump to the deepest one.
		lastMaxFloor = state.maxFloor
		selectedFloor = state.maxFloor
	end
	renderFloor()
	local nextFloor = Config.Floors[math.min(state.prestige + 2, #Config.Floors)]
	prestigeTitle.Text = ("PRESTIGE %d"):format(state.prestige)
	local lines = {
		("Prestige for $%s to %s."):format(
			Config.formatNumber(state.prestigeCost),
			if state.prestige + 2 <= #Config.Floors then ("unlock floor B%d: %s (x%d value, x%d monster health)"):format(state.prestige + 2, nextFloor.name, nextFloor.value, nextFloor.hp) else "earn a bigger bonus"
		),
		("You also get +%d%% cash on every floor, forever."):format(Config.PRESTIGE_CASH_BONUS * 100),
		"",
		"Resets: cash, equipment, weapons and ammo upgrades.",
		"Keeps: skill tree, Research, Goo-dex and everything bought with Robux.",
	}
	prestigeBody.Text = table.concat(lines, "\n")
	if not prestigeArmed then
		prestigeButton.Text = "PRESTIGE  ($" .. Config.formatNumber(state.prestigeCost) .. ")"
	end
	prestigeButton.BackgroundColor3 = if state.cash >= state.prestigeCost then Color3.fromRGB(180, 80, 220) else GREY

	starter.Visible = not state.passes.StarterPack
	for key, b in passButtons do
		if state.passes[key] then
			b.Text = "Owned"
		end
	end
	-- Show odds for the floor picked in the menu.
	local shownLuck = state.luck - Config.Floors[state.floor].luck + Config.Floors[selectedFloor].luck
	local weights = Config.gloopWeights(shownLuck, selectedFloor)
	local total = 0
	for _, w in weights do
		total += w
	end
	local odds = { ("Monster odds on floor B%d at your luck (+%.0f%%):"):format(selectedFloor, shownLuck * 100) }
	for i, g in Config.Gloops do
		if weights[i] > 0 then
			table.insert(odds, ("%s %.2f%%"):format(g.name, weights[i] / total * 100))
		end
	end
	oddsLabel.Text = table.concat(odds, "   ")

	tankLabel.Text = ("Tank %d/%d"):format(state.carried, state.capacity)
	tankLabel.TextColor3 = if state.carried >= state.capacity then Color3.fromRGB(255, 90, 90) else GREEN
	hopperLabel.Text = ("Hopper %d"):format(state.queue)
	earnedLabel.Text = "+$" .. Config.formatNumber(state.shiftEarned)
	phaseLabel.Text = if state.phase == "closing" then "FACTORY CLOSING - UNLOAD NOW!" elseif state.event and state.event ~= "" then state.event else ""
end

renderFloor = function()
	if not state then
		return
	end
	selectedFloor = math.clamp(selectedFloor, 1, state.maxFloor)
	local theme = Config.Floors[selectedFloor]
	floorLabel.Text = ("B%d  %s  (x%d)"):format(selectedFloor, theme.name, theme.value)
	floorLabel.TextColor3 = theme.light
	floorPrev.Visible = selectedFloor > 1
	floorNext.Visible = selectedFloor < state.maxFloor
end

rerender = render

-- ===================================================================
-- WELCOME / HOW TO PLAY
-- ===================================================================
local WELCOME_TEXT = {
	{ "THE JOB", GREEN, {
		"A meteor smashed into the factory and goo monsters are crawling out of the vents. Catch them and sell them!",
		"Press GO TO FACTORY to ride the elevator down and start a timed shift.",
		"Hit monsters with your weapon (click or tap) until they're KNOCKED OUT. Your vacuum only picks up knocked-out monsters, so walk up to them fast. They wake up after " .. Config.KO_SECONDS .. " seconds!",
		"Unload your tank on the green pad by the hopper to sell what you caught. Anything still in your tank when the factory closes is LOST.",
		"Done early? Use the End Shift button by the elevator.",
	} },
	{ "GET STRONGER", GOLD, {
		"EQUIPMENT: bigger tank, longer vacuum reach, faster boots and a faster conveyor.",
		"WEAPONS: from Fists to the RPG. Every weapon has limited ammo each shift. When it runs out you switch to the next one, so keep backups. Buy +AMMO upgrades to carry more.",
		"SKILL TREE: spend Research on permanent perks. You earn Research from shifts, rare catches, bosses, and the first time you catch each monster in your Goo-dex.",
		"PRESTIGE: reset your cash and gear to unlock a deeper floor. Every floor looks different, has its own special monster, and pays more.",
	} },
	{ "WATCH OUT FOR", Color3.fromRGB(255, 110, 90), {
		"RARE MONSTERS glow through walls and sparkle. Chase them down for big cash!",
		"BOSS FIGHTS: sometimes a GIANT monster breaks out mid-shift. It chases and stomps you. Beat it in " .. Config.Boss.ESCAPE_SECONDS .. " seconds for a huge payout and a pile of minis to vacuum up.",
		"GOO FRENZY: a surprise burst of triple spawns for " .. Config.RandomFrenzy.SECONDS .. " seconds.",
		"SHIFT EVENTS: Double Rares, Stampede, Gold Rush, and BLACKOUT, where the lights die and you hunt with a flashlight.",
	} },
	{ "TIPS", BLUE, {
		"Get to the hopper before the timer runs out.",
		"Fill your Goo-dex: every new monster you catch gives bonus Research.",
		"Climb the global leaderboard next to the hopper.",
		"Check the SHOP tab for boosts like 2x Cash and the Goo Roomba.",
	} },
}

local welcome = make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35,
	Visible = false,
	ZIndex = 40,
	Parent = gui,
})
fitToScreen(welcome)
local welcomePanel = make("Frame", {
	Size = UDim2.new(0, 720, 0, 620),
	Position = UDim2.new(0.5, -360, 0.5, -310),
	BackgroundColor3 = PANEL,
	ZIndex = 41,
	Parent = welcome,
}, { corner(18), make("UIStroke", { Color = GREEN, Thickness = 3 }) })
label({ Size = UDim2.new(1, 0, 0, 50), Position = UDim2.new(0, 0, 0, 14), Text = "WELCOME TO METEOR GOO FACTORY!", TextColor3 = GREEN, ZIndex = 42, Parent = welcomePanel })
local welcomeScroll = make("ScrollingFrame", {
	Size = UDim2.new(1, -40, 1, -150),
	Position = UDim2.new(0, 20, 0, 72),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 8,
	ScrollBarImageColor3 = GREEN,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ZIndex = 42,
	Parent = welcomePanel,
}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
local order = 0
for _, section in WELCOME_TEXT do
	order += 1
	label({ Size = UDim2.new(1, -12, 0, 32), Text = section[1], TextColor3 = section[2], TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 43, Parent = welcomeScroll })
	for _, line in section[3] do
		order += 1
		label({
			Size = UDim2.new(1, -12, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextScaled = false,
			TextSize = 19,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "•  " .. line,
			TextColor3 = Color3.fromRGB(230, 225, 245),
			LayoutOrder = order,
			ZIndex = 43,
			Parent = welcomeScroll,
		})
	end
	order += 1
	make("Frame", { Size = UDim2.new(1, 0, 0, 8), BackgroundTransparency = 1, LayoutOrder = order, Parent = welcomeScroll })
end
local welcomeOk = button({
	Size = UDim2.new(0, 260, 0, 56),
	Position = UDim2.new(0.5, -130, 1, -70),
	BackgroundColor3 = GREEN,
	TextColor3 = BG,
	Text = "LET'S GO!",
	ZIndex = 42,
	Parent = welcomePanel,
})
welcomeOk.MouseButton1Click:Connect(function()
	welcome.Visible = false
end)
local helpButton = button({
	Size = UDim2.new(0, 150, 0, 40),
	Position = UDim2.new(0, 16, 0, 22),
	BackgroundColor3 = CARD,
	Text = "HOW TO PLAY",
	Parent = menu,
})
helpButton.MouseButton1Click:Connect(function()
	welcomeScroll.CanvasPosition = Vector2.zero
	welcome.Visible = true
end)

local welcomeShown = false
Remotes.State.OnClientEvent:Connect(function(newState)
	state = newState
	render()
	-- New players get the welcome screen once per visit until their first shift.
	if not welcomeShown then
		welcomeShown = true
		if state.shifts == 0 and state.phase == "lobby" then
			welcome.Visible = true
		end
	end
end)

-- Live shift timer.
RunService.RenderStepped:Connect(function()
	if state and (state.phase == "shift" or state.phase == "closing") then
		local left = state.phaseEndsAt - workspace:GetServerTimeNow()
		timerLabel.Text = Config.formatTime(left)
		timerLabel.TextColor3 = if left <= Config.CLOSING_WARNING_SECONDS then Color3.fromRGB(255, 80, 60) else WHITE
	end
end)
