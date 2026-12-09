-- Weapon models (built from parts, no free models) and hit detection.
-- The server decides every hit: the client only sends where it aimed.

local Config = require(game.ReplicatedStorage.Shared.Config)

local Weapons = {}

type Shape = { size: Vector3, offset: CFrame, color: Color3, material: Enum.Material?, name: string? }

local WOOD = Color3.fromRGB(140, 95, 55)
local STEEL = Color3.fromRGB(190, 195, 205)
local GUNMETAL = Color3.fromRGB(45, 47, 52)
local BLACK = Color3.fromRGB(25, 25, 28)

-- Each model points along the handle's -Z (the way the hand faces).
local MODELS: { [string]: { handle: Shape, parts: { Shape }, grip: CFrame } } = {
	Bat = {
		handle = { size = Vector3.new(0.35, 0.35, 1.4), offset = CFrame.identity, color = WOOD, material = Enum.Material.Wood },
		parts = { { size = Vector3.new(0.6, 0.6, 3), offset = CFrame.new(0, 0, -2.1), color = WOOD, material = Enum.Material.Wood } },
		grip = CFrame.new(0, 0, 0.3),
	},
	Knife = {
		handle = { size = Vector3.new(0.3, 0.4, 0.8), offset = CFrame.identity, color = BLACK },
		parts = { { size = Vector3.new(0.1, 0.35, 1.4), offset = CFrame.new(0, 0.05, -1.1), color = STEEL, material = Enum.Material.Metal } },
		grip = CFrame.identity,
	},
	Pistol = {
		handle = { size = Vector3.new(0.3, 0.8, 0.4), offset = CFrame.identity, color = BLACK },
		parts = { { size = Vector3.new(0.35, 0.4, 1.3), offset = CFrame.new(0, 0.5, -0.35), color = GUNMETAL, material = Enum.Material.Metal } },
		grip = CFrame.identity,
	},
	SMG = {
		handle = { size = Vector3.new(0.3, 0.8, 0.4), offset = CFrame.identity, color = BLACK },
		parts = {
			{ size = Vector3.new(0.4, 0.5, 1.8), offset = CFrame.new(0, 0.5, -0.5), color = GUNMETAL, material = Enum.Material.Metal },
			{ size = Vector3.new(0.25, 0.9, 0.35), offset = CFrame.new(0, -0.1, -0.95), color = BLACK },
		},
		grip = CFrame.identity,
	},
	AssaultRifle = {
		handle = { size = Vector3.new(0.3, 0.8, 0.4), offset = CFrame.identity, color = BLACK },
		parts = {
			{ size = Vector3.new(0.4, 0.5, 2.6), offset = CFrame.new(0, 0.5, -0.8), color = GUNMETAL, material = Enum.Material.Metal },
			{ size = Vector3.new(0.35, 0.6, 0.9), offset = CFrame.new(0, 0.4, 1.1), color = Color3.fromRGB(90, 70, 50) },
			{ size = Vector3.new(0.25, 1.0, 0.4), offset = CFrame.new(0, -0.2, -1.05), color = BLACK },
			{ size = Vector3.new(0.15, 0.15, 0.8), offset = CFrame.new(0, 0.6, -2.5), color = BLACK },
		},
		grip = CFrame.identity,
	},
	Chainsaw = {
		handle = { size = Vector3.new(0.4, 0.5, 0.6), offset = CFrame.identity, color = BLACK },
		parts = {
			{ size = Vector3.new(0.9, 1.0, 1.4), offset = CFrame.new(0, 0.2, -0.7), color = Color3.fromRGB(240, 120, 30) },
			{ size = Vector3.new(0.15, 0.6, 3), offset = CFrame.new(0, 0.1, -2.8), color = STEEL, material = Enum.Material.Metal },
		},
		grip = CFrame.identity,
	},
	RPG = {
		handle = { size = Vector3.new(0.3, 0.8, 0.4), offset = CFrame.identity, color = BLACK },
		parts = {
			{ size = Vector3.new(0.6, 0.6, 4), offset = CFrame.new(0, 0.6, -0.6), color = Color3.fromRGB(70, 95, 55) },
			{ size = Vector3.new(0.8, 0.8, 0.8), offset = CFrame.new(0, 0.6, -2.95), color = Color3.fromRGB(110, 40, 30) },
		},
		grip = CFrame.new(0, 0, 0.4),
	},
}

