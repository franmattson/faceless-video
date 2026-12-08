-- Attacking during a shift, plus all the juice: swing and recoil, tracers,
-- damage numbers, knockout punches and the rare-catch celebration.
-- The client only says where it aimed; the server decides what got hit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "GooCombat"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local function inShift(): boolean
	local phase = player:GetAttribute("Phase")
	return phase == "shift" or phase == "closing"
end

local function currentTool(): Tool?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Tool")
end

local function weaponDef()
	local tool = currentTool()
	local id = tool and tool:GetAttribute("WeaponId")
	return Config.Weapons[Config.WeaponIndex[id or "Fists"] or 1]
end

-- ===== Aim =====
local function aimPoint(screenPos: Vector2): Vector3
	local ray = camera:ScreenPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	return if hit then hit.Position else ray.Origin + ray.Direction * 300
end

-- ===== Local effects =====
local function muzzlePosition(): Vector3?
	local tool = currentTool()
	local handle = tool and tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle") :: Attachment?
	if muzzle then
		return muzzle.WorldPosition
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position + Vector3.new(0, 1.5, 0)
end

local function tracer(from: Vector3, to: Vector3, color: Color3, width: number)
	local length = (to - from).Magnitude
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(width, width, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	beam.Parent = workspace
	TweenService:Create(beam, TweenInfo.new(0.12), { Transparency = 1 }):Play()
	Debris:AddItem(beam, 0.15)
end

local function flash(at: Vector3)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 220, 120)
	p.Size = Vector3.one * 0.8
	p.Position = at
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(0.08), { Size = Vector3.one * 1.4, Transparency = 1 }):Play()
	Debris:AddItem(p, 0.1)
end

local function rocket(from: Vector3, to: Vector3)
	local r = Instance.new("Part")
	r.Anchored = true
	r.CanCollide = false
	r.CanQuery = false
	r.Size = Vector3.new(0.5, 0.5, 1.6)
	r.Color = Color3.fromRGB(110, 40, 30)
	r.CFrame = CFrame.lookAt(from, to)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Parent = r
	r.Parent = workspace
	local t = math.max(0.08, (to - from).Magnitude / 160)
	TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + (to - from)) }):Play()
	Debris:AddItem(r, t)
end

-- Melee swing: whip the tool grip forward and back.
local swinging = false
local function swing()
	local tool = currentTool()
	if not tool or swinging then
		return
	end
	swinging = true
	local base = tool.Grip
	tool.Grip = base * CFrame.Angles(math.rad(-70), 0, 0)
	task.delay(0.12, function()
		if tool.Parent then
			tool.Grip = base
		end
		swinging = false
	end)
end

-- Gun recoil: kick the camera up a touch.
local function recoil(amount: number)
	camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(amount), 0, 0)
end

-- ===== Firing =====
local lastShot = 0
local holding = false
local holdPos = Vector2.zero

local function fire(screenPos: Vector2)
	if not inShift() then
		return
	end
	local def = weaponDef()
	local t = os.clock()
	if t - lastShot < def.cooldown then
		return
	end
	local tool = currentTool()
	local ammo = tool and tool:GetAttribute("Ammo")
	if type(ammo) == "number" and ammo <= 0 then
		return
	end
	lastShot = t
	local aim = aimPoint(screenPos)
	Remotes.Attack:FireServer(aim)

	local from = muzzlePosition()
	if def.kind == "melee" then
		swing()
	elseif from then
		local dir = (aim - from)
		local to = if dir.Magnitude > def.range then from + dir.Unit * def.range else aim
		if def.kind == "gun" then
			flash(from)
			tracer(from, to, Color3.fromRGB(255, 230, 150), 0.12)
			recoil(if def.id == "Pistol" then 0.8 else 0.4)
		else
			rocket(from, to)
			recoil(2)
		end
	end
end

local AUTO = { SMG = true, AssaultRifle = true, Chainsaw = true }

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not inShift() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		holding = true
		holdPos = Vector2.new(input.Position.X, input.Position.Y)
		fire(holdPos)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if holding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		holdPos = Vector2.new(input.Position.X, input.Position.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		holding = false
	end
end)
RunService.Heartbeat:Connect(function()
	if holding and AUTO[weaponDef().id] then
		fire(holdPos)
	end
end)

