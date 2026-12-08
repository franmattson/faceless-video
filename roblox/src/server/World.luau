-- Builds the whole map from code: a sealed lobby and one sealed factory floor
-- per player. Every room has a ceiling, so no sky is ever visible.
-- No free models are used anywhere, so there is nothing hidden to audit.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Config = require(game.ReplicatedStorage.Shared.Config)

local World = {}

export type Factory = {
	index: number,
	doorClosed: CFrame,
	leaderboard: Frame,
	model: Model,
	origin: CFrame,
	elevatorSpawn: CFrame,
	elevatorDoor: BasePart,
	unloadPad: BasePart,
	hopper: BasePart,
	conveyorStart: Vector3,
	conveyorEnd: Vector3,
	vents: { CFrame },
	monsterFolder: Folder,
	-- Walkable floor area for monsters, in world space.
	minCorner: Vector3,
	maxCorner: Vector3,
}

export type Lobby = {
	spawnCFrame: CFrame,
	cameraCFrame: CFrame,
}

local METAL = Color3.fromRGB(70, 72, 80)
local DARK = Color3.fromRGB(35, 36, 42)
local HAZARD = Color3.fromRGB(240, 190, 40)

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" and k ~= "Shape" then
			(p :: any)[k] = v
		end
	end
	if props.Shape then
		-- Set shape first would resize; set after size and re-apply size.
		local size = p.Size
		p.Shape = props.Shape
		p.Size = size
	end
	p.Parent = parent
	return p
end

local function billboard(parent: Instance, text: string, size: UDim2, offsetY: number, color: Color3): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 120
	gui.Parent = parent
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	return label
end

