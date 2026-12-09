-- Blackout shift event: the factory lights die and you get a flashlight
-- that aims wherever your mouse points (or your last tap on phones and
-- tablets, or straight ahead if you haven't tapped yet).
-- All of this is local to your screen; the server only sets the
-- "Blackout" attribute on the player.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local gooWorld = workspace:WaitForChild("GooWorld")

local active = false
local saved = {} -- things we switched off, to put back afterwards
local savedLighting: { [string]: any }? = nil
local connections: { RBXScriptConnection } = {}
local beam: SpotLight? = nil
local aura: PointLight? = nil
local aimAttachment: Attachment? = nil
local lastTouch: Vector2? = nil
local usingTouch = false

-- Big red banner.
local gui = Instance.new("ScreenGui")
gui.Name = "BlackoutBanner"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")
local banner = Instance.new("TextLabel")
banner.Size = UDim2.new(1, 0, 0, 120)
banner.Position = UDim2.new(0, 0, 0.32, 0)
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.FredokaOne
banner.TextScaled = true
banner.Text = "BLACKOUT"
banner.TextColor3 = Color3.fromRGB(255, 40, 40)
banner.TextStrokeColor3 = Color3.new(0, 0, 0)
banner.TextStrokeTransparency = 0
banner.TextTransparency = 1
banner.Visible = false
banner.Parent = gui
local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(1, 0, 0, 34)
subtitle.Position = UDim2.new(0, 0, 1, 4)
subtitle.BackgroundTransparency = 1
subtitle.Font = Enum.Font.FredokaOne
subtitle.TextScaled = true
subtitle.Text = "Use your flashlight! Everything sells for 1.5x"
subtitle.TextColor3 = Color3.fromRGB(255, 230, 200)
subtitle.TextStrokeTransparency = 0.2
subtitle.TextTransparency = 1
subtitle.Parent = banner

local function showBanner()
	banner.Visible = true
	banner.TextTransparency = 1
	subtitle.TextTransparency = 1
	-- Flicker in like failing power.
	for _, t in { 0, 1, 0, 1, 0 } do
		banner.TextTransparency = t
		task.wait(0.08)
	end
	subtitle.TextTransparency = 0
	task.wait(2.2)
	local info = TweenInfo.new(0.8)
	TweenService:Create(banner, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(subtitle, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.wait(0.8)
	banner.Visible = false
	banner.TextStrokeTransparency = 0
	subtitle.TextStrokeTransparency = 0.2
end

local function myFactory(): Instance?
	local index = player:GetAttribute("FactoryIndex")
	return index and gooWorld:FindFirstChild("Factory" .. index)
end

local function isMonster(inst: Instance, factory: Instance): boolean
	local monsters = factory:FindFirstChild("Monsters")
	return monsters ~= nil and inst:IsDescendantOf(monsters)
end

local function remember(inst: Instance, prop: string, value: any)
	local target: any = inst
	table.insert(saved, { inst = inst, prop = prop, value = target[prop] })
	target[prop] = value
end

-- Monster eyes glow in the dark so you can spot them.
local function glowEyes(inst: Instance)
	if inst:IsA("BasePart") and inst.Name == "Eye" then
		inst.Material = Enum.Material.Neon
		inst.Color = Color3.fromRGB(255, 255, 210)
	end
end

local function aimPoint(origin: Vector3, root: BasePart): Vector3
	local screen: Vector2? = nil
	if usingTouch then
		screen = lastTouch
	else
		screen = UserInputService:GetMouseLocation()
	end
	if not screen then
		return origin + root.CFrame.LookVector * 40
	end
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	local point = if hit then hit.Position else ray.Origin + ray.Direction * 300
	if (point - origin).Magnitude < 2 then
		return origin + root.CFrame.LookVector * 40
	end
	return point
end

local function stop()
	if not active then
		return
	end
	active = false
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	for i = #saved, 1, -1 do
		local entry = saved[i]
		local target: any = entry.inst
		if target.Parent then
			target[entry.prop] = entry.value
		end
	end
	table.clear(saved)
	if savedLighting then
		local lighting: any = Lighting
		for prop, value in savedLighting do
			lighting[prop] = value
		end
		savedLighting = nil
	end
	if aimAttachment then
		aimAttachment:Destroy()
	end
	if aura then
		aura:Destroy()
	end
	beam, aura, aimAttachment = nil, nil, nil
	banner.Visible = false
end

local function start()
	local factory = myFactory()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if active or not factory or not root then
		return
	end
	active = true

	-- Kill the factory lights (monster glows stay on).
	for _, inst in factory:GetDescendants() do
		if isMonster(inst, factory) then
			continue
		end
		if inst:IsA("Light") then
			remember(inst, "Enabled", false)
		elseif inst:IsA("BasePart") and inst.Material == Enum.Material.Neon then
			remember(inst, "Material", Enum.Material.SmoothPlastic)
			remember(inst, "Color", (inst.Color :: Color3):Lerp(Color3.new(0, 0, 0), 0.85))
		elseif inst:IsA("ParticleEmitter") then
			remember(inst, "Enabled", false)
		end
	end
	savedLighting = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		FogColor = Lighting.FogColor,
		FogEnd = Lighting.FogEnd,
		Brightness = Lighting.Brightness,
	}
	Lighting.Ambient = Color3.fromRGB(4, 4, 6)
	Lighting.OutdoorAmbient = Color3.fromRGB(0, 0, 0)
	Lighting.FogColor = Color3.fromRGB(0, 0, 0)
	Lighting.FogEnd = 140
	Lighting.Brightness = 0

	local monsters = factory:FindFirstChild("Monsters")
	if monsters then
		for _, inst in monsters:GetDescendants() do
			glowEyes(inst)
		end
		table.insert(connections, monsters.DescendantAdded:Connect(glowEyes))
	end

	-- The flashlight.
	local attachment = Instance.new("Attachment")
	attachment.Name = "Flashlight"
	attachment.Parent = root
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Angle = 50
	spot.Range = 60
	spot.Brightness = 6
	spot.Color = Color3.fromRGB(255, 245, 215)
	spot.Shadows = true
	spot.Parent = attachment
	local glow = Instance.new("PointLight")
	glow.Range = 9
	glow.Brightness = 0.6
	glow.Color = Color3.fromRGB(255, 240, 210)
	glow.Parent = root
	aimAttachment, beam, aura = attachment, spot, glow

	table.insert(connections, RunService.RenderStepped:Connect(function()
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or not aimAttachment or aimAttachment.Parent ~= r then
			return
		end
		local origin = r.Position + Vector3.new(0, 1.5, 0)
		aimAttachment.WorldCFrame = CFrame.lookAt(origin, aimPoint(origin, r))
	end))

	task.spawn(showBanner)
end

UserInputService.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		usingTouch = true
		lastTouch = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.MouseButton1 then
		usingTouch = false
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		lastTouch = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		usingTouch = false
	end
end)

local function refresh()
	if player:GetAttribute("Blackout") then
		start()
	else
		stop()
	end
end
player:GetAttributeChangedSignal("Blackout"):Connect(refresh)
player.CharacterAdded:Connect(function()
	stop()
	task.wait(0.5)
	refresh()
end)
refresh()
