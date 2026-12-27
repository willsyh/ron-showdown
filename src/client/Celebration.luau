-- Plays a win: the winner's avatar opens the hand with their chosen celebration.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)
local Clips = require("./Clips")
local Performer = require("./Performer")
local TableView = require("./TableView")
local Materials = require("./Materials")
local MeshLibrary = require("./MeshLibrary")
local Dragon = require("./Dragon")
local Blaze = require("./Blaze")
local Audio = require("./Audio")
local Fx = require("./Fx")

local U = Config.UNIT
local Celebration = {}

local function at(x, y, z)
	return Vector3.new(x * U, y * U, z * U)
end

-- Camera moves per clip in seat space. Each key: { time, position, look-at, field of view, roll in degrees }.
-- The look-at may be "win" (the winning tile), "front" (where the row is falling) "head" (the winner's face)
-- or "duo" (between that face and the winning tile). `cut` jumps to a key
-- instead of gliding there. The camera stays low so the tiles and the winner tower over it.
local SHOTS = {
	domino = {
		{ 0, at(9.4, 1.7, 4.4), "win", 40, -7 },
		{ 0.95, at(10.8, 1.1, 6.4), "win", 32, -4 },
		{ 1.95, at(11.4, 1.0, 7.8), "win", 24, 0 },
		{ 2.12, at(-1.5, 1.1, 5.2), at(3, 5.0, 16), 52, 6, cut = true },
		{ 2.72, at(0.4, 1.0, 6.4), at(4.4, 4.8, 16), 44, 2 },
		{ 2.74, at(-11.5, 1.5, 9.4), at(6.4, 1.7, 13), 24, 0, cut = true },
		{ 3.14, at(-11, 1.4, 9.5), at(6.2, 1.5, 12.8), 18, 0 },
		{ 3.16, at(5.5, 1.15, 8.1), "front", 66, 9, cut = true },
		{ 3.9, at(-10.2, 1.0, 8.5), "front", 58, 5 },
		{ 4.14, at(-11.6, 1.2, 8.7), at(-6, 0.8, 12), 40, 2 },
		{ 4.2, at(3.2, 1.6, 4.6), at(-3.6, 4.6, 16), 54, -6, cut = true },
		{ 5.0, at(1.2, 4.6, 2.2), at(-3.0, 3.0, 14), 50, -2 },
		{ 5.6, at(0.2, 5.8, 1.6), at(-2.2, 2.6, 13.6), 50, 0 },
	},
	slam = {
		{ 0, at(1.0, 1.3, 4.6), "win", 36, 6 },
		{ 0.9, at(2.4, 1.5, 6.2), "win", 40, 2 },
		{ 0.95, at(12.2, 1.3, 7.6), "win", 30, -6, cut = true },
		{ 1.75, at(11.2, 1.0, 8.2), "win", 24, 0 },
		{ 1.9, at(0, 1.0, 3.6), at(0, 4.4, 16), 56, -3, cut = true },
		{ 2.34, at(0, 1.0, 5.2), at(0, 4.6, 16), 46, 0 },
		{ 2.36, at(0.8, 1.9, 6.4), at(0, 2.5, 13), 66, 4, cut = true },
		{ 2.8, at(0.4, 1.8, 7.2), at(0, 1.8, 12.6), 60, 0 },
		{ 3.05, at(0, 2.8, 5.8), at(0, 1.6, 12.4), 58, 0 },
		{ 3.6, at(-1.6, 3.2, 3.6), at(0.2, 3.8, 14.5), 50, -3 },
		{ 4.4, at(0.6, 5.8, 1.6), at(0.2, 3.0, 13.6), 48, 0 },
	},
	zigzag = {
		{ 0, at(-8.6, 1.7, 6.2), at(-3.4, 0.9, 12), 52, 9 },
		{ 0.6, at(3.4, 1.1, 8.0), at(2, 1.2, 12), 52, 2 },
		{ 0.62, at(-2.6, 0.9, 7.2), "win", 44, -8, cut = true },
		{ 1.42, at(-1.0, 0.9, 8.0), "win", 34, -2 },
		{ 1.6, at(-1.0, 1.0, 7.8), at(0, 1.2, 12.1), 48, 0 },
		{ 1.75, at(0, 13, 9.6), at(0, 0, 12.4), 62, 14, cut = true },
		{ 2.5, at(0, 10.5, 9.8), at(0, 0, 12.4), 62, 0 },
		{ 2.56, at(0, 1.4, 4.4), at(0, 2.2, 12.6), 72, -3, cut = true },
		{ 3.12, at(0, 1.2, 6.8), at(0, 1.6, 12.4), 56, 0 },
		{ 3.34, at(0, 1.3, 6.4), at(0, 3.0, 13.5), 58, 0 },
		{ 3.36, at(-0.8, 1.9, 6.4), at(0, 2.5, 13), 66, -4, cut = true },
		{ 3.8, at(-0.4, 1.8, 7.2), at(0, 1.8, 12.6), 60, 0 },
		{ 4.1, at(0, 2.8, 5.8), at(0, 1.6, 12.4), 58, 0 },
		{ 4.8, at(1.6, 3.2, 3.6), at(0, 3.8, 14.5), 50, 3 },
		{ 5.4, at(-0.6, 5.8, 1.6), at(0, 3.0, 13.6), 48, 0 },
	},
	showman = {
		{ 0, at(4.6, 1.2, 5.2), "win", 38, -6 },
		{ 0.95, at(2.6, 1.0, 6.6), "win", 40, 0 },
		{ 0.97, at(-1.4, 0.95, 7.2), at(0, 2.8, 12.2), 48, 7, cut = true },
		{ 1.5, at(-0.7, 0.95, 7.8), at(0, 1.9, 12.1), 36, 2 },
		{ 1.6, at(-10.8, 1.7, 8.2), at(3, 0.9, 12.4), 46, -5, cut = true },
		{ 2.12, at(-9.6, 1.5, 8.0), at(3, 0.9, 12.4), 40, 0 },
		{ 2.14, at(-0.6, 2.0, 5.6), at(-0.5, 4.8, 13.4), 54, -5, cut = true },
		{ 2.65, at(-1.0, 2.4, 6.6), at(-0.8, 4.4, 13.4), 44, 3 },
		{ 2.68, at(-12.0, 1.3, 8.4), "win", 44, 7, cut = true },
		{ 3.06, at(-12.2, 1.1, 9.0), "win", 32, 0 },
		{ 3.1, at(0, 10.5, 8.8), at(0, 0, 12.2), 64, -12, cut = true },
		{ 3.78, at(0, 8.4, 9.0), at(0, 0, 12.2), 62, 0 },
		{ 3.84, at(0.9, 1.1, 5.8), at(0, 2.6, 13), 62, -4, cut = true },
		{ 4.34, at(0, 1.3, 6.8), at(0, 1.6, 12.6), 58, 0 },
		{ 4.82, at(-1.6, 1.2, 4.6), at(-0.4, 3.8, 13.8), 58, 0 },
		{ 4.84, at(-7.4, 1.0, 3.4), "duo", 66, 8, cut = true },
		{ 5.5, at(6.4, 1.0, 4.0), "duo", 60, -4 },
		{ 5.8, at(5.4, 1.5, 4.4), at(1.4, 3.6, 14), 52, -2 },
		{ 6.6, at(0.6, 5.8, 1.6), at(0.2, 3.0, 13.6), 50, 0 },
	},
	wild = {
		{ 0, at(0, 0.95, 5.2), at(0, 1.5, 12), 62, -4 },
		{ 0.62, at(0, 1.0, 6.6), at(0, 3.0, 13.5), 56, 0 },
		{ 0.64, at(10.4, 1.2, 4.2), "duo", 50, -8, cut = true },
		{ 1.4, at(10.4, 1.0, 5.6), "duo", 46, -2 },
		{ 1.76, at(10.8, 1.0, 7.0), "win", 26, 0 },
		{ 1.95, at(-2.8, 1.1, 5.2), at(0, 4.7, 14), 50, 6, cut = true },
		{ 2.72, at(-1.4, 1.3, 7.0), at(0, 4.9, 14), 40, 0 },
		{ 2.76, at(0, 1.5, 2.6), at(0, 2.2, 10.5), 66, 0, cut = true },
		{ 3.7, at(0, 1.2, 4.8), at(0, 1.7, 11), 54, 0 },
		{ 3.74, at(0, 7.4, 4.2), at(0, 0.3, 11), 74, -8, cut = true },
		{ 4.35, at(0, 6.0, 4.8), at(0, 0.4, 11.2), 72, 0 },
		{ 4.4, at(-8.0, 1.1, 6.6), at(1.4, 3.0, 13.6), 54, 7, cut = true },
		{ 5.2, at(-4.6, 1.7, 5.4), at(0.6, 3.4, 14), 50, 2 },
		{ 5.7, at(-1.8, 3.8, 3.0), at(0, 2.6, 13.4), 50, 0 },
		{ 6.3, at(0.6, 5.8, 1.6), at(0, 3.0, 13.6), 48, 0 },
	},
	ace = {
		{ 0, at(3.4, 1.1, 4.6), "win", 50, -7 },
		{ 0.6, at(4.6, 1.0, 4.6), "duo", 50, 0 },
		{ 1.22, at(5.6, 1.1, 5.4), "duo", 42, 3 },
		{ 1.25, at(-3.0, 1.2, 5.8), "win", 54, 9, cut = true },
		{ 1.75, at(-9.8, 1.0, 8.4), "win", 38, 2 },
		{ 1.98, at(-10.4, 0.95, 9.0), "win", 28, 0 },
		{ 2.02, at(-3.8, 1.0, 8.2), "win", 66, -9, cut = true },
		{ 2.85, at(10.6, 1.0, 8.2), "win", 58, 5 },
		{ 2.9, at(6.0, 1.0, 4.4), "duo", 62, -9, cut = true },
		{ 3.5, at(6.6, 1.0, 5.2), "duo", 54, -3 },
		{ 3.56, at(9.6, 1.0, 7.4), at(8.4, 1.6, 12), 62, 3, cut = true },
		{ 3.74, at(9.2, 1.4, 7.0), at(8.2, 0.5, 11.6), 52, 0 },
		{ 4.2, at(5.0, 2.4, 5.6), at(3.6, 1.2, 12.4), 54, 0 },
		{ 4.6, at(-1.4, 1.4, 4.2), at(0, 4.0, 14.4), 52, 4 },
		{ 5.4, at(0.4, 5.8, 1.6), at(0, 3.0, 13.6), 48, 0 },
	},
	queen = {
		{ 0, at(-9.8, 1.6, 6.4), at(-1, 0.9, 12), 52, 8 },
		{ 0.5, at(1.0, 1.0, 7.0), at(4.5, 1.2, 12.2), 48, 0 },
		{ 0.54, at(5.4, 1.0, 4.0), "duo", 56, -7, cut = true },
		{ 1.35, at(6.4, 1.0, 5.0), "duo", 48, 0 },
		{ 1.6, at(8.3, 1.0, 7.2), "win", 28, 0 },
		{ 1.68, at(11.6, 1.9, 8.0), at(-3, 0.8, 12.4), 44, 6, cut = true },
		{ 2.36, at(10.4, 1.5, 7.8), at(-4, 0.8, 12.4), 36, 0 },
		{ 2.4, at(3.0, 1.4, 3.6), at(0, 3.4, 13.6), 60, -4, cut = true },
		{ 2.94, at(0.4, 1.2, 4.4), at(0, 3.0, 13.4), 62, 0 },
		{ 2.98, at(0, 10.8, 8.8), at(0, 0, 12.2), 64, 14, cut = true },
		{ 3.76, at(0, 8.4, 9.0), at(0, 0, 12.2), 60, 0 },
		{ 3.8, at(-0.6, 1.0, 6.0), "head", 46, -3, cut = true },
		{ 4.2, at(-0.3, 1.0, 6.8), "head", 36, 0 },
		{ 4.24, at(0.8, 1.9, 6.0), at(0, 2.3, 13), 66, 4, cut = true },
		{ 4.44, at(0.4, 1.8, 6.9), at(0, 1.6, 12.6), 60, 0 },
		{ 4.8, at(-2.6, 1.2, 4.8), "head", 50, -3 },
		{ 5.6, at(-1.6, 2.2, 4.6), "head", 50, 4 },
		{ 5.9, at(-1.4, 2.3, 4.4), "head", 50, 4 },
		{ 6.6, at(0.4, 5.6, 1.6), at(0, 3.2, 13.8), 50, 0 },
	},
}

-- Playback speed by clip time: time stretches just before each hit and lets go on contact.
-- Config.CELEBRATION_SECONDS holds the resulting lengths.
local SPEED = {
	domino = {
		{ 1.3, 1 },
		{ 1.55, 0.5 },
		{ 1.9, 0.5 },
		{ 1.95, 1 },
		{ 2.72, 1 },
		{ 2.8, 0.3 },
		{ 3.0, 0.3 },
		{ 3.05, 0.9 },
		{ 3.2, 0.6 },
		{ 3.75, 0.6 },
		{ 3.85, 0.3 },
		{ 3.96, 0.3 },
		{ 4.0, 1 },
	},
	slam = {
		{ 1.0, 1 },
		{ 1.2, 0.6 },
		{ 1.7, 0.6 },
		{ 1.75, 1 },
		{ 2.36, 1 },
		{ 2.42, 0.26 },
		{ 2.7, 0.26 },
		{ 2.78, 1 },
	},
	zigzag = {
		{ 0.9, 1 },
		{ 1.15, 0.35 },
		{ 1.36, 0.35 },
		{ 1.42, 1 },
		{ 2.6, 1 },
		{ 2.8, 0.55 },
		{ 3.05, 0.55 },
		{ 3.1, 1 },
		{ 3.36, 1 },
		{ 3.42, 0.26 },
		{ 3.7, 0.26 },
		{ 3.78, 1 },
	},
	showman = {
		{ 1.1, 1 },
		{ 1.25, 0.4 },
		{ 1.45, 0.4 },
		{ 1.5, 1 },
		{ 2.2, 1 },
		{ 2.3, 0.4 },
		{ 2.55, 0.4 },
		{ 2.62, 1 },
		{ 3.84, 1 },
		{ 3.92, 0.3 },
		{ 4.25, 0.3 },
		{ 4.32, 1 },
		{ 4.88, 1 },
		{ 4.98, 0.42 },
		{ 5.38, 0.42 },
		{ 5.48, 1 },
	},
	wild = {
		{ 1.2, 1 },
		{ 1.4, 0.6 },
		{ 1.7, 0.6 },
		{ 1.75, 1 },
		{ 3.3, 1 },
		{ 3.42, 0.35 },
		{ 3.7, 0.35 },
		{ 3.76, 0.6 },
		{ 4.15, 0.6 },
		{ 4.3, 1 },
	},
	ace = {
		{ 1.5, 1 },
		{ 1.7, 0.6 },
		{ 1.98, 0.45 },
		{ 2.06, 0.75 },
		{ 2.8, 0.75 },
		{ 2.9, 1 },
		{ 3.18, 1 },
		{ 3.28, 0.3 },
		{ 3.56, 0.3 },
		{ 3.62, 1 },
	},
	queen = {
		{ 1.3, 1 },
		{ 1.4, 0.4 },
		{ 1.56, 0.4 },
		{ 1.6, 1 },
		{ 3.8, 1 },
		{ 3.88, 0.35 },
		{ 4.32, 0.35 },
		{ 4.4, 1 },
		{ 4.95, 1 },
		{ 5.05, 0.6 },
		{ 5.5, 0.6 },
		{ 5.6, 1 },
	},
}

-- The room dims around these four and a lamp picks out the winner.
local STAGE = {
	showman = Color3.fromRGB(255, 222, 160),
	wild = Color3.fromRGB(255, 170, 104),
	ace = Color3.fromRGB(214, 226, 255),
	queen = Color3.fromRGB(255, 196, 214),
}
local GOLD, RUBY = Color3.fromRGB(255, 196, 84), Color3.fromRGB(190, 22, 48)
local BULLION = Color3.fromRGB(214, 150, 52) -- polished metal; light does the rest

local function gilded(name, scale, color, material)
	local part, offset = MeshLibrary.get(name, scale)
	if not part then
		return nil
	end
	part.Color, part.Material = color, material or Enum.Material.Metal
	part.Reflectance = 0.18
	part.CastShadow = true
	part.Parent = Fx.folder
	if part.Material == Enum.Material.Metal then
		Materials.apply(part, "metal", color)
	end
	return { part = part, offset = offset }
end

-- Two golden hands reach in from the sides and open the row.
local function spiritHands()
	local hands, dusts = {}, {}
	-- Thumbs towards the winner, so the left hand comes from the right.
	for i, side in { "l", "r" } do
		local pieces = {
			gilded("hand_" .. side, 1.12 * U, BULLION),
			gilded("hand_cuff_" .. side, 1.12 * U, Color3.fromRGB(132, 12, 32)),
		}
		for _, p in pieces do
			p.part.Transparency = 1
		end
		if pieces[1] then
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = GOLD, 5, 0.7
			glow.Parent = pieces[1].part
			local dust = Fx.emitter(pieces[1].part, {
				Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), GOLD),
				Size = Fx.seq(0, 0.12, 1, 0),
				Lifetime = NumberRange.new(0.4, 0.9),
				Speed = NumberRange.new(0.2, 1.2),
				SpreadAngle = Vector2.new(180, 180),
				Rate = 70,
				LightEmission = 1,
				Brightness = 3,
			})
			dust.Enabled = false
			table.insert(dusts, dust)
		end
		hands[i] = pieces
	end
	return {
		start = function()
			for _, d in dusts do
				d.Enabled = true
			end
		end,
		pose = function(base, guests)
			for i, pieces in hands do
				local cf = base * guests[i]
				-- Solid over the table, gone by the time they reach the neighbours.
				local seen = math.clamp((16 - math.abs(guests[i].X) / U) / 5, 0, 1)
				for _, p in pieces do
					p.part.CFrame = cf * p.offset
					p.part.Transparency = 1 - seen
				end
			end
		end,
		destroy = function()
			for _, pieces in hands do
				for _, p in pieces do
					p.part:Destroy()
				end
			end
		end,
	}