local function ceilingLight(parent: Instance, cf: CFrame, color: Color3, range: number)
	local strip = part({
		Name = "Light",
		Size = Vector3.new(10, 0.4, 1.5),
		CFrame = cf,
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 1.6
	light.Shadows = true
	light.Parent = strip
end

-- A closed box: floor, four walls and a ceiling. size is the inside size.
local function room(parent: Instance, origin: CFrame, size: Vector3, floorColor: Color3, wallColor: Color3, floorMaterial: Enum.Material)
	local t = 2
	local x, y, z = size.X, size.Y, size.Z
	part({ Name = "Floor", Size = Vector3.new(x + t * 2, t, z + t * 2), CFrame = origin * CFrame.new(0, -t / 2, 0), Color = floorColor, Material = floorMaterial, Parent = parent })
	part({ Name = "Ceiling", Size = Vector3.new(x + t * 2, t, z + t * 2), CFrame = origin * CFrame.new(0, y + t / 2, 0), Color = DARK, Material = Enum.Material.Metal, Parent = parent })
	part({ Name = "WallN", Size = Vector3.new(x + t * 2, y, t), CFrame = origin * CFrame.new(0, y / 2, -z / 2 - t / 2), Color = wallColor, Material = Enum.Material.Concrete, Parent = parent })
	part({ Name = "WallS", Size = Vector3.new(x + t * 2, y, t), CFrame = origin * CFrame.new(0, y / 2, z / 2 + t / 2), Color = wallColor, Material = Enum.Material.Concrete, Parent = parent })
	part({ Name = "WallW", Size = Vector3.new(t, y, z), CFrame = origin * CFrame.new(-x / 2 - t / 2, y / 2, 0), Color = wallColor, Material = Enum.Material.Concrete, Parent = parent })
	part({ Name = "WallE", Size = Vector3.new(t, y, z), CFrame = origin * CFrame.new(x / 2 + t / 2, y / 2, 0), Color = wallColor, Material = Enum.Material.Concrete, Parent = parent })
end

local function setupLighting()
	for _, child in Lighting:GetChildren() do
		if child:IsA("Sky") or child:IsA("Atmosphere") or child:IsA("Clouds") then
			child:Destroy()
		end
	end
	Lighting.ClockTime = 0
	Lighting.Brightness = 0
	Lighting.Ambient = Color3.fromRGB(40, 40, 50)
	Lighting.OutdoorAmbient = Color3.fromRGB(20, 20, 25)
	Lighting.EnvironmentDiffuseScale = 0
	Lighting.EnvironmentSpecularScale = 0
	Lighting.FogColor = Color3.new(0, 0, 0)
	Lighting.FogEnd = 400
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
end

local function buildLobby(root: Folder): Lobby
	local model = Instance.new("Model")
	model.Name = "Lobby"
	model.Parent = root
	local origin = CFrame.new(0, 0, 0)
	local size = Vector3.new(50, 18, 40)
	room(model, origin, size, Color3.fromRGB(90, 70, 60), Color3.fromRGB(120, 110, 100), Enum.Material.WoodPlanks)

	-- Elevator doors on the north wall: the way down to the factory.
	local doorZ = -size.Z / 2 + 0.6
	-- A frame around the doors, and a lit cabin behind them that shows when they open.
	part({ Name = "ElevatorFrameL", Size = Vector3.new(1, 13, 0.8), CFrame = origin * CFrame.new(-6.5, 6.5, doorZ), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "ElevatorFrameR", Size = Vector3.new(1, 13, 0.8), CFrame = origin * CFrame.new(6.5, 6.5, doorZ), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "ElevatorFrameTop", Size = Vector3.new(14, 1.5, 0.8), CFrame = origin * CFrame.new(0, 12.25, doorZ), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "ElevatorInside", Size = Vector3.new(12, 11.5, 0.2), CFrame = origin * CFrame.new(0, 5.75, doorZ - 0.1), Color = Color3.fromRGB(95, 80, 55), Material = Enum.Material.Neon, Parent = model })
	part({ Name = "ElevatorDoorL", Size = Vector3.new(5.8, 11.5, 0.6), CFrame = origin * CFrame.new(-2.95, 5.75, doorZ + 0.5), Color = Color3.fromRGB(170, 175, 185), Material = Enum.Material.DiamondPlate, Parent = model })
	part({ Name = "ElevatorDoorR", Size = Vector3.new(5.8, 11.5, 0.6), CFrame = origin * CFrame.new(2.95, 5.75, doorZ + 0.5), Color = Color3.fromRGB(170, 175, 185), Material = Enum.Material.DiamondPlate, Parent = model })
	local sign = part({ Name = "ElevatorSign", Size = Vector3.new(14, 2.5, 0.4), CFrame = origin * CFrame.new(0, 14.5, doorZ + 0.3), Color = DARK, Material = Enum.Material.Neon, Parent = model })
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.CanvasSize = Vector2.new(560, 100)
	surface.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(120, 255, 120)
	text.Text = "FACTORY FLOOR  ▼"
	text.Parent = surface

	-- A little break room dressing.
	part({ Name = "Bench", Size = Vector3.new(10, 1.5, 3), CFrame = origin * CFrame.new(-14, 0.75, 8), Color = Color3.fromRGB(150, 60, 50), Parent = model })
	part({ Name = "Bench2", Size = Vector3.new(10, 1.5, 3), CFrame = origin * CFrame.new(14, 0.75, 8), Color = Color3.fromRGB(150, 60, 50), Parent = model })
	part({ Name = "Locker", Size = Vector3.new(3, 8, 3), CFrame = origin * CFrame.new(-22, 4, -10), Color = Color3.fromRGB(70, 110, 160), Material = Enum.Material.Metal, Parent = model })
	part({ Name = "Locker2", Size = Vector3.new(3, 8, 3), CFrame = origin * CFrame.new(-22, 4, -6), Color = Color3.fromRGB(70, 110, 160), Material = Enum.Material.Metal, Parent = model })
	for _, x in { -14, 14 } do
		for _, z in { -8, 10 } do
			ceilingLight(model, origin * CFrame.new(x, size.Y - 0.3, z), Color3.fromRGB(255, 225, 180), 28)
		end
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = origin * CFrame.new(0, 0.2, 6)
	spawn.Color = Color3.fromRGB(130, 90, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Duration = 0
	spawn.Parent = model

	-- The menu camera looks at the elevator doors from here.
	local cameraCFrame = CFrame.lookAt((origin * CFrame.new(0, 8, 17)).Position, (origin * CFrame.new(0, 6, doorZ)).Position)
	part({ Name = "MenuCamera", Size = Vector3.one, Transparency = 1, CanCollide = false, CanQuery = false, CFrame = cameraCFrame, Parent = model })

	return {
		spawnCFrame = origin * CFrame.new(0, 3, 6),
		cameraCFrame = cameraCFrame,
	}
end

local FACTORY_SIZE = Vector3.new(110, 22, 80)

local function buildFactory(root: Folder, index: number): Factory
	local model = Instance.new("Model")
	model.Name = "Factory" .. index
	model.Parent = root
	-- Factories sit far from the lobby and from each other, out of sight.
	local origin = CFrame.new((index - (Config.MAX_FACTORIES + 1) / 2) * 260, 0, 500)
	local sx, sy, sz = FACTORY_SIZE.X, FACTORY_SIZE.Y, FACTORY_SIZE.Z
	room(model, origin, FACTORY_SIZE, Color3.fromRGB(55, 58, 62), Color3.fromRGB(85, 88, 95), Enum.Material.DiamondPlate)

	-- Elevator alcove in the south wall: a small box whose north side is a door.
	local alcoveDepth = 12
	local wallS = model:FindFirstChild("WallS") :: BasePart
	wallS:Destroy()
	local zS = sz / 2
	part({ Name = "WallS_L", Size = Vector3.new((sx - 12) / 2 + 2, sy, 2), CFrame = origin * CFrame.new(-(sx / 2 + 2 + 6) / 2, sy / 2, zS + 1), Color = Color3.fromRGB(85, 88, 95), Material = Enum.Material.Concrete, Parent = model })
	part({ Name = "WallS_R", Size = Vector3.new((sx - 12) / 2 + 2, sy, 2), CFrame = origin * CFrame.new((sx / 2 + 2 + 6) / 2, sy / 2, zS + 1), Color = Color3.fromRGB(85, 88, 95), Material = Enum.Material.Concrete, Parent = model })
	part({ Name = "WallS_Top", Size = Vector3.new(12, sy - 14, 2), CFrame = origin * CFrame.new(0, 14 + (sy - 14) / 2, zS + 1), Color = Color3.fromRGB(85, 88, 95), Material = Enum.Material.Concrete, Parent = model })
	part({ Name = "ElevatorFloor", Size = Vector3.new(12, 2, alcoveDepth), CFrame = origin * CFrame.new(0, -1, zS + 2 + alcoveDepth / 2), Color = Color3.fromRGB(120, 120, 130), Material = Enum.Material.DiamondPlate, Parent = model })
	part({ Name = "ElevatorCeiling", Size = Vector3.new(16, 2, alcoveDepth + 2), CFrame = origin * CFrame.new(0, 15, zS + 2 + alcoveDepth / 2), Color = DARK, Parent = model })
	part({ Name = "ElevatorBack", Size = Vector3.new(16, 16, 2), CFrame = origin * CFrame.new(0, 7, zS + 3 + alcoveDepth), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "ElevatorSideL", Size = Vector3.new(2, 16, alcoveDepth), CFrame = origin * CFrame.new(-7, 7, zS + 2 + alcoveDepth / 2), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	part({ Name = "ElevatorSideR", Size = Vector3.new(2, 16, alcoveDepth), CFrame = origin * CFrame.new(7, 7, zS + 2 + alcoveDepth / 2), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	ceilingLight(model, origin * CFrame.new(0, 13.7, zS + 2 + alcoveDepth / 2), Color3.fromRGB(255, 240, 200), 16)
	local door = part({
		Name = "ElevatorDoor",
		Size = Vector3.new(12, 14, 1),
		CFrame = origin * CFrame.new(0, 7, zS + 1),
		Color = Color3.fromRGB(170, 175, 185),
		Material = Enum.Material.DiamondPlate,
		Parent = model,
	})

	-- Marks the elevator mouth so client cinematics can place the camera.
	part({ Name = "CamAnchor", Size = Vector3.one, Transparency = 1, CanCollide = false, CanQuery = false, CFrame = origin * CFrame.new(0, 0, zS), Parent = model })

	-- Hopper, unload pad and conveyor along the north wall.
	local zN = -sz / 2
	local hopper = part({
		Name = "Hopper",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(10, 10, 10),
		CFrame = origin * CFrame.new(-35, 6, zN + 8) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(200, 200, 210),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	billboard(hopper, "HOPPER", UDim2.fromOffset(160, 40), 7, Color3.new(1, 1, 1))
	local unloadPad = part({
		Name = "UnloadPad",
		Size = Vector3.new(12, 0.3, 8),
		CFrame = origin * CFrame.new(-35, 0.15, zN + 18),
		Color = Color3.fromRGB(80, 255, 120),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})
	billboard(unloadPad, "UNLOAD HERE", UDim2.fromOffset(200, 36), 3, Color3.fromRGB(180, 255, 180))
	part({ Name = "Conveyor", Size = Vector3.new(56, 1, 5), CFrame = origin * CFrame.new(-3, 1.4, zN + 8), Color = DARK, Material = Enum.Material.DiamondPlate, Parent = model })
	local press = part({ Name = "BottlingPress", Size = Vector3.new(14, 12, 12), CFrame = origin * CFrame.new(32, 6, zN + 8), Color = Color3.fromRGB(170, 70, 60), Material = Enum.Material.Metal, Parent = model })
	billboard(press, "BOTTLING PRESS", UDim2.fromOffset(220, 40), 8, Color3.fromRGB(255, 230, 150))

	-- Global leaderboard on the north wall, left of the hopper.
	local board = part({
		Name = "Leaderboard",
		Size = Vector3.new(13, 15, 0.6),
		CFrame = origin * CFrame.new(-47.5, 9, zN + 0.4),
		Color = DARK,
		Material = Enum.Material.Metal,
		Parent = model,
	})
	local boardGui = Instance.new("SurfaceGui")
	boardGui.Face = Enum.NormalId.Back
	boardGui.CanvasSize = Vector2.new(520, 600)
	boardGui.LightInfluence = 0
	boardGui.Parent = board
	local boardFrame = Instance.new("Frame")
	boardFrame.Size = UDim2.fromScale(1, 1)
	boardFrame.BackgroundColor3 = Color3.fromRGB(20, 18, 30)
	boardFrame.Parent = boardGui
	part({ Name = "LeaderboardFrame", Size = Vector3.new(14, 16, 0.4), CFrame = origin * CFrame.new(-47.5, 9, zN + 0.1), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })

	-- Vents along the east and west walls: monsters crawl out of these.
	local vents = {}
	for _, zOff in { -15, 5, 25 } do
		for _, side in { -1, 1 } do
			local x = side * (sx / 2 - 0.4)
			local cf = origin * CFrame.new(x, 2.5, zOff)
			part({ Name = "Vent", Size = Vector3.new(0.6, 4, 6), CFrame = cf, Color = Color3.fromRGB(25, 25, 28), Material = Enum.Material.Metal, Parent = model })
			local glow = part({ Name = "VentGlow", Size = Vector3.new(0.3, 3.4, 5.4), CFrame = cf * CFrame.new(-side * 0.35, 0, 0), Color = Color3.fromRGB(90, 255, 90), Material = Enum.Material.Neon, Transparency = 0.5, CanCollide = false, Parent = model })
			glow:SetAttribute("VentGlow", true)
			table.insert(vents, origin * CFrame.new(x - side * 4, 0, zOff))
		end
	end

	-- Crates and pillars to dodge around.
	local rng = Random.new(index * 7919)
	for i = 1, 8 do
		local x = rng:NextNumber(-sx / 2 + 14, sx / 2 - 14)
		local z = rng:NextNumber(-sz / 2 + 22, sz / 2 - 14)
		local h = rng:NextInteger(3, 6)
		part({ Name = "Crate" .. i, Size = Vector3.new(5, h, 5), CFrame = origin * CFrame.new(x, h / 2, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), Color = Color3.fromRGB(140, 105, 60), Material = Enum.Material.WoodPlanks, Parent = model })
	end
	for _, x in { -25, 25 } do
		part({ Name = "Pillar", Size = Vector3.new(3, sy, 3), CFrame = origin * CFrame.new(x, sy / 2, 5), Color = HAZARD, Material = Enum.Material.Metal, Parent = model })
	end

	for x = -40, 40, 26.6 do
		for _, z in { -20, 15 } do
			ceilingLight(model, origin * CFrame.new(x, sy - 0.3, z), Color3.fromRGB(210, 255, 210), 34)
		end
	end

	local monsterFolder = Instance.new("Folder")
	monsterFolder.Name = "Monsters"
	monsterFolder.Parent = model

	return {
		index = index,
		doorClosed = door.CFrame,
		leaderboard = boardFrame,
		model = model,
		origin = origin,
		elevatorSpawn = origin * CFrame.new(0, 3, zS + 2 + alcoveDepth / 2 + 2) * CFrame.Angles(0, 0, 0),
		elevatorDoor = door,
		unloadPad = unloadPad,
		hopper = hopper,
		conveyorStart = (origin * CFrame.new(-29, 2.2, zN + 8)).Position,
		conveyorEnd = (origin * CFrame.new(24, 2.2, zN + 8)).Position,
		vents = vents,
		monsterFolder = monsterFolder,
		minCorner = (origin * CFrame.new(-sx / 2 + 4, 0, -sz / 2 + 16)).Position,
		maxCorner = (origin * CFrame.new(sx / 2 - 4, 0, sz / 2 - 4)).Position,
	}
end

-- The elevator door slides sideways into the wall.
function World.setDoor(factory: Factory, open: boolean, instant: boolean?)
	local goal = if open then factory.doorClosed * CFrame.new(12, 0, 0) else factory.doorClosed
	if instant then
		factory.elevatorDoor.CFrame = goal
	else
		TweenService:Create(factory.elevatorDoor, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = goal }):Play()
	end
end

-- Repaint a factory for the floor it is being used as.
function World.applyFloor(factory: Factory, floorIndex: number)
	local theme = Config.Floors[floorIndex] or Config.Floors[1]
	for _, child in factory.model:GetChildren() do
		if child:IsA("BasePart") then
			local name = child.Name
			if name == "Floor" then
				child.Color = theme.floor
			elseif string.sub(name, 1, 4) == "Wall" then
				child.Color = theme.wall
			elseif name == "Light" then
				child.Color = theme.light
				local light = child:FindFirstChildOfClass("PointLight")
				if light then
					light.Color = theme.light
				end
			end
		end
	end
end

function World.setVents(factory: Factory, on: boolean)
	for _, child in factory.model:GetChildren() do
		if child:GetAttribute("VentGlow") then
			(child :: BasePart).Color = if on then Color3.fromRGB(90, 255, 90) else Color3.fromRGB(255, 60, 40)
		end
	end
end

function World.randomFloorPoint(factory: Factory): Vector3
	local a, b = factory.minCorner, factory.maxCorner
	return Vector3.new(a.X + math.random() * (b.X - a.X), 0, a.Z + math.random() * (b.Z - a.Z))
end

function World.clampToFloor(factory: Factory, p: Vector3): Vector3
	local a, b = factory.minCorner, factory.maxCorner
	return Vector3.new(math.clamp(p.X, a.X, b.X), p.Y, math.clamp(p.Z, a.Z, b.Z))
end

function World.build(): (Lobby, { Factory })
	setupLighting()
	local root = Instance.new("Folder")
	root.Name = "GooWorld"
	root.Parent = workspace
	local lobby = buildLobby(root)
	local factories = {}
	for i = 1, Config.MAX_FACTORIES do
		factories[i] = buildFactory(root, i)
	end
	return lobby, factories
end

return World
