-- Builds the whole map from code: the spawn hub and one plot per player.
-- No free models are used anywhere, so there is nothing hidden to audit.

local Config = require(game.ReplicatedStorage.Shared.Config)

local World = {}

export type Plot = {
	index: number,
	model: Model,
	origin: CFrame,
	hopper: BasePart,
	depositPad: BasePart,
	conveyorStart: Vector3,
	conveyorEnd: Vector3,
	gloopFolder: Folder,
	signLabel: TextLabel,
	spawnCFrame: CFrame,
}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function billboard(parent: Instance, text: string, size: UDim2, offsetY: number, color: Color3): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 200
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

local function buildHub(root: Folder)
	if not workspace:FindFirstChild("Baseplate") then
		part({
			Name = "Ground",
			Size = Vector3.new(800, 2, 800),
			Position = Vector3.new(0, -1, 0),
			Color = Color3.fromRGB(70, 60, 90),
			Material = Enum.Material.Slate,
			Parent = root,
		})
	end
	local pad = part({
		Name = "HubPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 60, 60),
		CFrame = CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(45, 40, 70),
		Parent = root,
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(0, 1.1, 0)
	spawn.Color = Color3.fromRGB(130, 90, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Duration = 0
	spawn.Parent = root
	local sign = part({
		Name = "TitleSign",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CanCollide = false,
		Position = Vector3.new(0, 18, 0),
		Parent = root,
	})
	billboard(sign, "METEOR GOO FACTORY", UDim2.fromOffset(500, 90), 0, Color3.fromRGB(150, 255, 120))
	return pad
end

local function buildPlot(root: Folder, index: number): Plot
	local angle = (index - 1) / Config.MAX_PLOTS * math.pi * 2
	local center = Vector3.new(math.cos(angle), 0, math.sin(angle)) * Config.PLOT_RING_RADIUS
	-- Local -Z faces the hub.
	local origin = CFrame.lookAt(center, Vector3.zero)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model.Parent = root

	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, -z)
	end

	local size = Config.PLOT_SIZE
	local base = part({
		Name = "Base",
		Size = Vector3.new(size, 1, size),
		CFrame = at(0, 0.5, 0),
		Color = Color3.fromRGB(60, 120, 70),
		Material = Enum.Material.Grass,
		Parent = model,
	})
	model.PrimaryPart = base

	-- Low walls round the back and sides so gloops feel "on your land".
	local wallColor = Color3.fromRGB(90, 80, 110)
	part({ Name = "WallBack", Size = Vector3.new(size, 3, 1), CFrame = at(0, 2.5, -size / 2), Color = wallColor, Parent = model })
	part({ Name = "WallL", Size = Vector3.new(1, 3, size), CFrame = at(-size / 2, 2.5, 0), Color = wallColor, Parent = model })
	part({ Name = "WallR", Size = Vector3.new(1, 3, size), CFrame = at(size / 2, 2.5, 0), Color = wallColor, Parent = model })

	-- Factory strip at the front (nearest the hub).
	local front = size / 2 - 14
	local hopper = part({
		Name = "Hopper",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(10, 9, 9),
		CFrame = at(-34, 6, front) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(200, 200, 210),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	billboard(hopper, "HOPPER", UDim2.fromOffset(160, 40), 7, Color3.new(1, 1, 1))

	local depositPad = part({
		Name = "DepositPad",
		Size = Vector3.new(10, 0.4, 8),
		CFrame = at(-34, 1.2, front - 9),
		Color = Color3.fromRGB(80, 255, 120),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})
	billboard(depositPad, "Step here to unload", UDim2.fromOffset(220, 36), 3, Color3.fromRGB(180, 255, 180))

	local conveyorStart = at(-28, 2.2, front).Position
	local conveyorEnd = at(24, 2.2, front).Position
	part({
		Name = "Conveyor",
		Size = Vector3.new(52, 1, 5),
		CFrame = at(-2, 1.4, front),
		Color = Color3.fromRGB(35, 35, 40),
		Material = Enum.Material.DiamondPlate,
		Parent = model,
	})

	local factory = part({
		Name = "Factory",
		Size = Vector3.new(16, 14, 14),
		CFrame = at(36, 7.5, front),
		Color = Color3.fromRGB(170, 70, 60),
		Material = Enum.Material.Brick,
		Parent = model,
	})
	part({
		Name = "Chimney",
		Size = Vector3.new(3, 8, 3),
		CFrame = at(40, 18, front + 3),
		Color = Color3.fromRGB(90, 90, 90),
		Parent = model,
	})
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(140, 255, 140)
	smoke.Opacity = 0.15
	smoke.RiseVelocity = 4
	smoke.Parent = model:FindFirstChild("Chimney")
	billboard(factory, "BOTTLING PLANT", UDim2.fromOffset(220, 40), 9, Color3.fromRGB(255, 230, 150))

	local signPost = part({
		Name = "OwnerSign",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CanCollide = false,
		CFrame = at(0, 14, size / 2),
		Parent = model,
	})
	local signLabel = billboard(signPost, "Empty plot", UDim2.fromOffset(320, 60), 0, Color3.new(1, 1, 1))

	local gloopFolder = Instance.new("Folder")
	gloopFolder.Name = "Gloops"
	gloopFolder.Parent = model

	return {
		index = index,
		model = model,
		origin = origin,
		hopper = hopper,
		depositPad = depositPad,
		conveyorStart = conveyorStart,
		conveyorEnd = conveyorEnd,
		gloopFolder = gloopFolder,
		signLabel = signLabel,
		spawnCFrame = at(0, 4, front - 22) * CFrame.Angles(0, math.pi, 0),
	}
end

-- Random landing spot in the meteor field (the back two thirds of the plot).
function World.randomLandingSpot(plot: Plot): Vector3
	local half = Config.PLOT_SIZE / 2 - 6
	local x = math.random() * 2 * half - half
	local z = -half + math.random() * (half + Config.PLOT_SIZE / 2 - 38)
	return (plot.origin * CFrame.new(x, 2.5, -z)).Position
end

function World.build(): { Plot }
	local root = Instance.new("Folder")
	root.Name = "GooWorld"
	root.Parent = workspace
	buildHub(root)
	local plots = {}
	for i = 1, Config.MAX_PLOTS do
		plots[i] = buildPlot(root, i)
	end
	return plots
end

return World
