--!native
-- Paints physically based textures in code: felt with gold inlay, lacquered wood, veined stone, gold
-- and ivory. Nothing is uploaded. Until a texture is ready, or if a game does not allow the image
-- APIs, parts simply keep their built-in material.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local Materials = {}
local cache = {} -- [key] = SurfaceAppearance, false when it failed, or a list of parts waiting for it
local queue = {}
local running = false

local noise, floor, abs, clamp, sqrt = math.noise, math.floor, math.abs, math.clamp, math.sqrt

-- Noise that repeats every `period` cells, so textures tile without a seam.
local function wrap(u, v, period, seed)
	local a, b = u * math.pi * 2, v * math.pi * 2
	local r = period / (math.pi * 2)
	return noise(math.cos(a) * r + seed, math.sin(a) * r + math.cos(b) * r, math.sin(b) * r + seed * 0.7)
end

local function grain(x, y)
	local n = bit32.bxor(x * 374761393, y * 668265263) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 13)) * 1103 % 4294967296
	return bit32.band(bit32.bxor(n, bit32.rshift(n, 16)), 255) / 255
end

local function smooth(a, b, x)
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Each painter returns r, g, b (0..1), height, roughness, metalness and, if not solid, opacity for a texel.
local painters = {}

-- c1 cloth, c2 inlay cloth, c3 gold
function painters.felt(p, x, y, size)
	local u, v = x / size, y / size
	local cx, cy = abs(u - 0.5) * 2, abs(v - 0.5) * 2 -- 0 centre, 1 edge
	local d = math.max(cx, cy)
	local fibre = grain(x, y) * 0.6 + grain(x // 2, y // 3 + 91) * 0.4
	local cloud = noise(u * 9, v * 9, 3.3) * 0.5 + noise(u * 31, v * 31, 8.1) * 0.3
	-- Rounded inlay, darker, with a soft edge
	local k = 5
	local round = ((cx / 0.7) ^ (k * 2) + (cy / 0.7) ^ (k * 2)) ^ (1 / (k * 2))
	local inside = 1 - smooth(0.985, 1.0, round)
	local shade = 0.86 + fibre * 0.2 + cloud * 0.14
	shade *= 1 - smooth(0.82, 1, d) * 0.3
	local c1, c2, gold = p.c1, p.c2, p.c3
	local r = (c1.R + (c2.R - c1.R) * inside) * shade
	local g = (c1.G + (c2.G - c1.G) * inside) * shade
	local b = (c1.B + (c2.B - c1.B) * inside) * shade
	-- Gold thread: a double line around the inlay, then a key pattern outside it
	local thread = 0
	if abs(round - 1.0) < 0.007 or abs(round - 1.035) < 0.0035 then
		thread = 1
	end
	local a, e = cx, cy
	if cy > cx then
		a, e = cy, cx
	end
	-- a: distance out, e: distance along the side. Meander between 0.755 and 0.825.
	if a > 0.752 and a < 0.828 and e < 0.6 then
		local cell = 0.08
		local s = (e % cell) / cell
		local t = (a - 0.752) / 0.076
		local w = 0.1
		local line = t < w
			or t > 1 - w
			or (s < w and t < 0.8)
			or (t > 0.7 and t < 0.8 and s < 0.72)
			or (s > 0.62 and s < 0.72 and t > 0.32 and t < 0.8)
			or (t > 0.32 and t < 0.42 and s > 0.32 and s < 0.72)
		if line then
			thread = 1
		end
	end
	-- Corner medallions
	local mx, my = cx - 0.79, cy - 0.79
	local m = sqrt(mx * mx + my * my)
	if m < 0.085 then
		local ang = math.atan2(my, mx)
		local petal = 0.05 + 0.02 * math.cos(ang * 8)
		if abs(m - 0.078) < 0.004 or abs(m - petal) < 0.004 or m < 0.014 then
			thread = 1
		end
	end
	if thread > 0 then
		local stitch = 0.78 + 0.3 * (((x + y) % 5) / 4) * fibre + 0.1
		return gold.R * stitch, gold.G * stitch, gold.B * stitch, 0.8 + 0.2 * (((x + y) % 5) / 4), 0.42, 0.75
	end
	return r, g, b, fibre * 0.5 + cloud * 0.2, 0.92, 0
end

-- c1 wood; grain runs along u
function painters.wood(p, x, y, size)
	local u, v = x / size, y / size
	local warp = wrap(u, v, 2.2, 1.7) * 0.16
	local ring = abs(((v + warp) * 7) % 1 - 0.5) * 2
	local fine = wrap(u, v * 1, 6, 9.2) * 0.4 + (grain(x // 14, y) - 0.5) * 0.35
	local pore = grain(x // 9 + 7, y) > 0.93 and 1 or 0
	local t = clamp(ring * 0.75 + fine * 0.5 + 0.12, 0, 1)
	local k = 0.62 + t * 0.85 - pore * 0.28
	local c = p.c1
	return c.R * k * 1.12, c.G * k, c.B * k * 0.92, 0.5 - pore * 0.25, 0.2 + pore * 0.25 + ring * 0.06, 0
end

-- c1 stone, c3 vein
function painters.marble(p, x, y, size)
	local u, v = x / size, y / size
	local w = wrap(u, v, 2.5, 4.4) * 1.1 + wrap(u, v, 7, 2.9) * 0.4
	local vein = 1 - smooth(0, 0.055, abs(w))
	local hair = 1 - smooth(0, 0.03, abs(wrap(u, v, 5, 12.5) + 0.12))
	local cloud = 0.8 + wrap(u, v, 3, 6.6) * 0.7
	local c, g = p.c1, p.c3
	local t = clamp(vein * 0.9 + hair * 0.35, 0, 1)
	return c.R * cloud * (1 - t) + g.R * t,
		c.G * cloud * (1 - t) + g.G * t,
		c.B * cloud * (1 - t) + g.B * t,
		0.5 + t * 0.15,
		0.1 + t * 0.14,
		t * 0.8
end

-- c1 metal, lightly brushed
function painters.metal(p, x, y, size)
	local brush = grain(x // 24, y) * 0.6 + grain(x // 5, y) * 0.4
	local wear = wrap(x / size, y / size, 5, 3.1)
	local k = 0.94 + brush * 0.1 + wear * 0.08
	local c = p.c1
	return c.R * k, c.G * k, c.B * k, 0.5 + brush * 0.05, clamp(0.2 + brush * 0.12 + wear * 0.12, 0.08, 1), 1
end

-- c1 ivory or resin: faint growth lines under a polished surface
function painters.ivory(p, x, y, size)
	local u, v = x / size, y / size
	local line = math.sin((u * 26 + wrap(u, v, 2, 5.5) * 2.4) * math.pi * 2) * 0.5 + 0.5
	local k = 0.86 + line * 0.02 + wrap(u, v, 4, 2.2) * 0.045
	local c = p.c1
	return c.R * k, c.G * k * 0.998, c.B * k * 0.985, 0.5, 0.17 + line * 0.03, 0
end

-- c1 hide: rows of overlapping, keeled scales with dark gaps and polished crowns
function painters.scales(p, x, y, size)
	local r = size / 8
	local row = math.ceil((y + r) / (r / 2))
	local rise, edge, id, keel = 0, 1, 0.5, 0
	for j = row, row - 5, -1 do
		local dy = y - j * r / 2
		local shifted = x + (j % 2) * r
		local dx = shifted % (2 * r) - r
		local d = sqrt(dx * dx + dy * dy * 0.8) / r
		if d <= 1 then
			edge = smooth(0.8, 0.98, d)
			rise = (1 - d * d) * 0.45 + smooth(-1, 0.6, dy / r) * 0.55
			keel = (1 - smooth(0, 0.1, abs(dx) / r)) * (1 - d)
			id = grain(floor(shifted / (2 * r)) % 4 * 37 + 5, j % 16 * 53 + 11)
			break
		end
	end
	local k = (0.5 + rise * 0.62 + (id - 0.5) * 0.3 + keel * 0.3) * (1 - edge * 0.72)
	local c = p.c1
	local warm = keel * 0.1 + rise * 0.05
	return c.R * k + warm * (1 - edge),
		c.G * k + warm * 0.45 * (1 - edge),
		c.B * k,
		(rise * 5 + keel * 1.5) * (1 - edge),
		0.28 + edge * 0.5 + (1 - rise) * 0.16,
		0.15 * (1 - edge)
end

-- c1 wing skin: thin leather with branching veins
function painters.hide(p, x, y, size)
	local u, v = x / size, y / size
	local vein = 1 - smooth(0, 0.07, abs(wrap(u, v, 4, 6.1)))
	local fine = 1 - smooth(0, 0.05, abs(wrap(u, v, 11, 2.7)))
	local k = 0.78 + wrap(u, v, 3, 9.4) * 0.5 + grain(x // 2, y // 2) * 0.1
	local c = p.c1
	return c.R * k * (1 + vein * 0.7),
		c.G * k * (1 - vein * 0.3),
		c.B * k * (1 - vein * 0.3),
		vein * 1.6 + fine * 0.6,
		0.5,
		0
end

-- Room surfaces. Most are painted in greys and tinted where they are used, so one painting serves many parts.

-- Greek key running along `e` inside a band where t goes 0..1 across it.
local function meander(e, t, cell)
	local s, w = (e % cell) / cell, 0.12
	return t > 0
		and t < 1
		and (
			t < w
			or t > 1 - w
			or (s < w and t < 0.8)
			or (t > 0.68 and t < 0.8 and s < 0.72)
			or (s > 0.6 and s < 0.72 and t > 0.32 and t < 0.8)
			or (t > 0.32 and t < 0.44 and s > 0.32 and s < 0.72)
		)
end

local function gold(on, x, y)
	if not on then
		return 1, 1, 1, 0, 0.9, 0, 0
	end
	local k = 0.8 + 0.2 * (((x + y) % 5) / 4)
	return k, k, k, 1, 0.38, 0.8, 1
end

-- Chevron parquet: 4 columns, 8 boards to a column
function painters.parquet(_, x, y, size)
	local u, v = x / size * 4, y / size * 8
	local column = floor(u)
	local a = u - column
	local along = column % 2 == 0 and a or 1 - a
	local w = v + along * 2
	local board = floor(w) % 8
	local b = w - floor(w)
	local id = grain(column * 31 + 7, board * 57 + 3)
	local id2 = grain(column * 13 + 91, board * 29 + 17)
	local ring = noise(along * 1.3 + id * 40, b * 5 + id2 * 30, id * 9)
	local fine = noise(along * 5 + id * 17, b * 46, id2 * 20)
	local pore = grain(floor(along * size / 40), floor(b * size / 8)) > 0.9 and 1 or 0
	local k = 0.66 + id * 0.22 + ring * 0.24 + fine * 0.14 - pore * 0.05
	local edge = math.min(math.min(b, 1 - b) * size / 8, math.min(a, 1 - a) * size / 4)
	local gap = 1 - smooth(0.5, 3, edge)
	k *= 1 - gap * 0.62
	return k,
		k * (0.95 + id2 * 0.05),
		k * (0.88 + id2 * 0.08),
		(1 - gap) * 0.8 + fine * 0.05,
		0.24 + pore * 0.12 + fine * 0.08 + gap * 0.4,
		0
end

-- Deep pile
function painters.carpet(_, x, y, size)
	local u, v = x / size, y / size
	local tuft = grain(x // 2, y // 2) * 0.55 + grain(x // 5, y // 4) * 0.45
	local k = 0.72 + tuft * 0.3 + wrap(u, v, 4, 3.7) * 0.14 + wrap(u, v, 13, 1.1) * 0.08
	return k, k, k, tuft, 0.97, 0
end

-- Gold work for a square rug: borders, key band, corner flowers and a lattice of buds
function painters.rug(_, x, y, size)
	local cx, cy = abs(x / size - 0.5) * 2, abs(y / size - 0.5) * 2
	local d, e = math.max(cx, cy), math.min(cx, cy)
	local on = abs(d - 0.95) < 0.006 or abs(d - 0.925) < 0.003 or abs(d - 0.745) < 0.005
	if not on and e < 0.735 then
		on = meander(e, (d - 0.79) / 0.1, 0.105)
	end
	local mx, my = cx - 0.84, cy - 0.84
	local m = sqrt(mx * mx + my * my)
	if m < 0.08 then
		local petal = 0.046 + 0.022 * math.cos(math.atan2(my, mx) * 8)
		on = abs(m - 0.074) < 0.004 or abs(m - petal) < 0.0045 or m < 0.012
	end
	if d < 0.72 then
		local gx, gy = (cx / 0.12) % 1 - 0.5, (cy / 0.12) % 1 - 0.5
		local r = sqrt(gx * gx + gy * gy)
		on = abs(abs(gx) + abs(gy) - 0.5) < 0.022 or r < 0.045 + 0.06 * abs(math.cos(math.atan2(gy, gx) * 2))
	end
	return gold(on, x, y)
end

-- Gold work for the long runner; repeats along its length
function painters.runner(_, x, y, size)
	local cx, v = abs(x / size - 0.5) * 2, y / size
	local cy = abs(v - 0.5) * 2
	local on = abs(cx - 0.72) < 0.005 or meander(v * 2, (cx - 0.76) / 0.12, 0.125)
	local l = cx / 0.62 + cy
	if l < 1.01 then
		on = abs(l - 0.985) < 0.012 or abs(l - 0.9) < 0.006
		local r = sqrt(cx * cx + cy * cy)
		if r < 0.3 then
			local a = math.atan2(cy, cx)
			on = on
				or abs(r - 0.28) < 0.006
				or abs(r - 0.17 - 0.07 * math.cos(a * 8)) < 0.008
				or abs(r - 0.075) < 0.006
				or r < 0.025
		end
	end
	return gold(on, x, y)
end

-- Raw silk for the walls
function painters.silk(_, x, y, size)
	local u, v = x / size, y / size
	local slub = grain(x // 26, y // 2) * 0.5 + grain(x // 2, y // 30) * 0.5
	local k = 0.84 + slub * 0.14 + wrap(u, v, 3, 7.2) * 0.12
	return k, k, k, slub * 0.6, 0.62, 0
end

-- Seigaiha waves in gold line work
function painters.waves(_, x, y, size)
	local r = size / 8
	local row = math.ceil((y + r) / (r / 2))
	local on = false
	for j = row, row - 5, -1 do
		local dy = y - j * r / 2
		local dx = (x + (j % 2) * r) % (2 * r) - r
		local d = sqrt(dx * dx + dy * dy) / r
		if d <= 1 then
			on = d > 0.955 or abs(d - 0.74) < 0.02 or abs(d - 0.5) < 0.018 or d < 0.24 and d > 0.2
			break
		end
	end
	return gold(on, x, y)
end

-- One raised wall panel per repeat, grain upright
function painters.panel(p, x, y, size)
	local r, g, b, h, ro = painters.wood(p, y, x, size)
	local d = math.min(math.min(x, size - 1 - x), math.min(y, size - 1 - y)) / size
	local bead = smooth(0.1, 0.112, d) - smooth(0.112, 0.124, d)
	local rise = 1 - smooth(0.1, 0.13, d) + smooth(0.15, 0.2, d)
	local line = 1 - smooth(0, 0.006, abs(d - 0.137))
	local k = 1 - line * 0.5 - (1 - rise) * 0.18
	return r * k, g * k, b * k, h * 0.15 + rise * 6 + bead * 2, math.max(ro + 0.2, 0.45), 0
end

-- Buttoned leather, quilted in diamonds
function painters.leather(_, x, y, size)
	local u, v = x / size * 2, y / size * 2
	local a, b = (u + v) % 1, (u - v) % 1
	local seam = math.min(math.min(a, 1 - a), math.min(b, 1 - b))
	local puff = smooth(0, 0.4, seam)
	local bx, by = math.min(a, 1 - a), math.min(b, 1 - b)
	local button = 1 - smooth(0.045, 0.06, sqrt(bx * bx + by * by))
	local pebble = noise(x / 5, y / 5, 2.4) * 0.5 + grain(x // 3, y // 3) * 0.25
	local k = 0.62 + puff * 0.3 + pebble * 0.08 + button * 0.12
	return k, k, k, puff * 9 + pebble * 0.5 + button * 3, 0.38 + pebble * 0.12, 0
end

-- Washi paper with loose fibres
function painters.paper(_, x, y, size)
	local u, v = x / size, y / size
	local fibre = smooth(0.42, 0.5, abs(wrap(u, v, 16, 5.2)) + abs(wrap(u, v, 5, 9.9)) * 0.4)
	local k = 0.93 + wrap(u, v, 5, 2.8) * 0.08 - fibre * 0.07 + (grain(x, y) - 0.5) * 0.03
	return k, k, k * 0.99, fibre, 0.85, 0
end

-- Grain running along v, for posts
function painters.post(p, x, y, size)
	return painters.wood(p, y, x, size)
end

-- `step` 2 stores every other texel: gloss and metal maps look the same at half size and cost a quarter.
local function image(size, data, step)
	if step == 2 then
		local half = size // 2
		local small = buffer.create(half * half * 4)
		for y = 0, half - 1 do
			for x = 0, half - 1 do
				buffer.writeu32(small, (y * half + x) * 4, buffer.readu32(data, (y * 2 * size + x * 2) * 4))
			end
		end
		size, data = half, small
	end
	local im = AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
	if not im then
		error("no image memory left")
	end
	im:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), data)
	return Content.fromObject(im), im
end

-- A surface lives as long as its images do, and Roblox gives a client only so much memory for them. So when it runs
-- out, the skin painted longest ago that nothing in the game wears any more makes room.
local shelf = {} -- { key, images }, oldest first; the hall's own surfaces are not on it
local function makeRoom()
	for i, entry in shelf do
		if #CollectionService:GetTagged("Skin_" .. entry.key) == 0 then
			table.remove(shelf, i)
			cache[entry.key] = nil
			for _, im in entry.images do
				im:Destroy()
			end
			for key, state in cache do
				if state == false then
					cache[key] = nil -- failed for want of room; may be asked for again
				end
			end
			return true
		end
	end
	return false
end

-- plan: { name = { size, data, step } }. Returns the contents by name, and the images behind them.
local function images(plan)
	while true do
		local maps, made = {}, {}
		local ok, err = pcall(function()
			for name, p in plan do
				local content, im = image(p[1], p[2], p[3])
				maps[name] = content
				table.insert(made, im)
			end
		end)
		if ok then
			return maps, made
		end
		for _, im in made do
			im:Destroy()
		end
		if not makeRoom() then
			error(err, 0)
		end
	end
end

local function paint(job)
	local size, painter, bump = job.size, painters[job.kind], job.bump
	local color, normal, rough, metal =
		buffer.create(size * size * 4),
		buffer.create(size * size * 4),
		buffer.create(size * size * 4),
		buffer.create(size * size * 4)
	local height = buffer.create(size * size * 4)
	local shiny = false
	local function byte(v)
		return clamp(floor(v * 255 + 0.5), 0, 255)
	end
	local clock = os.clock()
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local r, g, b, h, ro, me, op = painter(job, x, y, size)
			local at = (y * size + x) * 4
			buffer.writeu32(color, at, byte(r) + byte(g) * 256 + byte(b) * 65536 + byte(op or 1) * 16777216)
			buffer.writeu32(rough, at, byte(ro) * 65793 + 4278190080)
			buffer.writeu32(metal, at, byte(me) * 65793 + 4278190080)
			buffer.writef32(height, at, h)
			shiny = shiny or me > 0
		end
		if os.clock() - clock > 0.006 then
			task.wait()
			clock = os.clock()
		end
	end
	for y = 0, size - 1 do
		local up, down = ((y - 1) % size) * size, ((y + 1) % size) * size
		for x = 0, size - 1 do
			local row = y * size
			local dx = buffer.readf32(height, (row + (x + 1) % size) * 4)
				- buffer.readf32(height, (row + (x - 1) % size) * 4)
			local dy = buffer.readf32(height, (down + x) * 4) - buffer.readf32(height, (up + x) * 4)
			local nx, ny = -dx * bump, dy * bump
			local l = 1 / sqrt(nx * nx + ny * ny + 1)
			buffer.writeu32(
				normal,
				(row + x) * 4,
				byte(nx * l * 0.5 + 0.5)
					+ byte(ny * l * 0.5 + 0.5) * 256
					+ byte(l * 0.5 + 0.5) * 65536
					+ 4278190080
			)
		end
		if os.clock() - clock > 0.006 then
			task.wait()
			clock = os.clock()
		end
	end
	local maps, made = images({
		color = { size, color },
		-- The big ones, cloth and floors, keep their relief at half size: two fine tables must fit side by side, the
		-- one you sit at and the one you look at in the shop.
		normal = { size, normal, size >= 1024 and 2 or 1 },
		rough = { size, rough, 2 },
		metal = shiny and { size, metal, 2 } or nil,
	})
	if job.tiled then
		return AssetService:CreateTextureAsync({
			TextureContent = maps.color,
			NormalMapContent = maps.normal,
			RoughnessMapContent = maps.rough,
			MetalnessMapContent = maps.metal,
		})
	end
	local surface = AssetService:CreateSurfaceAppearanceAsync({
		ColorMap = maps.color,
		NormalMap = maps.normal,
		RoughnessMap = maps.rough,
		MetalnessMap = maps.metal,
	})
	surface:AddTag("Skin_" .. job.key) -- its clones carry it too, which shows whether anything still wears it
	table.insert(shelf, { key = job.key, images = made })
	return surface
end

local function work()
	running = true
	while #queue > 0 do
		local job = table.remove(queue, 1)
		local ok, sa = pcall(paint, job)
		local waiting = cache[job.key]
		if ok and sa then
			cache[job.key] = sa
			for _, use in waiting do
				use(sa)
			end
		else
			warn("[Material] " .. job.key .. ": " .. tostring(sa))
			cache[job.key] = false
		end
	end
	running = false
end

local SIZE = { felt = 1024, parquet = 1024, rug = 1024, metal = 256, ivory = 256, paper = 256 } -- others 512
local BUMP = { felt = 1.1, marble = 0.4, ivory = 0, parquet = 1.6, carpet = 1.2, silk = 0.5, panel = 1 } -- others 0.8
-- Phones have less memory and smaller screens.
local SCALE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and 2 or 1

local function request(kind, c1, c2, c3, tiled, use)
	local key = kind
		.. c1:ToHex()
		.. (c2 and c2:ToHex() or "")
		.. (c3 and c3:ToHex() or "")
		.. (tiled and "t" or "")
	local have = cache[key]
	if typeof(have) == "Instance" then
		use(have)
	elseif have then
		table.insert(have, use)
	elseif have == nil then
		cache[key] = { use }
		-- The cloth is what the eye lands on, so it goes first; the room waits for the tables.
		local at = #queue + 1
		if kind == "felt" then
			at = 1
		elseif not tiled then
			while at > 1 and queue[at - 1].tiled do
				at -= 1
			end
		end
		table.insert(queue, at, {
			key = key,
			kind = kind,
			c1 = c1,
			c2 = c2,
			c3 = c3,
			tiled = tiled,
			size = (SIZE[kind] or 512) // SCALE,
			bump = BUMP[kind] or 0.8,
		})
		if not running then
			task.spawn(work)
		end
	end
end

-- Hands `use` a Texture to clone, now or once it is painted.
function Materials.tiled(kind, use, c1, c3)
	request(kind, c1 or Color3.new(1, 1, 1), nil, c3, true, use)
end

-- Gives a mesh part a painted surface, now or as soon as it is ready.
function Materials.apply(part, kind, c1, c2, c3)
	if not part:IsA("MeshPart") then
		return
	end
	request(kind, c1, c2, c3, false, function(sa)
		if part.Parent then
			sa:Clone().Parent = part
		end
	end)
end

-- A soft dark pad, laid on the felt under every tile. Drawn once by prepare, which yields, then cloned.
local pad
function Materials.prepare()
	if pad == nil then
		pad = false
		local n = 64
		local data = buffer.create(n * n * 4)
		for y = 0, n - 1 do
			for x = 0, n - 1 do
				-- Distance outside a rounded box that fills the middle 60 percent
				local dx = math.max(abs((x + 0.5) / n * 2 - 1) - 0.5, 0)
				local dy = math.max(abs((y + 0.5) / n * 2 - 1) - 0.5, 0)
				local a = 1 - smooth(0, 0.5, sqrt(dx * dx + dy * dy))
				buffer.writeu32(data, (y * n + x) * 4, floor(a * 255) * 16777216)
			end
		end
		local ok, made = pcall(function()
			return AssetService:CreateDecalAsync({ TextureContent = image(n, data) })
		end)
		if ok then
			made.Face = Enum.NormalId.Top
			pad = made
		else
			warn("[Material] shadow: " .. tostring(made))
		end
	end
end
function Materials.shadow()
	return pad and pad:Clone() or nil
end

local FRAMES = { Wood = "wood", Marble = "marble", Metal = "metal" }
function Materials.frame(part, skin)
	Materials.apply(part, FRAMES[skin.frameMaterial] or "wood", skin.frame, nil, skin.trim)
end

local TILES = { SmoothPlastic = "ivory", Wood = "wood", Marble = "marble" }
function Materials.tile(body, back, set)
	local kind = TILES[set.material]
	if kind then
		Materials.apply(body, kind, set.body, nil, kind == "marble" and set.back or nil)
		if not set.backGlow then
			Materials.apply(back, kind, set.back, nil, kind == "marble" and set.fx[1] or nil)
		end
	end
end

return Materials