local function shapePart(shape: Shape, name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = shape.size
	p.Color = shape.color
	p.Material = shape.material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

function Weapons.def(id: string)
	return Config.Weapons[Config.WeaponIndex[id] or 1]
end

-- A Tool the character holds during a shift.
function Weapons.buildTool(id: string): Tool
	local def = Weapons.def(id)
	local tool = Instance.new("Tool")
	tool.Name = def.name
	tool.ToolTip = def.desc
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", def.id)
	local model = MODELS[def.id]
	if not model then
		tool.RequiresHandle = false -- fists
		return tool
	end
	local handle = shapePart(model.handle, "Handle")
	handle.CFrame = CFrame.identity
	handle.Parent = tool
	local frontZ = -model.handle.size.Z / 2
	for i, shape in model.parts do
		local p = shapePart(shape, "Part" .. i)
		p.CFrame = shape.offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		p.Parent = tool
		frontZ = math.min(frontZ, shape.offset.Z - shape.size.Z / 2)
	end
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, if def.kind == "melee" then 0 else 0.5, frontZ)
	muzzle.Parent = handle
	tool.Grip = model.grip
	return tool
end

export type Target = { position: Vector3, radius: number }

-- Starter Pack exclusive "Goo Glow" skin: glowing goo green with a slow drip.
function Weapons.applyGooSkin(tool: Tool)
	local goo = Color3.fromRGB(110, 255, 90)
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") then
			part.Color = part.Color:Lerp(goo, 0.75)
			part.Material = Enum.Material.Neon
			part.Transparency = 0.1
		end
	end
	local handle = tool:FindFirstChild("Handle")
	if handle then
		local drip = Instance.new("ParticleEmitter")
		drip.Color = ColorSequence.new(goo)
		drip.LightEmission = 0.8
		drip.Size = NumberSequence.new(0.18, 0)
		drip.Lifetime = NumberRange.new(0.5, 0.9)
		drip.Rate = 6
		drip.Speed = NumberRange.new(0.5, 1)
		drip.Acceleration = Vector3.new(0, -12, 0)
		drip.Parent = handle
	end
	tool:SetAttribute("Skin", "GooGlow")
end

-- Works out which targets an attack hits.
-- Returns a list of { index, damage } and the impact point for effects.
function Weapons.resolve(
	id: string,
	origin: Vector3,
	aim: Vector3,
	targets: { Target },
	ignore: { Instance }
): ({ { index: number, damage: number } }, Vector3)
	local def = Weapons.def(id)
	local hits = {}
	local toAim = aim - origin
	if toAim.Magnitude < 0.01 then
		return hits, origin
	end
	local dir = toAim.Unit

	if def.kind == "melee" then
		local flatDir = Vector3.new(dir.X, 0, dir.Z)
		flatDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.zAxis
		local best, bestDist = nil, math.huge
		for i, t in targets do
			local offset = t.position - origin
			local flat = Vector3.new(offset.X, 0, offset.Z)
			local dist = flat.Magnitude
			if dist <= def.range + t.radius and (dist < t.radius + 1 or flat.Unit:Dot(flatDir) >= Config.MELEE_CONE_DOT) then
				if def.id == "Chainsaw" then
					table.insert(hits, { index = i, damage = def.damage })
				elseif dist < bestDist then
					best, bestDist = i, dist
				end
			end
		end
		if best then
			table.insert(hits, { index = best, damage = def.damage })
		end
		return hits, origin + flatDir * def.range
	end

	-- Guns and rockets travel along the aim line until they hit a wall or a monster.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local wall = workspace:Raycast(origin, dir * def.range, params)
	local maxDist = if wall then (wall.Position - origin).Magnitude else def.range

	local best, bestAlong = nil, math.huge
	for i, t in targets do
		local offset = t.position - origin
		local along = offset:Dot(dir)
		if along > 0 and along <= maxDist + t.radius then
			local miss = (offset - dir * along).Magnitude
			if miss <= t.radius + Config.AIM_ASSIST_STUDS and along < bestAlong then
				best, bestAlong = i, along
			end
		end
	end
	local impact = if best then origin + dir * bestAlong else origin + dir * maxDist

	if def.kind == "gun" then
		if best then
			table.insert(hits, { index = best, damage = def.damage })
		end
	else -- explosive: splash with falloff
		local splash = def.splash or 10
		for i, t in targets do
			local dist = (t.position - impact).Magnitude
			if dist <= splash + t.radius then
				local falloff = math.clamp(1 - dist / (splash + t.radius), 0.4, 1)
				table.insert(hits, { index = i, damage = math.floor(def.damage * falloff) })
			end
		end
	end
	return hits, impact
end

return Weapons