-- ===== Hit feedback from the server =====
local function popText(at: Vector3, text: string, color: Color3, big: boolean)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.1
	anchor.Position = at + Vector3.new((math.random() - 0.5) * 1.5, 0, (math.random() - 0.5) * 1.5)
	anchor.Parent = workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = if big then UDim2.fromOffset(260, 60) else UDim2.fromOffset(110, 36)
	bb.AlwaysOnTop = true
	bb.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = bb
	local up = TweenService:Create(bb, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 3, 0) })
	up:Play()
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 0.85)
end

local function fovPunch(amount: number)
	local base = 70
	camera.FieldOfView = base - amount
	TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = base }):Play()
end

Remotes.Hit.OnClientEvent:Connect(function(hit)
	popText(hit.position, tostring(hit.damage), Color3.fromRGB(255, 255, 255), false)
	if hit.ko then
		local tier = Config.Tiers[hit.tier]
		popText(hit.position + Vector3.new(0, 1.5, 0), "KNOCKED OUT!", tier.color, true)
		fovPunch(if hit.tier >= 4 then 10 else 5)
	end
end)

-- ===== Rare catch celebration =====
local banner = Instance.new("Frame")
banner.Size = UDim2.new(1, 0, 0, 170)
banner.Position = UDim2.new(0, 0, 0.18, 0)
banner.BackgroundTransparency = 1
banner.Visible = false
banner.Parent = gui
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner
local tierLabel = Instance.new("TextLabel")
tierLabel.Size = UDim2.new(1, 0, 0, 80)
tierLabel.BackgroundTransparency = 1
tierLabel.Font = Enum.Font.FredokaOne
tierLabel.TextScaled = true
tierLabel.TextStrokeTransparency = 0
tierLabel.Parent = banner
local nameLabel = tierLabel:Clone()
nameLabel.Size = UDim2.new(1, 0, 0, 50)
nameLabel.Position = UDim2.new(0, 0, 0, 80)
nameLabel.TextColor3 = Color3.new(1, 1, 1)
nameLabel.Parent = banner
local newLabel = tierLabel:Clone()
newLabel.Size = UDim2.new(1, 0, 0, 34)
newLabel.Position = UDim2.new(0, 0, 0, 134)
newLabel.TextColor3 = Color3.fromRGB(120, 220, 255)
newLabel.Parent = banner

local screenFlash = Instance.new("Frame")
screenFlash.Size = UDim2.fromScale(1, 1)
screenFlash.BackgroundTransparency = 1
screenFlash.ZIndex = 0
screenFlash.Parent = gui

