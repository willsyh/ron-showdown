-- Reads the baked Blender clips. Frames are parsed once, on first use.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Baked = script.Parent.Baked.Clips
local U = Config.UNIT

local Clips = {}
local cache = {}

local function load(id)
	local raw = require(Baked[id])
	local frames = table.create(#raw.frames)
	for i, line in raw.frames do
		local f = table.create(126)
		for n in string.gmatch(line, "%S+") do
			table.insert(f, tonumber(n))
		end
		frames[i] = f
	end
	return { fps = raw.fps, duration = raw.duration, marks = raw.marks, frames = frames }
end

function Clips.get(id)
	if not cache[id] then
		cache[id] = load(id)
	end
	return cache[id]
end

local rad = math.rad

-- Everything at time t, in seat space and studs. Tiles 1..13 are the row, 14 the winning tile.
function Clips.sample(clip, t)
	local x = math.clamp(t * clip.fps, 0, #clip.frames - 1)
	local i = math.floor(x)
	local a, b, k = clip.frames[i + 1], clip.frames[math.min(i + 2, #clip.frames)], x - i
	local function n(at)
		return a[at] + (b[at] - a[at]) * k
	end
	local L, Q = U / 100, 1 / 1000
	local function solid(f, o)
		return CFrame.new(
			f[o + 1] * L,
			f[o + 2] * L,
			f[o + 3] * L,
			f[o + 4] * Q,
			f[o + 5] * Q,
			f[o + 6] * Q,
			f[o + 7] * Q
		)
	end
	local tiles = table.create(14)
	for s = 0, 13 do
		tiles[s + 1] = solid(a, s * 7):Lerp(solid(b, s * 7), k)
	end
	local function hand(o)
		return CFrame.new(n(o) * L, n(o + 1) * L, n(o + 2) * L)
			* CFrame.Angles(rad(n(o + 3)), rad(n(o + 4)), rad(n(o + 5)))
	end
	return {
		tiles = tiles,
		right = hand(99),
		left = hand(105),
		x = n(111) * L,
		z = n(112) * L,
		yaw = rad(n(113)),
		waist = CFrame.Angles(-rad(n(114) + n(118)), 0, 0)
			* CFrame.Angles(0, rad(n(119)), 0)
			* CFrame.Angles(0, 0, rad(n(120))),
		head = CFrame.Angles(0, rad(n(116)), 0)
			* CFrame.Angles(-rad(n(115)), 0, 0)
			* CFrame.Angles(0, 0, rad(n(117))),
		-- Two spirit hands, in the clips that have them
		guests = a[121] and { solid(a, 120):Lerp(solid(b, 120), k), solid(a, 127):Lerp(solid(b, 127), k) },
	}
end

-- Hands with open sets have fewer tiles. They fill the baked row from the end where the winning tile goes in.
local SIDE = { zigzag = 0, showman = -1 }

-- Which baked slot each of the n row tiles uses.
function Clips.slots(id, n)
	local side = SIDE[id] or 1
	local first = side == 1 and 14 - n or side == 0 and (13 - n) // 2 + 1 or 1
	return function(i)
		return first + i - 1
	end
end

-- How far to move the clip sideways so that this shorter row still ends up in the middle, in tile widths.
function Clips.shift(id, n)
	return -(SIDE[id] or 1) * (13 - n) / 2 * 1.02
end

return Clips
