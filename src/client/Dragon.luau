--!native
-- The dragon: one skinned mesh with bones down its spine, a jaw and two arms, laid along any path.
-- blender/dragon.py makes the rig and packs mesh and texture into Baked/Dragon.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local UserInputService = game:GetService("UserInputService")
local Baked = script.Parent.Baked.Dragon
local Rig = require(Baked.rig)

local Dragon = {}
Dragon.__index = Dragon

local QUICKEST = 4.6 -- radians per second a link of the spine may turn
local SHARPEST = 0.44 -- radians between one link and the next
local OPEN = 0.77 -- how far the jaw hangs open in the model, in radians
local JAW, ARM_L, ARM_R = "jaw", "arm_l", "arm_r"

local function frameOf(row)
	local at = Vector3.new(row[1], row[2], row[3])
	local ahead, up = Vector3.new(row[4], row[5], row[6]).Unit, Vector3.new(row[7], row[8], row[9])
	local right = ahead:Cross(up).Unit
	return CFrame.fromMatrix(at, right, right:Cross(ahead), -ahead)
end

-- The pose it was modelled in, and how far each bone lies behind the skull. One unit is the model's width.
local rest, behind = {}, { 0 }
for i, row in Rig.spine do
	rest[i] = frameOf(row)
	if i > 1 then
		behind[i] = behind[i - 1] + (rest[i].Position - rest[i - 1].Position).Magnitude
	end
end
local BONES = #rest
local limbs = {} -- { name, on = spine bone, rest = place on that bone }
for i, limb in Rig.limbs do
	local cf = frameOf(limb.at)
	limbs[i] = { name = limb.name, on = limb.on, bind = cf, rest = rest[limb.on]:ToObjectSpace(cf) }
end
Dragon.LENGTH = behind[BONES]

local template, shape -- the mesh part, and its size in model units

local function unpack(name, parts)
	local text = {}
	for i = 1, parts do
		text[i] = require(Baked:FindFirstChild(name .. i))
	end
	local packed = EncodingService:Base64Decode(buffer.fromstring(table.concat(text)))
	return EncodingService:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
end

local function breathe(clock)
	if os.clock() - clock > 0.006 then
		task.wait()
		return os.clock()
	end
	return clock
end

local function buildMesh()
	local data, n = unpack("mesh", Rig.meshParts), Rig.verts
	local normalAt, uvAt, firstAt = n * 6, n * 12, n * 16
	local secondAt, weightAt, faceAt = n * 17, n * 18, n * 19
	local function vector(at)
		return Vector3.new(
			buffer.readi16(data, at) / 32000,
			buffer.readi16(data, at + 2) / 32000,
			buffer.readi16(data, at + 4) / 32000
		)
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for i = 0, n - 1 do
		local p = vector(i * 6)
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local centre = (lo + hi) / 2
	local mesh = AssetService:CreateEditableMesh()
	local bones = {}
	for i, cf in rest do
		bones[i - 1] = mesh:AddBone({ Name = "b" .. i, CFrame = cf - centre, Virtual = false })
	end
	for i, limb in limbs do
		bones[BONES + i - 1] =
			mesh:AddBone({ Name = limb.name, CFrame = limb.bind - centre, Virtual = false })
	end
	local verts, normals, uvs = {}, {}, {}
	local clock = os.clock()
	for i = 0, n - 1 do
		local v = mesh:AddVertex(vector(i * 6) - centre)
		verts[i], normals[i] = v, mesh:AddNormal(vector(normalAt + i * 6).Unit)
		uvs[i] = mesh:AddUV(
			Vector2.new(buffer.readu16(data, uvAt + i * 4), buffer.readu16(data, uvAt + i * 4 + 2)) / 65535
		)
		local w = buffer.readu8(data, weightAt + i) / 255
		mesh:SetVertexBones(
			v,
			{ bones[buffer.readu8(data, firstAt + i)], bones[buffer.readu8(data, secondAt + i)] }
		)
		mesh:SetVertexBoneWeights(v, { 1 - w, w })
		clock = breathe(clock)
	end
	for i = 0, Rig.triangles - 1 do
		local at = faceAt + i * 6
		local a, b, c = buffer.readu16(data, at), buffer.readu16(data, at + 2), buffer.readu16(data, at + 4)
		local face = mesh:AddTriangle(verts[a], verts[b], verts[c])
		mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
		mesh:SetFaceUVs(face, { uvs[a], uvs[b], uvs[c] })
		clock = breathe(clock)
	end
	local _, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Name = "Dragon"
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	pcall(function()
		(part :: any).DoubleSided = true -- the flames are single sheets
	end)
	for i in rest do
		local bone = Instance.new("Bone")
		bone.Name = "b" .. i
		bone.Parent = part
	end
	for _, limb in limbs do
		local bone = Instance.new("Bone")
		bone.Name = limb.name
		bone.Parent = part
	end
	shape = hi - lo
	return part