end

-- A crown that comes down on the winner's head.
local function crowning(head)
	local size = head.Size.X * 0.5
	local pieces = { gilded("crown", size, BULLION), gilded("crown_gems", size, RUBY, Enum.Material.Glass) }
	return {
		pose = function(k)
			if k <= 0 then
				k = -4 -- waits above the ceiling
			end
			local drop = (1 - k) ^ 2
			local cf = head.CFrame
				* CFrame.new(0, head.Size.Y / 2 + 0.12 + drop * 3.4, 0)
				* CFrame.Angles(0, drop * 7, 0)
			for _, p in pieces do
				p.part.CFrame = cf * p.offset
			end
		end,
		destroy = function()
			for _, p in pieces do
				p.part:Destroy()
			end
		end,
	}
end

local function speed(list, t)
	if t <= list[1][1] then
		return list[1][2]
	end
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end
	return list[#list][2]
end

local function shot(list, t, targets)
	local function key(s)
		return s[2], targets[s[3]] or s[3], s[4], s[5]
	end
	for i = #list, 1, -1 do
		local s = list[i]
		if t >= s[1] then
			local n = list[i + 1]
			if not n or n.cut then
				return key(s)
			end
			local k = math.clamp((t - s[1]) / (n[1] - s[1]), 0, 1)
			k = k * k * (3 - 2 * k)
			local p1, l1, f1, r1 = key(s)
			local p2, l2, f2, r2 = key(n)
			return p1:Lerp(p2, k), l1:Lerp(l2, k), f1 + (f2 - f1) * k, r1 + (r2 - r1) * k
		end
	end
	return key(list[1])
end

local TIER = { mangan = 1.25, haneman = 1.45, baiman = 1.7, sanbaiman = 1.9, yakuman = 2.2 }

-- The dragon's flight in the winner's seat space, in studs: { time, position of the head }. It breaks out of the
-- table, circles it, then rears up over the winner and strikes at the camera.
local FLIGHT = {
	{ 0, Vector3.new(0, -60, 0) },
	{ 0.85, Vector3.new(0, -7, 0) },
	{ 1.25, Vector3.new(0.3, 5.4, -0.6) },
	{ 1.75, Vector3.new(5.2, 9.8, -2.2) },
	{ 2.3, Vector3.new(10.2, 10.2, 4.6) },
	{ 2.8, Vector3.new(7.6, 6.6, 12.4) },
	{ 3.3, Vector3.new(1.4, 3.2, 15.4) },
	{ 3.7, Vector3.new(-0.6, 5.0, 14.2) },
	{ 4.0, Vector3.new(0, 7.8, 12.0) },
	{ 4.2, Vector3.new(0, 9.4, 10.6) },
	{ 4.32, Vector3.new(0, 9.7, 10.3) },
	{ 4.7, Vector3.new(0, 8.4, 7.4) },
	{ 5.5, Vector3.new(0, 8.0, 6.6) },
	{ 5.86, Vector3.new(0, 9.4, 8.4) },
	{ 6.25, Vector3.new(0, 3.0, -1.4) },
}
local FLIGHT_SECONDS = 6.3
-- How fast the scene runs: slow motion as it breaks out, a heavy glide around the table, a long silent stare before
-- the roar, and slow again as the jaws close. Config.YAKUMAN_SECONDS holds the real length.
local FLIGHT_SPEED = {
	{ 0.98, 1 },
	{ 1.06, 0.26 },
	{ 1.26, 0.26 },
	{ 1.5, 0.78 },
	{ 3.1, 0.72 },
	{ 3.7, 0.55 },
	{ 4.18, 0.26 },
	{ 4.22, 0.13 },
	{ 4.3, 0.13 },
	{ 4.4, 0.8 },
	{ 5.4, 0.8 },
	{ 5.7, 0.55 },
	{ 6.02, 0.95 },
	{ 6.1, 0.4 },
	{ 6.2, 0.4 },
	{ 6.26, 1 },
}
-- How hard the aura burns: it bursts out in flames, smoulders while it stares, and flares up with the roar.
local HEAT = {
	{ 0.9, 0.6 },
	{ 1.05, 1.9 },
	{ 1.8, 0.75 },
	{ 3.4, 0.5 },
	{ 4.05, 0.6 },
	{ 4.28, 0.5 },
	{ 4.34, 2.6 },
	{ 5.3, 2.2 },
	{ 5.7, 1 },
	{ 6.0, 1.7 },
}
local JAWS = {
	{ 0, 0.1 },
	{ 1.0, 0.1 },
	{ 1.2, 0.9 },
	{ 1.8, 0.75 },
	{ 2.3, 0.12 },
	{ 4.29, 0.12 },
	{ 4.46, 0.9 },
	{ 5.4, 0.78 },
	{ 5.75, 0.2 },
	{ 6.08, 0.9 },
	{ 6.25, 0.9 },
	{ 6.3, 0.1 },
}
local AIM = { { 0, 0 }, { 2.9, 0 }, { 3.9, 1 }, { 6.3, 1 } }

local function catmull(list, t)
	local n = #list
	local i = 1
	while i < n - 1 and t > list[i + 1][1] do
		i += 1
	end
	local a, b = list[i], list[i + 1]
	local k = math.clamp((t - a[1]) / (b[1] - a[1]), 0, 1)
	local before, after = list[math.max(i - 1, 1)], list[math.min(i + 2, n)]
	local span = b[1] - a[1]
	local m0 = (b[2] - before[2]) / math.max(b[1] - before[1], 0.01) * span
	local m1 = (after[2] - a[2]) / math.max(after[1] - a[1], 0.01) * span
	local k2, k3 = k * k, k * k * k
	return a[2] * (2 * k3 - 3 * k2 + 1) + m0 * (k3 - 2 * k2 + k) + b[2] * (3 * k2 - 2 * k3) + m1 * (k3 - k2)
end

local function dragonFlight(view, seatCF, set, setCamera, cancelled)
	local ember, flameColor = Color3.fromRGB(255, 96, 24), Color3.fromRGB(255, 148, 60)
	local d = Dragon.new(Fx.folder, 30, { shadows = true, glow = 1.3 })
	if not d then
		return
	end

	-- Keeps the back turned away from the table when the dragon rears up behind the winner.
	d.up = seatCF:VectorToWorldSpace(Vector3.new(0, 1, 0.45)).Unit

	-- The road the head takes, by distance, so the body can follow in its track.
	local rough = {}
	for i = 0, FLIGHT_SECONDS * 60 do
		rough[i + 1] = catmull(FLIGHT, i / 60)
	end
	for _ = 1, 24 do -- rounds the corners; the dive at the lens and the way up through the table stay
		local before = rough[60]
		for i = 61, #rough - 1 do
			local here = rough[i]
			rough[i] = (before + here * 2 + rough[i + 1]) / 4
			before = here
		end
	end
	local road, length = {}, { 0 }
	for i = 0, FLIGHT_SECONDS * 60 do
		road[i + 1] = rough[i + 1]
		if i > 0 then
			length[i + 1] = length[i] + (road[i + 1] - road[i]).Magnitude
		end
	end
	local function onRoad(s)
		if s <= 0 then
			return road[1] + Vector3.new(0, s, 0)
		end
		local lo, hi = 1, #length
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if length[mid] <= s then
				lo = mid
			else
				hi = mid
			end
		end
		local gap = length[hi] - length[lo]
		return road[lo]:Lerp(road[hi], gap > 1e-4 and math.clamp((s - length[lo]) / gap, 0, 1) or 0)
	end

	-- Fire in the throat, and an aura of it along the body
	local throat = Fx.anchor(seatCF, Config.YAKUMAN_SECONDS + 3)
	local breath = Fx.fire(throat, 1.35, 10, 38)
	for _, e in breath do
		e.EmissionDirection = Enum.NormalId.Front
	end
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = flameColor, 24, 1.5
	glow.Parent = throat
	local rim = Fx.anchor(seatCF, Config.YAKUMAN_SECONDS + 3)
	local rimLight = Instance.new("SpotLight")
	rimLight.Color, rimLight.Range, rimLight.Angle, rimLight.Brightness =
		Color3.fromRGB(255, 226, 200), 40, 75, 3
	rimLight.Shadows, rimLight.Face = true, Enum.NormalId.Front
	rimLight.Parent = rim
	local model = Instance.new("Model")
	model.Parent = Fx.folder
	d.part.Parent = model
	local blaze = Blaze.new(
		d,
		{ every = 2, rate = 13, glow = 1.5, light = 11, mane = true, smoke = true, outline = true }
	)

	Audio.play("riser", 0.9, 0.6)
	Audio.play("deepBoom", 0.6, 0.6)
	if setCamera then
		Fx.dark(true)
		Fx.mood(true, Color3.fromRGB(255, 216, 184))
	end
	local cues = {
		{
			0.35,
			function()
				Audio.play("thunder", 0.6, 0.7)
				Fx.ring(view.center * CFrame.new(0, 0.1, 0), ember, 9, 0.6)
			end,
		},
		{
			1.0,
			function()
				-- Out through the table
				Audio.play("slam", 1, 0.7)
				Audio.play("thunder", 1, 0.8)
				Audio.play("roarThunder", 0.7, 0.8, true)
				Audio.play("snarl", 0.7, 0.7, true)
				Fx.shake(1)
				Fx.flash(ember, 0.3, 0.6)
				local burst = Fx.anchor(view.center * CFrame.new(0, 0.2, 0), 2.5)
				for i, e in Fx.fire(burst, 1.1, 32, 20) do
					e:Emit(({ 90, 24, 120 })[i])
				end
				for i = 0, 2 do
					task.delay(
						i * 0.1,
						Fx.ring,
						view.center * CFrame.new(0, 0.1, 0),
						i == 1 and set.fx[2] or ember,
						16 + i * 3,
						0.9,
						30
					)
				end
				Fx.light(view.center * CFrame.new(0, 2, 0), flameColor, 8, 34, 1)
			end,
		},
		{
			1.75,
			function()
				Audio.play("whoosh", 1, 0.6)
			end,
		},
		{
			2.4,
			function()
				Audio.play("whoosh", 1, 0.55)
			end,
		},
		{
			3.1,
			function()
				Audio.play("whoosh", 1, 0.6)
			end,
		},
		{
			3.45,
			function()
				-- A growl from deep in the chest while it rises and stares
				Audio.play("growl", 1, 0.85, true)
			end,
		},
		{
			3.8,
			function()
				Audio.play("riser", 0.5, 0.7)
			end,
		},
		{
			4.31,
			function()
				-- The roar, then the fire
				Audio.play("roar", 0.75, 0.74, true)
				Audio.play("roarDeep", 0.6, 0.8, true)
				Audio.play("roarThunder", 0.4, 0.7, true)
				Audio.play("deepBoom", 1, 0.8)
				Fx.shake(1)
				Fx.punch(12)
			end,
		},
		{
			4.5,
			function()
				Audio.play("fire", 1, 0.9)
				for _, e in breath do
					e.Enabled = true
				end
				glow.Brightness = 6
			end,
		},
		{
			5.5,
			function()
				for _, e in breath do
					e.Enabled = false
				end
				glow.Brightness = 3
				Audio.play("riser", 0.6, 1.5)
			end,
		},
		{
			6.0,
			function()
				Audio.play("snarl", 1, 0.8, true)
				Audio.play("roarThunder", 0.7, 0.9, true)
			end,
		},
		{
			6.26,
			function()
				-- Jaws shut on the lens
				Audio.play("slam", 1, 0.8)
				Fx.shake(1)
			end,
		},
	}

	-- { time, position, look-at ("head" or a point), field of view, roll }
	local shots = {
		-- Sinks to the trembling table
		{ 0, Vector3.new(5.2, 3.4, -6.5), Vector3.new(0, 0, 0), 50, 0 },
		{ 0.6, Vector3.new(3.0, 0.8, -3.6), Vector3.new(0, 0.3, 0), 42, 8 },
		{ 0.95, Vector3.new(2.3, 0.55, -2.8), Vector3.new(0, 0.9, 0), 48, 12 },
		-- Lying on the felt as the head tears past the lens, in slow motion
		{ 0.97, Vector3.new(1.3, 0.4, -2.6), Vector3.new(0, 4.6, -0.5), 86, -14, cut = true },
		{ 1.38, Vector3.new(1.7, 0.4, -3.2), "head", 80, -5 },
		-- From behind the opponents: the whole beast towers over the table
		{ 1.42, Vector3.new(-10.5, 3.2, -14.5), Vector3.new(1, 6.4, 0), 60, 7, cut = true },
		{ 2.3, Vector3.new(-7.5, 2.8, -14.0), Vector3.new(3, 7.4, 2), 62, 2 },
		{ 3.1, Vector3.new(-4.0, 2.6, -13.0), Vector3.new(3, 5.0, 7), 56, -4 },
		{ 3.35, Vector3.new(-5.4, 1.0, -5.2), Vector3.new(1.5, 4.0, 11), 66, -2, cut = true },
		-- It rears up behind the winner, its coils filling the frame
		{ 3.8, Vector3.new(-6.2, 1.2, -3.6), Vector3.new(0.4, 6.0, 9.5), 66, 0 },
		{ 4.3, Vector3.new(-5.2, 1.9, -0.6), Vector3.new(0.4, 7.6, 9.6), 60, -3 },
		{ 4.45, Vector3.new(-5.4, 1.7, -2.4), Vector3.new(0.4, 6.4, 7.4), 74, -5 },
		{ 4.95, Vector3.new(-5.8, 1.4, -4.2), Vector3.new(0.6, 5.8, 5.6), 74, -6 },
		{ 5.5, Vector3.new(-5.0, 1.2, -4.8), Vector3.new(0.4, 6.0, 5.8), 68, -3 },
		{ 5.55, Vector3.new(0, 1.6, -5.2), "head", 54, 3, cut = true },
		{ 6.3, Vector3.new(0, 1.7, -5.9), "head", 80, 0 },
	}

	local t, cue = 0, 1
	local sparks = 0
	while not cancelled() do
		local dt = RunService.PreRender:Wait()
		t += dt * speed(FLIGHT_SPEED, t)
		if t >= FLIGHT_SECONDS then
			break
		end
		while cues[cue] and t >= cues[cue][1] do
			task.spawn(cues[cue][2])
			cue += 1
		end
		if t < 1 then
			Fx.shake(dt * (1.6 + t * 1.6)) -- the ground trembles before it breaks
		elseif t > 4.35 and t < 5.5 then
			Fx.shake(dt * 2.4)
		end

		local step = 1 + math.min(t, FLIGHT_SECONDS) * 60
		local index = math.min(math.floor(step), #length - 1)
		local travelled = length[index] + (length[index + 1] - length[index]) * (step - index)
		d.jaw = speed(JAWS, t) + (t > 4.45 and t < 5.4 and math.sin(t * 46) * 0.05 or 0)
		-- Claws tucked in flight; while it roars they spread, and the body coils behind the winner
		local coil = math.clamp((t - 2.5) / 1.7, 0, 1)
		coil = coil * coil * coil * (coil * (coil * 6 - 15) + 10)
		d.fold = 1 - coil
		d.curl = coil
		d.sway = 1 - 0.45 * coil
		local eye, target, fov, roll
		if setCamera then
			local headNow = onRoad(travelled)
			eye, target, fov, roll = shot(shots, t, { head = headNow })
		end
		-- It stares down the table and roars at the losers, then turns on the lens.
		local aim = seatCF * (t < 5.5 and Vector3.new(1.5, 3.5, -8) or eye or Vector3.new(0, 1.5, -5))
		d.hold = t > 5.7 -- the coils stay behind when the head strikes
		local turn = speed(AIM, t)
		d:pose(function(back)
			return seatCF * onRoad(travelled - back)
		end, dt, aim, turn * turn * (3 - 2 * turn))
		blaze.heat = speed(HEAT, t)
		blaze:step(dt)
		throat.CFrame = d:mouth()
		rim.CFrame = CFrame.lookAt((d.frame * CFrame.new(3, 6, -7)).Position, d.frame.Position)
		sparks += dt
		if sparks > 0.12 then
			sparks = 0
			Fx.sparks(d.frame * CFrame.new((math.random() - 0.5) * 3, -1, -2), { flameColor, ember }, 5, 0.9)
		end
		if setCamera then
			if GuiService.ReducedMotionEnabled then
				roll = 0
			end
			setCamera(
				CFrame.lookAt((seatCF * CFrame.new(eye)).Position, (seatCF * CFrame.new(target)).Position)
					* CFrame.Angles(0, 0, math.rad(roll)),
				fov
			)
		end
	end
	d:destroy()
	model:Destroy()
	throat:Destroy()
	rim:Destroy()
	if setCamera then
		Fx.flash(ember, 0.2, 0.5)
		Fx.dark(false)
		Fx.mood(false)
	end
end

-- opts: character, setCamera(cframe, fov) or nil for bystanders, cancelled()
function Celebration.play(view, win, seatView, opts)
	local id = seatView.look.celebration
	local clip = Clips.get(id)
	local set = Catalog.get("tileSet", seatView.look.tileSet)
	local seatCF = view:seatCF(win.seat)
	local power = TIER[win.result.limit or ""] or 1
	local yakuman = win.result.limit == "yakuman"
	local n = #win.hand
	view.locked = true
	view:sinkWall()

	-- Collect the real tiles from wherever they are: rack, standing hand, or the discarder's pond.
	local hidden = view.hidden[win.seat]
	local function take(tileId, index)
		local t = view.known[tileId]
		if not t then
			t = TableView.newTile(view.tileFolder, seatView.look.tileSet, tileId)
			local source = hidden[math.min(index, #hidden)]
			t:place(source and source.cf or seatCF * Layout.hand(index, n, #win.melds))
			view.known[tileId] = t
		end
		t.own = false
		t.body.CanQuery = false
		t:shade(false)
		return t
	end
	local row = {}
	for i, tileId in win.hand do
		row[i] = take(tileId, i)
	end
	local last = take(win.tile, #hidden)
	for _, h in hidden do
		h:destroy()
	end
	view.hidden[win.seat] = {}
	-- Open sets that sat in the rack go back to the felt.
	for _, p in Layout.melds(win.melds, win.seat) do
		local t = view.known[p.id]
		if t then
			t:move(seatCF * p.cf, 0.3)
		end
	end

	local slotOf = Clips.slots(id, n)
	local shift = CFrame.new((Clips.shift(id, n) - #win.melds * 1.5) * U, 0, 0)
	local base = seatCF * shift

	local performer = opts.character and Performer.new(opts.character, Fx.folder)
	local chair = view.chairs and view.chairs[win.seat]
	local function hideChair(value)
		for _, p in chair and chair:GetChildren() or {} do
			p.LocalTransparencyModifier = value
		end
	end
	hideChair(1)

	local floor = -Config.TABLE_HEIGHT + (performer and performer.hip or 3)
	local from = {}
	for i, t in row do
		t:move(t.cf, 0)
		from[i] = t.cf
	end
	last:move(last.cf, 0)
	local fromLast = last.cf

	local head = performer and performer.model:FindFirstChild("Head")
	-- Made at once and kept out of sight, so their surfaces are ready when they appear.
	local guests = id == "wild" and spiritHands() or nil
	local crown = id == "queen"
			and head
			and not performer.model:FindFirstChild("SultanCrown", true)
			and crowning(head)
		or nil
	local stage = STAGE[id]
	local spotOff, trailOff
	if stage then
		trailOff = Fx.trail(last.body, set.fx[1], 0.6 * U, 0.22)
		if opts.setCamera then
			Fx.dark(true, 0.5)
			spotOff = Fx.spot(seatCF * CFrame.new(0, 11, 13 * U), stage, 1.8, 74)
		end
	end

	local function surface(x, z)
		return base * CFrame.new(x * U, 0.06, z * U)
	end
	local function onMark(m)
		if m.name == "lift" then
			Audio.play("whoosh", 0.5)
			Fx.sparks(last.cf, set.fx, 8, 0.6)
		elseif m.name == "shuffle" then
			Audio.play("chips", 0.8)
			Audio.play("whoosh", 0.4)
		elseif m.name == "snap" then
			Audio.play("smack", 0.9)
			Fx.sparks(surface(m.x, 12), set.fx, 12, 0.7)
			Fx.shake(0.18)
		elseif m.name == "wave" then
			Audio.play("riser", 0.5, 1.5)
			local way = m.x < 0 and 1 or -1
			for i = 0, n do
				task.delay(0.1 + i * (way == 1 and 0.082 or 0.069), function()
					-- Each tile lands a step higher than the last.
					Audio.play("smack", 0.8, 0.86 + i * 0.045, true)
					local x = m.x + way * i * 1.02
					Fx.dust(surface(x, 10.4), 2, 0.5)
					Fx.sparks(surface(x, 10.8), set.fx, 5, 0.6)
				end)
			end
		elseif m.name == "waveEnd" then
			Audio.play("boom", 0.8)
			Fx.shake(0.4 * power)
			Fx.ring(surface(0, 11), set.fx[1], 13 * power, 0.9)
			Fx.reveal(set, surface(0, 11), power)
			Fx.flash(set.fx[1], 0.14, 0.4)
			Fx.light(surface(0, 11) * CFrame.new(0, 2, 0), set.fx[1], 3, 16, 0.8)
		elseif m.name == "stab" then
			Audio.play("tap", 1)
			Audio.play("boom", 0.5, 1.3)
			Fx.ring(surface(0, 12), set.fx[2], 8, 0.55)
			Fx.sparks(surface(0, 12), set.fx, 22, 0.9)
			Fx.shake(0.4)
		elseif m.name == "clack" then
			Audio.play("smack", 1, 0.9)
			Audio.play("smack", 1, 1.1)
			Fx.sparks(surface(-7, 12), set.fx, 10, 0.8)
			Fx.sparks(surface(7, 12), set.fx, 10, 0.8)
			Fx.shake(0.3)
		elseif m.name == "slam" then
			Audio.play("slam", 1)
			Audio.play("deepBoom", 0.9)
			Audio.play("smack", 1)
			Fx.shake(0.75 * power)
			Fx.flash(set.fx[2], 0.16, 0.4)
			Fx.ring(
				surface(0, 11),
				id == "wild" and GOLD or set.fx[1],
				15 * power,
				0.95,
				id == "wild" and 10 or 34
			)
			task.delay(0.09, Fx.ring, surface(0, 11), set.fx[2], 10 * power, 0.7)
			Fx.dust(surface(-6, 10.6), 8, 1)
			Fx.dust(surface(6, 10.6), 8, 1)
			Fx.reveal(set, surface(0, 11), power)
			Fx.light(surface(0, 11) * CFrame.new(0, 2, 0), set.fx[1], 3.5, 18, 0.9)
			if id == "wild" then
				for x = -7, 7, 2.8 do
					local fire = Fx.fire(Fx.anchor(surface(x, 9.6 + math.abs(x) * 0.26), 2.5), 0.5, 24, 7)
					for i, count in { 9, 2, 8 } do
						fire[i].EmissionDirection = Enum.NormalId.Top
						fire[i]:Emit(count)
					end
				end
				Audio.play("fire", 0.6)
			end
		elseif m.name == "tap" then
			-- The tap runs through the row: from the middle both ways, or from end to end.
			local steps = id == "queen" and n or 7
			Audio.play("tap", 1)
			Audio.play("boom", 0.4, 1.4)
			Fx.ring(surface(m.x, 12), set.fx[1], 7, 0.6)
			Fx.sparks(last.cf, set.fx, 16, 0.8)
			Fx.shake(0.25)
			for i = 1, steps do
				task.delay(0.09 + i * 0.052, function()
					Audio.play("smack", 0.5, 0.95 + i * 0.045, true)
					Fx.sparks(surface(m.x - i * 1.42, 12), set.fx, 3, 0.5)
					if id ~= "queen" then
						Fx.sparks(surface(m.x + i * 1.42, 12), set.fx, 3, 0.5)
					end
				end)
			end
		elseif m.name == "toss" or m.name == "leap" or m.name == "dash" then
			Audio.play("whoosh", 0.8, m.name == "leap" and 0.8 or 1.1)
			Fx.sparks(last.cf, set.fx, 12, 0.8)
		elseif m.name == "catch" then
			Audio.play("tap", 0.8, 1.2)
			Fx.sparks(last.cf, set.fx, 8, 0.6)
		elseif m.name == "land" then
			Audio.play("smack", 1, 0.9)
			Audio.play("deepBoom", 0.7)
			Audio.play("applause", 0.4)
			Fx.shake(0.45 * power)
			Fx.ring(surface(m.x, 11), set.fx[1], 11 * power, 0.8, 26)
			Fx.sparks(surface(m.x, 11), set.fx, 30, 1.2)
			Fx.confetti(surface(0, 8) * CFrame.new(0, 7, 0), { GOLD, RUBY, set.fx[1] }, 70)
		elseif m.name == "clap" then
			Audio.play("smack", 1, 0.62)
			Audio.play("smack", 0.7, 0.8)
			Fx.sparks(surface(0, 13.4) * CFrame.new(0, 3.9 * U, 0), set.fx, 14, 0.8)
			Fx.shake(0.15)
		elseif m.name == "spirits" then
			Audio.play("sparkle", 0.8)
			Audio.play("riser", 0.5, 0.9)
			guests.start()
		elseif m.name == "sweep" then
			Audio.play("whoosh", 1, 0.8)
		elseif m.name == "crown" then
			Audio.play("sparkle", 0.8)
		elseif m.name == "pose" then
			Audio.play("chime", 0.7)
			if id == "queen" then
				Audio.play("smack", 0.6, 1.3)
				if head then
					Fx.sparks(head.CFrame * CFrame.new(0, 0.8, 0), { GOLD, set.fx[1] }, 26, 0.9)
					Fx.light(head.CFrame * CFrame.new(0, 1.4, 0), GOLD, 3, 9, 1.2)
				end
				Fx.confetti(
					surface(0, 9) * CFrame.new(0, 7, 0),
					{ RUBY, Color3.fromRGB(232, 60, 92), Color3.fromRGB(255, 176, 190) },
					90
				)
			end
			if power > 1 then
				for i = -1, 1, 2 do
					Fx.pillar(surface(i * 9, 11), set.fx[1], 12, 1.7)
				end
			end
		end
	end

	-- Seconds the picture freezes and how far the lens jumps on each hit
	local HIT = {
		slam = { 0.12, 14 },
		waveEnd = { 0.1, 9 },
		stab = { 0.09, 10 },
		clack = { 0.06, 7 },
		snap = { 0.05, 6 },
		wave = { 0.08, 6 },
		tap = { 0.08, 8 },
		clap = { 0.04, 6 },
		land = { 0.1, 10 },
	}
	local wave = clip.marks[3]
	for _, m in clip.marks do
		wave = m.name == "wave" and m or wave
	end
	local slow = false
	if opts.setCamera then
		view:lowerRack()
	end
	local t, stop, nextMark = 0, 0, 1
	while t < clip.duration and not opts.cancelled() do
		local dt = RunService.PreRender:Wait()
		if stop > 0 then
			stop -= dt -- hit-stop
		else
			local rate = speed(SPEED[id], t)
			t += dt * rate
			if opts.setCamera and (rate < 0.5) ~= slow then
				slow = rate < 0.5
				Fx.mood(slow, set.fx[1])
				if slow then
					Audio.play("riser", 0.45, 0.8)
				end
			end
		end
		while clip.marks[nextMark] and t >= clip.marks[nextMark].t do
			local m = clip.marks[nextMark]
			nextMark += 1
			local hit = HIT[m.name]
			if hit then
				stop = hit[1]
				if opts.setCamera then
					Fx.punch(hit[2])
				end
			end
			onMark(m)
		end
		local s = Clips.sample(clip, t)
		-- Ease out of the live positions so nothing pops when the clip takes over.
		local k = math.clamp(t / 0.4, 0, 1)
		k = k * k * (3 - 2 * k)
		for i, tile in row do
			tile:place(k < 1 and from[i]:Lerp(base * s.tiles[slotOf(i)], k) or base * s.tiles[slotOf(i)])
		end
		local wt = math.clamp(t / 0.75, 0, 1)
		wt = wt * wt * (3 - 2 * wt)
		last:place(wt < 1 and fromLast:Lerp(base * s.tiles[14], wt) or base * s.tiles[14])
		if performer then
			local root = base * CFrame.new(s.x, floor, s.z) * CFrame.Angles(0, s.yaw, 0)
			performer:pose(root, s.waist, s.head, base * s.right, base * s.left)
		end
		if guests and s.guests then
			guests.pose(base, s.guests)
		end
		if crown then
			crown.pose(math.clamp((t - 4.9) / 0.7, 0, 1))
		end
		if opts.setCamera then
			local fell = math.clamp((t - wave.t) / 0.9, 0, 1)
			local toSeat = seatCF:Inverse()
			local p, l, fov, roll = shot(SHOTS[id], t, {
				win = toSeat * last.cf.Position,
				front = at(wave.x * (1 - 2 * fell) - 1, 0.9, 11.8),
				duo = (head and toSeat * head.Position or at(0, 3.8, 15)):Lerp(
					toSeat * last.cf.Position,
					0.6
				),
				head = head and toSeat * head.Position or at(0, 3.8, 15),
			})
			if GuiService.ReducedMotionEnabled then
				roll = 0
			end
			local eye, target = (seatCF * CFrame.new(p)).Position, (seatCF * CFrame.new(l)).Position
			opts.setCamera(CFrame.lookAt(eye, target) * CFrame.Angles(0, 0, math.rad(roll)), fov)
			Fx.focus((target - eye).Magnitude)
		end
	end

	Fx.focus(nil)
	if guests then
		guests.destroy()
	end
	if stage then
		trailOff()
	end
	if spotOff then
		spotOff()
		Fx.dark(false)
	end
	if slow then
		Fx.mood(false)
	end

	-- Leave the finished hand neatly in its usual place.
	for i, tile in row do
		tile:move(seatCF * Layout.handOpen(i, n, #win.melds), 0.25)
	end
	last:move(seatCF * Layout.handOpen(n + 1, n, #win.melds, true), 0.25)
	if yakuman and not opts.cancelled() then
		dragonFlight(view, seatCF, set, opts.setCamera, opts.cancelled)
	end
	if crown then
		crown.destroy()
	end
	if performer then
		performer:destroy()
	end
	hideChair(0)
end

return Celebration
