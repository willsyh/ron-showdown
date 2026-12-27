-- A dragon made of the Blender meshes, laid along any path: skull, hinged jaw, body segments and wings.
local MeshLibrary = require("./MeshLibrary")
local Materials = require("./Materials")

local Dragon = {}
Dragon.__index = Dragon

local JAW = CFrame.new(0, -0.45, -0.5) -- hinge, in model units

-- Girth along a heavy body, by share of its length: thick neck, deep chest, strong hips, long tail
local GIRTH = {
	{ 0, 1.12 },
	{ 0.08, 1.25 },
	{ 0.15, 1.6 },
	{ 0.21, 2.3 },
	{ 0.3, 2.4 },
	{ 0.38, 2.05 },
	{ 0.46, 2.0 },
	{ 0.56, 1.4 },
	{ 0.7, 0.9 },
	{ 0.86, 0.5 },
	{ 1, 0.16 },
}
local CHEST, HIP = 0.24, 0.46

local function girth(k)
	for i = 2, #GIRTH do
		local a, b = GIRTH[i - 1], GIRTH[i]
		if k <= b[1] then
			return a[2] + (b[2] - a[2]) * (k - a[1]) / (b[1] - a[1])
		end
	end
	return GIRTH[#GIRTH][2]
end
local FLESH = Color3.fromRGB(112, 22, 28)
local BONE = Color3.fromRGB(236, 224, 198)

-- scale: studs per model unit. opts: heavy (full body with wings and legs), shadows, eyes (colour). Returns nil when the meshes are unavailable.
function Dragon.new(parent, scale, color, gold, segments, opts)
	opts = opts or {}
	local self =
		setmetatable({ parts = {}, scale = scale, jaw = 0, flap = 0, reach = 0, up = Vector3.yAxis }, Dragon)
	-- Distance of each segment behind the head; they shrink towards the tail and so does the gap.
	local behind = { [0] = 0 }
	self.behind = behind
	local function add(name, tint, material, index, size, hinge, finish)
		local p, offset = MeshLibrary.get(name, scale * size)
		if not p then
			return nil
		end
		p.Color, p.Material = tint, material
		p.Reflectance = material == Enum.Material.Metal and 0.2 or 0
		p.CastShadow = opts.shadows == true
		if finish then
			Materials.apply(p, finish, tint)
		end
		p.Parent = parent
		table.insert(self.parts, { part = p, offset = offset, index = index, hinge = hinge })
		return p
	end
	local hide, metal, plain = Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.SmoothPlastic
	self.head = add("dragon_head", color, hide, 0, 1, nil, "scales")
	if not self.head then
		return nil
	end
	add("dragon_jaw", color, hide, 0, 1, "jaw", "scales")
	add("dragon_gold", gold, metal, 0, 1, nil, "metal")
	add("dragon_maw", FLESH, plain, 0, 1)
	add("dragon_tongue", FLESH, plain, 0, 1, "jaw")
	add("dragon_teeth", BONE, plain, 0, 1)
	add("dragon_fangs", BONE, plain, 0, 1, "jaw")
	self.eyes = add("dragon_eyes", opts.eyes or Color3.fromRGB(255, 176, 40), Enum.Material.Neon, 0, 1)
	for i = 1, segments do
		local k = i / segments
		-- The slim body is the ornament that lies around a table.
		local size = opts.heavy and girth(k)
			or math.max(0.12, (1 - k) ^ 0.7) * (0.8 + 0.34 * math.sin(math.min(1, k * 3.4) * math.pi / 2))
		local long = math.min(size, 1.25) -- wide segments stay short so the body still bends smoothly
		behind[i] = (i == 1 and 1.4 or behind[i - 1] + 0.75 * (self.long or long)) + 0.75 * long
		self.long = long
		for _, e in { { "dragon_segment", color, hide, "scales" }, { "dragon_fin", gold, metal, "metal" } } do
			local p = add(e[1], e[2], e[3], i, size, nil, e[4])
			if p then
				local squash = Vector3.new(1, 1, long / size)
				p.Size *= squash
				local last = self.parts[#self.parts]
				last.offset = CFrame.new(last.offset.Position * squash)
			end
		end
	end
	if opts.heavy then
		local skin = color:Lerp(Color3.new(0, 0, 0), 0.25)
		local chest, hip = math.round(CHEST * segments), math.round(HIP * segments)
		for _, side in { "l", "r" } do
			add("dragon_wing_" .. side, skin, plain, chest, 1.5, "wing_" .. side, "hide")
			add("dragon_bone_" .. side, color, hide, chest, 1.5, "wing_" .. side, "scales")
			for _, limb in { { chest - 1, 1.3, "arm_" }, { hip, 1.45, "leg_" } } do
				add("dragon_arm_" .. side, color, hide, limb[1], limb[2], limb[3] .. side, "scales")
				add("dragon_claw_" .. side, BONE, plain, limb[1], limb[2], limb[3] .. side)
			end
		end
	end
	return self
end

-- path(distanceBehindHead) -> position. aim: optional point the head turns to, by weight 0..1.
function Dragon:pose(path, aim, weight)
	local step = 1.5 * self.scale
	local parts, frames = {}, {}
	local cache = {}
	local function frame(i)
		if not cache[i] then
			local back = self.behind[i] * self.scale
			local p, ahead = path(back), path(back - step * 0.5)
			local d = ahead - p
			-- The models face +Z, lookAt faces -Z, hence the half turn.
			local cf = d.Magnitude > 1e-4 and CFrame.lookAt(p, ahead) * CFrame.Angles(0, math.pi, 0)
				or CFrame.new(p)
			if aim and weight > 0 and i <= 3 then
				local look = CFrame.lookAt(p, aim) * CFrame.Angles(0, math.pi, 0)
				cf = CFrame.new(p) * cf.Rotation:Lerp(look.Rotation, weight * (1 - i / 4))
			end
			cache[i] = cf
		end
		return cache[i]
	end
	local s = self.scale
	local hinges = {
		jaw = CFrame.new(JAW.Position * s) * CFrame.Angles(self.jaw, 0, 0),
		wing_l = CFrame.new(1.5 * s, 1.3 * s, 0) * CFrame.Angles(0, 0, self.flap),
		wing_r = CFrame.new(-1.5 * s, 1.3 * s, 0) * CFrame.Angles(0, 0, -self.flap),
		arm_l = CFrame.new(1.6 * s, -0.6 * s, 0) * CFrame.Angles(self.reach, 0, 0.15),
		arm_r = CFrame.new(-1.6 * s, -0.6 * s, 0) * CFrame.Angles(self.reach, 0, -0.15),
		leg_l = CFrame.new(1.4 * s, -0.5 * s, 0) * CFrame.Angles(0.5, 0, 0.1),
		leg_r = CFrame.new(-1.4 * s, -0.5 * s, 0) * CFrame.Angles(0.5, 0, -0.1),
	}
	for i, e in self.parts do
		parts[i] = e.part
		local cf = frame(e.index)
		frames[i] = (e.hinge and cf * hinges[e.hinge] or cf) * e.offset
	end
	self.frame = frame(0)
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- The guardian of a table: it winds along the rim, under the players' arms at the sides and up over each corner.
function Dragon.guardian(parent, felt, trim)
	return Dragon.new(parent, 0.46, felt:Lerp(Color3.new(1, 0.1, 0.1), 0.35), trim, 19)
end

-- Place on that path, in studs from the table's centre at felt height.
function Dragon.rim(t, back)
	local a = t * 0.32 - back / 8.2
	local c, s = math.cos(a), math.sin(a)
	local r = 7.45 / (c ^ 4 + s ^ 4) ^ 0.25
	local corner = math.sin(2 * a) ^ 2
	return Vector3.new(c * r, -1.35 + 2.1 * corner, s * r)
end

-- Where breath leaves the mouth, looking out along -Z.
function Dragon:mouth()
	return self.frame * CFrame.new(0, -0.3 * self.scale, 1.6 * self.scale) * CFrame.Angles(0.18, math.pi, 0)
end

function Dragon:destroy()
	for _, e in self.parts do
		e.part:Destroy()
	end
end

return Dragon
