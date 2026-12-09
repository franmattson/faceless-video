-- Builds each monster's body from simple parts: eyes with pupils, mouths,
-- spikes, horns, antennae, feet, tails. Shared so the server can spawn them
-- and the client can show them in the Goo-dex.
--
-- build() returns the root "Body" part; every other part is a child of it.
-- All parts are anchored, and the server moves children along with the root.

local MonsterModels = {}

type Spec = { [string]: any }

local function newPart(parent: Instance, shape: Enum.PartType?, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape == Enum.PartType.Ball then
		-- Ball parts must be perfectly round; a sphere mesh can be squashed.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.Parent = parent
	return w
end

local BLACK = Color3.fromRGB(20, 20, 24)
local WHITE = Color3.new(1, 1, 1)

-- Eyes: white ball + black pupil. `spread` is sideways, `height` up from centre.
local function eyes(root: BasePart, s: number, count: number, spread: number, height: number, eyeSize: number, forward: number)
	local positions = if count == 1 then { 0 } elseif count == 2 then { -spread, spread } else { -spread, 0, spread }
	for i, x in positions do
		local y = height + (if count == 3 and i == 2 then eyeSize * 0.6 else 0)
		local eyeCF = root.CFrame * CFrame.new(x * s, y * s, -forward * s)
		newPart(root, Enum.PartType.Ball, Vector3.one * eyeSize * s, eyeCF, WHITE).Name = "Eye" -- glows in a Blackout
		newPart(root, Enum.PartType.Ball, Vector3.one * eyeSize * 0.5 * s, eyeCF * CFrame.new(0, 0, -eyeSize * 0.32 * s), BLACK)
	end
end

local function mouth(root: BasePart, s: number, width: number, height: number, y: number, forward: number, teeth: boolean)
	local cf = root.CFrame * CFrame.new(0, y * s, -forward * s)
	newPart(root, nil, Vector3.new(width * s, height * s, 0.2 * s), cf, BLACK)
	if teeth then
		for _, x in { -0.3, 0, 0.3 } do
			wedge(root, Vector3.new(0.12 * s, 0.18 * s, 0.1 * s), cf * CFrame.new(x * width * s, height * 0.32 * s, -0.08 * s) * CFrame.Angles(math.pi, 0, 0), WHITE)
		end
	end
end

local function feet(root: BasePart, s: number, color: Color3)
	for _, x in { -0.25, 0.25 } do
		newPart(root, Enum.PartType.Ball, Vector3.new(0.35, 0.22, 0.45) * s, root.CFrame * CFrame.new(x * s, -0.45 * s, -0.1 * s), color)
	end
end

local function antenna(root: BasePart, s: number, x: number, color: Color3, tipColor: Color3)
	local base = root.CFrame * CFrame.new(x * s, 0.45 * s, 0) * CFrame.Angles(0, 0, -x * 0.8)
	newPart(root, nil, Vector3.new(0.08, 0.5, 0.08) * s, base * CFrame.new(0, 0.25 * s, 0), color)
	newPart(root, Enum.PartType.Ball, Vector3.one * 0.2 * s, base * CFrame.new(0, 0.52 * s, 0), tipColor, Enum.Material.Neon)
end

local function spikes(root: BasePart, s: number, color: Color3, count: number, material: Enum.Material?)
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local cf = root.CFrame * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.new(0, 0.48 * s, 0)
		wedge(root, Vector3.new(0.15, 0.45, 0.3) * s, cf, color, material)
	end
end

local function horns(root: BasePart, s: number, color: Color3)
	for _, x in { -1, 1 } do
		local cf = root.CFrame * CFrame.new(x * 0.3 * s, 0.4 * s, 0) * CFrame.Angles(0, 0, -x * 0.5)
		wedge(root, Vector3.new(0.12, 0.5, 0.25) * s, cf * CFrame.new(0, 0.2 * s, 0), color)
	end
end

local function tail(root: BasePart, s: number, color: Color3, transparency: number)
	for i = 1, 4 do
		local t = newPart(root, Enum.PartType.Ball, Vector3.one * (0.55 - i * 0.1) * s, root.CFrame * CFrame.new(0, -0.15 * s - i * 0.06 * s, (0.3 + i * 0.25) * s), color, Enum.Material.Neon)
		t.Transparency = transparency + i * 0.1
	end
end

local function cork(root: BasePart, s: number)
	newPart(root, Enum.PartType.Cylinder, Vector3.new(0.4, 0.5, 0.5) * s, root.CFrame * CFrame.new(0, 0.55 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 140, 90), Enum.Material.Wood)
end

local function crown(root: BasePart, s: number)
	local gold = Color3.fromRGB(255, 215, 80)
	newPart(root, Enum.PartType.Cylinder, Vector3.new(0.15, 0.55, 0.55) * s, root.CFrame * CFrame.new(0, 0.48 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), gold, Enum.Material.Metal)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		wedge(root, Vector3.new(0.08, 0.2, 0.12) * s, root.CFrame * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.62 * s, -0.24 * s), gold, Enum.Material.Metal)
	end