end

-- Unpacks the picture, and from it a map of what glows (the flames) and how glossy the scales are.
local function buildSkin()
	local data, full = unpack("texture", Rig.textureParts), Rig.texture
	-- Phones have less memory and smaller screens.
	local skip = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and 2 or 1
	local size, small = full // skip, full // 4
	local color, glow, rough =
		buffer.create(size * size * 4), buffer.create(small * small * 4), buffer.create(small * small * 4)
	local n = full // 4
	local clock = os.clock()
	local r, g, b = {}, {}, {}
	for by = 0, n - 1 do
		for bx = 0, n - 1 do
			local block = by * n + bx
			for e = 0, 1 do
				local c = buffer.readu16(data, (block + e * n * n) * 2)
				r[e * 3], g[e * 3], b[e * 3] =
					bit32.band(c, 31) * 255 / 31,
					bit32.band(bit32.rshift(c, 5), 63) * 255 / 63,
					bit32.rshift(c, 11) * 255 / 31
			end
			for k = 1, 2 do
				r[k] = r[0] + (r[3] - r[0]) * k / 3
				g[k] = g[0] + (g[3] - g[0]) * k / 3
				b[k] = b[0] + (b[3] - b[0]) * k / 3
			end
			local index = buffer.readu32(data, n * n * 4 + block * 4)
			for y = 0, 3, skip do
				for x = 0, 3, skip do
					local k = bit32.band(bit32.rshift(index, (y * 4 + x) * 2), 3)
					buffer.writeu32(
						color,
						(((by * 4 + y) // skip) * size + (bx * 4 + x) // skip) * 4,
						math.round(r[k]) + math.round(g[k]) * 256 + math.round(b[k]) * 65536 + 4278190080
					)
				end
			end
			-- Orange and yellow burn; deep red and the pale belly do not.
			local mr, mg, mb = (r[1] + r[2]) / 2, (g[1] + g[2]) / 2, (b[1] + b[2]) / 2
			local fire = math.clamp((mg - 60) / 130, 0, 1) * math.clamp((mr - mb - 110) / 90, 0, 1)
			buffer.writeu32(glow, block * 4, math.round(fire * 255) * 65793 + 4278190080)
			buffer.writeu32(rough, block * 4, math.round(95 + fire * 90) * 65793 + 4278190080)
		end
		clock = breathe(clock)
	end
	-- The scales are drawn in the picture; read as height they catch the light. Flames stay smooth. Half the size of
	-- the picture is plenty, and leaves image memory for the tables.
	local half = size // 2
	local normal = buffer.create(half * half * 4)
	local step = size // small
	local heights = table.create(half * half, 0)
	for y = 0, half - 1 do
		for x = 0, half - 1 do
			local sum = 0
			for dy = 0, 1 do
				for dx = 0, 1 do
					local c = buffer.readu32(color, ((y * 2 + dy) * size + x * 2 + dx) * 4)
					sum += bit32.band(c, 255) * 0.7 + bit32.band(bit32.rshift(c, 8), 255) * 0.3
				end
			end
			heights[y * half + x + 1] = sum / 1020
		end
		clock = breathe(clock)
	end
	local function height(x, y)
		return heights[y % half * half + x % half + 1]
	end
	for y = 0, half - 1 do
		for x = 0, half - 1 do
			local still = 1
				- bit32.band(buffer.readu32(glow, ((y * 2 // step) * small + x * 2 // step) * 4), 255)
					/ 255
			local nx = math.clamp((height(x - 1, y) - height(x + 1, y)) * 2.2 * still, -1, 1)
			local ny = math.clamp((height(x, y + 1) - height(x, y - 1)) * 2.2 * still, -1, 1)
			local l = 1 / math.sqrt(nx * nx + ny * ny + 1)
			buffer.writeu32(
				normal,
				(y * half + x) * 4,
				math.round((nx * l * 0.5 + 0.5) * 255)
					+ math.round((ny * l * 0.5 + 0.5) * 255) * 256
					+ math.round((l * 0.5 + 0.5) * 255) * 65536
					+ 4278190080
			)
		end
		clock = breathe(clock)
	end
	-- Coal: where the red scales meet, the dark lines smoulder.
	local function bright(x, y)
		local c = buffer.readu32(color, ((y * step) % size * size + (x * step) % size) * 4)
		return bit32.band(c, 255), bit32.band(bit32.rshift(c, 8), 255)
	end
	for y = 0, small - 1 do
		for x = 0, small - 1 do
			local red, green = bright(x, y)
			if green < 70 and red > 40 then
				local around = 0
				for _, o in { { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } } do
					around += bright(x + o[1], y + o[2]) / 4
				end
				local at = (y * small + x) * 4
				local ember = math.clamp((around - red - 8) / 40, 0, 1) * 0.8
				local fire = bit32.band(buffer.readu32(glow, at), 255)
				buffer.writeu32(glow, at, math.max(fire, math.round(ember * 255)) * 65793 + 4278190080)
			end
		end
		clock = breathe(clock)
	end
	local function image(width, pixels)
		local im = AssetService:CreateEditableImage({ Size = Vector2.new(width, width) })
		if not im then
			error("no image memory left")
		end
		im:WritePixelsBuffer(Vector2.zero, Vector2.new(width, width), pixels)
		return Content.fromObject(im)
	end
	local skin = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = image(size, color),
		NormalMap = image(half, normal),
		RoughnessMap = image(small, rough),
		EmissiveMask = image(small, glow),
	})
	return skin
end

-- Builds the mesh and its skin once. Yields; until it is done, or if it fails, `new` returns nil.
function Dragon.load()
	if template then
		return
	end
	local ok, part = pcall(buildMesh)
	if not ok then
		warn("[Dragon] mesh: " .. tostring(part))
		return
	end
	local painted, skin = pcall(buildSkin)
	if painted then
		skin.Parent = part
	else
		warn("[Dragon] skin: " .. tostring(skin))
		part.Color = Color3.fromRGB(176, 24, 20)
	end
	template = part
end

-- width: studs across in the modelled pose; the body is Dragon.LENGTH times that. opts: shadows, glow (0 none).
function Dragon.new(parent, width, opts)
	if not template then
		return nil
	end
	opts = opts or {}
	local part = template:Clone()
	part.Size = shape * width
	part.CastShadow = opts.shadows == true
	local skin = part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin.EmissiveStrength = opts.glow or 1
	end
	local self = setmetatable({
		part = part,
		width = width,
		jaw = OPEN,
		fold = 1, -- arms: 0 spread as modelled, 1 tucked back along the body
		curl = 0, -- 0 follows the path, 1 takes the modelled pose around the head
		up = Vector3.yAxis,
		sway = 1, -- how wide the body swims
		pace = 1, -- how fast
		bones = {},
	}, Dragon)
	for i = 1, BONES do
		self.bones[i] = part["b" .. i]
	end
	for _, limb in limbs do
		self.bones[limb.name] = part[limb.name]
	end
	part.Parent = parent
	return self
end

local function across(v, ahead)
	return v - ahead * v:Dot(ahead)
end

local function unit(v, other)
	return v.Magnitude > 1e-3 and v.Unit or other
end

-- Turns one direction towards another without ever passing through zero.
local function turned(from, to, k)
	local angle = from:Angle(to)
	if angle < 1e-3 then
		return to
	end
	local axis = unit(from:Cross(to), unit(from:Cross(Vector3.yAxis), Vector3.xAxis))
	return CFrame.fromAxisAngle(axis, angle * k):VectorToWorldSpace(from)
end

-- path(distanceBehindHead) -> position. dt: seconds since the last pose. aim: optional point the head turns to, by
-- weight 0..1. The body is heavy: it swims in a wave that runs from neck to tail, and nothing in it turns at once.
function Dragon:pose(path, dt, aim, weight)
	local width = self.width
	local first = not self.soft
	local function ease(rate)
		return first and 1 or 1 - math.exp(-dt * rate)
	end
	self.time = (self.time or 0) + dt * self.pace

	local at, want = {}, {}
	for i = 1, BONES do
		want[i] = path(behind[i] * width)
	end

	-- The head
	local ahead = unit(want[1] - want[3], Vector3.zAxis)
	if aim and weight and weight > 0 then
		ahead = turned(ahead, unit(aim - want[1], ahead), weight)
	end
	ahead = first and ahead or turned(self.ahead, ahead, ease(9)).Unit
	self.ahead = ahead
	local side = across(self.up, ahead)
	local last = self.back and across(self.back, ahead)
	local back = unit(side, Vector3.xAxis)
	if last and last.Magnitude > 1e-3 then
		-- Where the body runs straight up or down it keeps the side it had.
		back = turned(last.Unit, back, ease(5) * math.min(side.Magnitude * 1.5, 1)).Unit
	end
	back = unit(across(back, ahead), Vector3.xAxis)
	self.back = back
	local head = CFrame.lookAt(want[1], want[1] + ahead, back)

	-- The modelled coils. They turn and drift after the head, so it can look around above them.
	if self.curl > 0 then
		local place = CFrame.lookAt(want[1], want[1] + unit(across(ahead, self.up), ahead), self.up)
		local home = self.home
		home = home
				and CFrame.new(home.Position:Lerp(place.Position, ease(self.hold and 1.2 or 7))) * home.Rotation:Lerp(
					place.Rotation,
					ease(2)
				)
			or place
		self.home = home
		for i = 2, BONES do
			want[i] = want[i]:Lerp(home * (rest[1]:PointToObjectSpace(rest[i].Position) * width), self.curl)
		end
	else
		self.home = nil
	end

	-- The wave: sideways and, a quarter beat later, up and down; still at the neck, widest towards the tail.
	local shaped = { want[1] }
	for i = 2, BONES do
		local k = (i - 1) / (BONES - 1)
		local along = unit(want[i - 1] - want[math.min(i + 1, BONES)], ahead)
		local lift = unit(across(self.up, along), back)
		local swing = self.sway * width * (0.008 + 0.04 * k) * math.min((i - 1) / 5, 1)
		local phase = k * 11 - self.time * 2.6
		shaped[i] = want[i]
			+ along:Cross(lift) * math.sin(phase) * swing
			+ lift * math.sin(phase * 0.8 + 1.4) * swing * 0.7
	end
	-- Round off what is left of any corner
	for _ = 1, 3 do
		local before = shaped[1]
		for i = 2, BONES - 1 do
			local here = shaped[i]
			shaped[i] = (before + here * 2 + shaped[i + 1]) / 4
			before = here
		end
	end

	-- Each link follows a little later than the one before it, and keeps its length.
	local soft = self.soft or {}
	self.soft = soft
	local links = self.links or {}
	self.links = links
	at[1] = want[1]
	local pull = -ahead
	for i = 2, BONES do
		local k = (i - 1) / (BONES - 1)
		soft[i] = first and shaped[i] or soft[i]:Lerp(shaped[i], ease(26 - 14 * k))
		local step = unit(soft[i] - at[i - 1], pull)
		-- Nothing whips round: every link swings with weight, up to a top speed, and bends only so far from the last.
		local was = links[i]
		if was then
			local swing = was:Angle(step)
			if swing > 1e-3 then
				step = turned(was, step, math.min(ease(20 - 8 * k), QUICKEST * dt / swing)).Unit
			end
		end
		local bend = pull:Angle(step)
		if bend > SHARPEST then
			step = turned(pull, step, SHARPEST / bend).Unit
			-- Straightening a bend is no excuse to whip either.
			local swing = was and was:Angle(step) or 0
			if swing > QUICKEST * dt then
				step = turned(was, step, QUICKEST * dt / swing).Unit
			end
		end
		links[i] = step
		at[i] = at[i - 1] + step * (behind[i] - behind[i - 1]) * width
		pull = step
	end

	local middle = Vector3.zero
	for i = 1, BONES do
		middle += at[i]
	end
	self.part.CFrame = CFrame.new(middle / BONES)
	local shift = -middle / BONES

	local frames = { head }
	for i = 2, BONES do
		local dir = unit(at[i - 1] - at[math.min(i + 1, BONES)], ahead)
		local carried = unit(across(back, dir), back)
		local level = across(self.up, dir)
		if self.curl > 0 and self.home then
			local model = self.home:VectorToWorldSpace(rest[1]:VectorToObjectSpace(rest[i].UpVector))
			level = level:Lerp(across(model, dir), self.curl)
		end
		local mixed = level.Magnitude > 0.05
				and turned(carried, level.Unit, math.min(level.Magnitude, 1) * (0.14 + 0.2 * self.curl))
			or carried
		back = unit(across(mixed, dir), carried)
		frames[i] = CFrame.lookAt(at[i], at[i] + dir, back)
	end
	for i, cf in frames do
		self.bones[i].CFrame = cf + shift
	end

	-- Jaw and claws have weight too
	self.jawNow = first and self.jaw or self.jawNow + (self.jaw - self.jawNow) * ease(14)
	self.foldNow = first and self.fold or self.foldNow + (self.fold - self.foldNow) * ease(5)
	local paddle = math.sin(self.time * 1.7) * 0.12
	local a, b = self.foldNow, self.foldNow * 0.75
	local turn = {
		[JAW] = CFrame.Angles(OPEN - self.jawNow, 0, 0),
		[ARM_L] = CFrame.Angles(0, -a - paddle, -b - paddle * 0.5),
		[ARM_R] = CFrame.Angles(0, a - paddle, b - paddle * 0.5),
	}
	for _, limb in limbs do
		local r = limb.rest
		self.bones[limb.name].CFrame = (frames[limb.on] * (r.Rotation + r.Position * width) * turn[limb.name])
			+ shift
	end
	self.frame = head
end

-- The guardian of a table: it winds along the rim, under the players' arms at the sides and up over each corner.
function Dragon.guardian(parent)
	local d = Dragon.new(parent, 6.4, { glow = 0.6 })
	if d then
		d.jaw, d.pace, d.sway = 0.3, 0.6, 0.5 -- calm, and close to the rim
	end
	return d
end

-- Place on that path, in studs from the table's centre at felt height.
function Dragon.rim(t, back)
	local a = t * 0.24 - back / 8.2
	local c, s = math.cos(a), math.sin(a)
	local r = 7.45 / (c ^ 4 + s ^ 4) ^ 0.25
	local corner = math.sin(2 * a) ^ 2
	return Vector3.new(c * r, -1.35 + 2.1 * corner, s * r)
end

-- Studs between a bone of the spine and the next.
function Dragon:gap(i)
	return i < BONES and (behind[i + 1] - behind[i]) * self.width or 0
end

-- Where breath leaves the mouth, looking out along -Z.
function Dragon:mouth()
	return self.frame * CFrame.new(0, -0.035 * self.width, -0.07 * self.width) * CFrame.Angles(-0.28, 0, 0)
end

function Dragon:destroy()
	self.part:Destroy()
end

return Dragon