local function confetti(colors: { Color3 }, count: number)
	local size = gui.AbsoluteSize
	for _ = 1, count do
		local bit = Instance.new("Frame")
		bit.Size = UDim2.fromOffset(math.random(8, 14), math.random(14, 22))
		bit.BorderSizePixel = 0
		bit.BackgroundColor3 = colors[math.random(1, #colors)]
		bit.Rotation = math.random(0, 360)
		local x = math.random() * size.X
		bit.Position = UDim2.fromOffset(x, -30)
		bit.Parent = gui
		local t = 1.4 + math.random() * 1.2
		TweenService:Create(bit, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(x + (math.random() - 0.5) * 300, size.Y + 40),
			Rotation = bit.Rotation + math.random(-540, 540),
		}):Play()
		Debris:AddItem(bit, t)
	end
end

local celebrationId = 0
Remotes.Catch.OnClientEvent:Connect(function(catch)
	local info = Config.Gloops[catch.species]
	local tier = Config.Tiers[info.tier]
	if catch.first then
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		if head then
			popText(head.Position + Vector3.new(0, 2.5, 0), "NEW! +" .. catch.research .. " Research", Color3.fromRGB(120, 220, 255), true)
		end
	end
	if info.tier < Config.CELEBRATE_TIER then
		return
	end
	celebrationId += 1
	local id = celebrationId
	tierLabel.Text = tier.name .. "!"
	tierLabel.TextColor3 = tier.color
	nameLabel.Text = "You caught a " .. info.name
	newLabel.Text = if catch.first then "NEW Goo-dex entry  +" .. catch.research .. " Research" else ""
	banner.Visible = true
	bannerScale.Scale = 0.3
	TweenService:Create(bannerScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	confetti({ tier.color, info.color, Color3.new(1, 1, 1) }, 20 + info.tier * 12)
	fovPunch(4 + info.tier * 2)
	if info.tier >= 5 then
		screenFlash.BackgroundColor3 = tier.color
		screenFlash.BackgroundTransparency = 0.35
		TweenService:Create(screenFlash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end
	task.delay(2.6, function()
		if celebrationId == id then
			TweenService:Create(bannerScale, TweenInfo.new(0.25), { Scale = 0 }):Play()
			task.wait(0.25)
			if celebrationId == id then
				banner.Visible = false
			end
		end
	end)
end)

-- Ammo counter and Ammo Refill button (bottom right) while on shift.
local MarketplaceService = game:GetService("MarketplaceService")
local ammoFrame = Instance.new("Frame")
ammoFrame.Size = UDim2.fromOffset(230, 96)
ammoFrame.Position = UDim2.new(1, -246, 1, -170)
ammoFrame.BackgroundColor3 = Color3.fromRGB(28, 24, 40)
ammoFrame.BackgroundTransparency = 0.2
ammoFrame.Visible = false
ammoFrame.Parent = gui
local ammoCorner = Instance.new("UICorner")
ammoCorner.CornerRadius = UDim.new(0, 12)
ammoCorner.Parent = ammoFrame
local weaponName = Instance.new("TextLabel")
weaponName.Size = UDim2.new(1, -16, 0, 24)
weaponName.Position = UDim2.fromOffset(8, 4)
weaponName.BackgroundTransparency = 1
weaponName.Font = Enum.Font.FredokaOne
weaponName.TextScaled = true
weaponName.TextColor3 = Color3.new(1, 1, 1)
weaponName.TextXAlignment = Enum.TextXAlignment.Left
weaponName.Parent = ammoFrame
local ammoLabel = weaponName:Clone()
ammoLabel.Size = UDim2.new(1, -16, 0, 30)
ammoLabel.Position = UDim2.fromOffset(8, 28)
ammoLabel.TextColor3 = Color3.fromRGB(255, 205, 60)
ammoLabel.Parent = ammoFrame
local refill = Instance.new("TextButton")
refill.Size = UDim2.new(1, -16, 0, 28)
refill.Position = UDim2.fromOffset(8, 62)
refill.BackgroundColor3 = Color3.fromRGB(90, 190, 255)
refill.Font = Enum.Font.FredokaOne
refill.TextScaled = true
refill.TextColor3 = Color3.fromRGB(28, 24, 40)
local refillProduct = Config.Products.AmmoRefill
refill.Text = if refillProduct.id == 0 then "Refill ammo (soon)" else "REFILL AMMO  R$ " .. refillProduct.price
refill.Parent = ammoFrame
local refillCorner = Instance.new("UICorner")
refillCorner.CornerRadius = UDim.new(0, 8)
refillCorner.Parent = refill
refill.MouseButton1Click:Connect(function()
	if refillProduct.id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, refillProduct.id)
	end
end)
RunService.RenderStepped:Connect(function()
	local on = inShift()
	ammoFrame.Visible = on
	if not on then
		return
	end
	local tool = currentTool()
	local def = weaponDef()
	weaponName.Text = def.name .. "   (keys 1-8 to switch)"
	local ammo = tool and tool:GetAttribute("Ammo")
	local max = tool and tool:GetAttribute("MaxAmmo")
	if type(ammo) == "number" then
		ammoLabel.Text = ("%d / %d"):format(ammo, if type(max) == "number" then max else ammo)
		ammoLabel.TextColor3 = if ammo <= (if type(max) == "number" then max * 0.2 else 5) then Color3.fromRGB(255, 90, 70) else Color3.fromRGB(255, 205, 60)
	else
		ammoLabel.Text = "Unlimited"
		ammoLabel.TextColor3 = Color3.fromRGB(255, 205, 60)
	end
end)

-- Crosshair while on shift (mouse users).
local crosshair = Instance.new("TextLabel")
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(30, 30)
crosshair.BackgroundTransparency = 1
crosshair.Font = Enum.Font.GothamBold
crosshair.TextScaled = true
crosshair.TextColor3 = Color3.new(1, 1, 1)
crosshair.TextStrokeTransparency = 0.3
crosshair.Text = "+"
crosshair.Visible = false
crosshair.Parent = gui
RunService.RenderStepped:Connect(function()
	local show = inShift() and UserInputService.MouseEnabled
	crosshair.Visible = show
	if show then
		local m = UserInputService:GetMouseLocation()
		crosshair.Position = UDim2.fromOffset(m.X, m.Y)
	end
end)
