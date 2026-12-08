-- Lobby menu, shift HUD and shop, built in code. Only displays state and
-- sends requests; the server decides every purchase and price.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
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

label({ Size = UDim2.new(1, 0, 0, 60), Position = UDim2.new(0, 0, 0, 18), Text = "METEOR GOO FACTORY", TextColor3 = GREEN, Parent = menu })
local walletLabel = label({ Size = UDim2.new(1, 0, 0, 32), Position = UDim2.new(0, 0, 0, 80), Text = "", TextColor3 = GOLD, Parent = menu })

local body = make("Frame", {
	Size = UDim2.new(0, 760, 1, -260),
	Position = UDim2.new(0.5, -380, 0, 124),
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
	local b = button({ Size = UDim2.new(0, 170, 1, 0), BackgroundColor3 = CARD, Text = name, Parent = tabsBar })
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
			line.Size = UDim2.fromOffset(length, 4)
			line.Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2)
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

-- ----- Shop tab (Robux) -----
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
	Remotes.GoToFactory:FireServer()
end)

-- ===================================================================
-- SHIFT HUD
-- ===================================================================
local hud = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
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
	Size = UDim2.new(0, 420, 0, 300),
	Position = UDim2.new(0.5, -210, 0.5, -150),
	BackgroundColor3 = PANEL,
	Visible = false,
	ZIndex = 10,
	Parent = gui,
}, { corner(16) })
label({ Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0, 0, 0, 12), Text = "SHIFT COMPLETE", TextColor3 = GREEN, ZIndex = 11, Parent = summary })
local summaryText = label({
	Size = UDim2.new(1, -40, 0, 170),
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
	if s.lost > 0 then
		table.insert(lines, ("Lost in your tank: %d (unload before closing!)"):format(s.lost))
	end
	summaryText.Text = table.concat(lines, "\n")
	task.delay(Config.ELEVATOR_SECONDS, function()
		summary.Visible = true
	end)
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
-- CAMERA: fixed on the elevator doors while in the menu
-- ===================================================================
local menuCameraPart = workspace:WaitForChild("GooWorld"):WaitForChild("Lobby"):WaitForChild("MenuCamera") :: BasePart
local function applyCamera(phase: string)
	if phase == "lobby" then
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

local function fadeCover(show: boolean, text: string)
	coverLabel.Text = text
	if show then
		cover.Visible = true
	end
	local goal = if show then 0 else 1
	TweenService:Create(cover, TweenInfo.new(0.4), { BackgroundTransparency = goal }):Play()
	local tween = TweenService:Create(coverLabel, TweenInfo.new(0.4), { TextTransparency = goal })
	tween:Play()
	if not show then
		tween.Completed:Once(function()
			cover.Visible = false
		end)
	end
end

-- ===================================================================
-- RENDER
-- ===================================================================
local lastPhase = ""
local function onPhaseChanged(phase: string)
	menu.Visible = phase == "lobby"
	hud.Visible = phase == "shift" or phase == "closing"
	if phase == "descending" then
		fadeCover(true, "Going down to the factory floor...")
	elseif phase == "ascending" then
		fadeCover(true, "Factory closed. Heading back up...")
	elseif cover.Visible then
		fadeCover(false, coverLabel.Text)
	end
	applyCamera(phase)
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

	for key, b in passButtons do
		if state.passes[key] then
			b.Text = "Owned"
		end
	end
	local weights = Config.gloopWeights(state.luck)
	local total = 0
	for _, w in weights do
		total += w
	end
	local odds = { ("Monster odds at your luck (+%.0f%%):"):format(state.luck * 100) }
	for i, g in Config.Gloops do
		table.insert(odds, ("%s %.2f%%"):format(g.name, weights[i] / total * 100))
	end
	oddsLabel.Text = table.concat(odds, "   ")

	tankLabel.Text = ("Tank %d/%d"):format(state.carried, state.capacity)
	tankLabel.TextColor3 = if state.carried >= state.capacity then Color3.fromRGB(255, 90, 90) else GREEN
	hopperLabel.Text = ("Hopper %d"):format(state.queue)
	earnedLabel.Text = "+$" .. Config.formatNumber(state.shiftEarned)
	phaseLabel.Text = if state.phase == "closing" then "FACTORY CLOSING - UNLOAD NOW!" else ""
end

Remotes.State.OnClientEvent:Connect(function(newState)
	state = newState
	render()
end)

-- Live shift timer.
RunService.RenderStepped:Connect(function()
	if state and (state.phase == "shift" or state.phase == "closing") then
		local left = state.phaseEndsAt - workspace:GetServerTimeNow()
		timerLabel.Text = Config.formatTime(left)
		timerLabel.TextColor3 = if left <= Config.CLOSING_WARNING_SECONDS then Color3.fromRGB(255, 80, 60) else WHITE
	end
end)