end

local function rings(root: BasePart, s: number, color: Color3)
	for i, tilt in { 20, -35 } do
		local ring = newPart(root, Enum.PartType.Cylinder, Vector3.new(0.05, 1.5, 1.5) * s, root.CFrame * CFrame.Angles(math.rad(tilt), math.rad(i * 60), math.rad(90)), color, Enum.Material.Neon)
		ring.Transparency = 0.55
	end
end

-- Body styles. s = overall size in studs. Root is the main body.
local STYLES: { [string]: (root: BasePart, s: number, spec: Spec) -> () } = {
	blob = function(root, s, spec)
		root.Size = Vector3.new(1, 0.8, 1) * s
		eyes(root, s, 2, 0.18, 0.12, 0.26, 0.36)
		mouth(root, s, 0.3, 0.06, -0.1, 0.42, false)
		feet(root, s, spec.color:Lerp(BLACK, 0.25))
	end,
	fizzy = function(root, s, spec)
		root.Size = Vector3.new(0.9, 0.9, 0.9) * s
		eyes(root, s, 2, 0.17, 0.1, 0.3, 0.33)
		mouth(root, s, 0.22, 0.12, -0.15, 0.4, false)
		antenna(root, s, -0.18, spec.color, Color3.fromRGB(255, 255, 140))
		antenna(root, s, 0.18, spec.color, Color3.fromRGB(255, 255, 140))
		feet(root, s, spec.color:Lerp(BLACK, 0.3))
	end,
	lumpy = function(root, s, spec)
		root.Size = Vector3.new(1.1, 0.75, 1) * s
		for _, off in { Vector3.new(-0.35, 0.25, 0.1), Vector3.new(0.3, 0.3, 0.2), Vector3.new(0, 0.35, 0.3) } do
			newPart(root, Enum.PartType.Ball, Vector3.one * 0.4 * s, root.CFrame * CFrame.new(off * s), spec.color:Lerp(BLACK, 0.15), Enum.Material.Slate)
		end
		eyes(root, s, 3, 0.2, 0.05, 0.2, 0.4)
		mouth(root, s, 0.4, 0.08, -0.15, 0.45, true)
		feet(root, s, spec.color:Lerp(BLACK, 0.35))
	end,
	crystal = function(root, s, spec)
		root.Size = Vector3.new(0.8, 0.8, 0.8) * s
		spikes(root, s, spec.color:Lerp(WHITE, 0.3), 6, Enum.Material.Glass)
		eyes(root, s, 1, 0, 0.05, 0.36, 0.32)
		feet(root, s, spec.color:Lerp(BLACK, 0.3))
	end,
	royal = function(root, s, spec)
		root.Size = Vector3.new(1, 0.85, 1) * s
		crown(root, s)
		eyes(root, s, 2, 0.17, 0.1, 0.24, 0.38)
		mouth(root, s, 0.28, 0.05, -0.12, 0.44, false)
		feet(root, s, spec.color:Lerp(BLACK, 0.3))
	end,
	ghost = function(root, s, spec)
		root.Size = Vector3.new(0.9, 0.9, 0.9) * s
		root.Transparency = 0.15
		tail(root, s, spec.color, 0.2)
		eyes(root, s, 2, 0.16, 0.1, 0.24, 0.35)
		mouth(root, s, 0.18, 0.18, -0.15, 0.4, false)
	end,
	corked = function(root, s, spec)
		-- A wobbly goo bottle with a cork and a paper label.
		root.Size = Vector3.new(0.8, 1.1, 0.8) * s
		cork(root, s)
		newPart(root, Enum.PartType.Cylinder, Vector3.new(0.3, 0.84, 0.84) * s, root.CFrame * CFrame.new(0, -0.12 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(235, 225, 200), Enum.Material.Fabric)
		eyes(root, s, 2, 0.15, 0.18, 0.22, 0.34)
		mouth(root, s, 0.2, 0.05, 0.08, 0.4, false)
		feet(root, s, spec.color:Lerp(BLACK, 0.3))
	end,
	maw = function(root, s, spec)
		root.Size = Vector3.new(1.15, 0.9, 1) * s
		mouth(root, s, 0.7, 0.32, -0.12, 0.42, true)
		eyes(root, s, 2, 0.28, 0.32, 0.2, 0.3)
		horns(root, s, spec.color:Lerp(BLACK, 0.4))
		feet(root, s, spec.color:Lerp(BLACK, 0.35))
	end,
	prism = function(root, s, spec)
		local sphere = root:FindFirstChild("Shape")
		if sphere then
			sphere:Destroy()
		end
		root.Size = Vector3.new(0.7, 0.7, 0.7) * s
		root.Material = Enum.Material.Glass
		root.Transparency = 0.2
		local core = newPart(root, Enum.PartType.Ball, Vector3.one * 0.45 * s, root.CFrame, spec.color:Lerp(WHITE, 0.4), Enum.Material.Neon)
		core.Name = "Core"
		spikes(root, s, spec.color, 8, Enum.Material.Glass)
		eyes(root, s, 2, 0.14, 0.05, 0.22, 0.38)
	end,
	coinmunch = function(root, s, spec)
		root.Size = Vector3.new(1.1, 0.9, 1) * s
		root.Material = Enum.Material.Metal
		mouth(root, s, 0.55, 0.25, -0.1, 0.44, true)
		-- A coin in its mouth.
		newPart(root, Enum.PartType.Cylinder, Vector3.new(0.06, 0.3, 0.3) * s, root.CFrame * CFrame.new(0, -0.08 * s, -0.5 * s) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 225, 90), Enum.Material.Metal)
		eyes(root, s, 2, 0.22, 0.3, 0.22, 0.32)
		horns(root, s, Color3.fromRGB(255, 225, 90))
		feet(root, s, spec.color:Lerp(BLACK, 0.3))
	end,
	rift = function(root, s, spec)
		root.Size = Vector3.new(0.85, 0.85, 0.85) * s
		root.Material = Enum.Material.Neon
		rings(root, s, spec.color:Lerp(WHITE, 0.3))
		tail(root, s, spec.color, 0.3)
		eyes(root, s, 3, 0.18, 0.05, 0.18, 0.36)
	end,
}

-- Builds the monster for a Config.Gloops entry, centred at cf.
function MonsterModels.build(spec: Spec, cf: CFrame): BasePart
	local s = spec.size
	local root = Instance.new("Part")
	root.Name = "Body"
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Size = Vector3.one * s
	local mesh = Instance.new("SpecialMesh")
	mesh.Name = "Shape"
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = root
	root.CFrame = cf
	root.Color = spec.color
	root.Material = if spec.tier >= 4 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	local style = STYLES[spec.body or "blob"] or STYLES.blob
	style(root, s, spec)
	return root
end

return MonsterModels
