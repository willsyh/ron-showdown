-- Where things sit on a table. Seat space: +Z towards the player, +X to their right.
local Config = require("./Config")

local U = Config.UNIT
local Layout = {}

Layout.TILE = Vector3.new(1, 1.34, 0.74) * U

local W, H, D = 1, 1.34, 0.74
local STAND = CFrame.new()
local FACE_UP = CFrame.Angles(-math.pi / 2, 0, 0)
local FACE_DOWN = CFrame.Angles(math.pi / 2, 0, 0)

function Layout.seat(center, seat)
	return center * CFrame.Angles(0, (seat - 1) * math.pi / 2, 0)
end

local function at(x, y, z)
	return CFrame.new(x * U, y * U, z * U)
end

-- index counts from 1; `riichiAt` is the index of the sideways tile, if any.
function Layout.pond(index, riichiAt)
	local row = math.min((index - 1) // 6, 3)
	local col = index - 1 - row * 6
	local x = (col - 2.5) * (W + 0.04)
	local sideways = riichiAt == index
	if riichiAt and (math.min((riichiAt - 1) // 6, 3)) == row then
		if index > riichiAt then
			x += H - W
		elseif sideways then
			x += (H - W) / 2
		end
	end
	local cf = at(x, D / 2, 3.75 + row * (H + 0.05))
	if sideways then
		cf *= CFrame.Angles(0, math.pi / 2, 0)
	end
	return cf * FACE_UP
end

function Layout.hand(index, count, melds, gap)
	local x = (index - (count + 1) / 2) * (W + 0.02) - melds * 1.5 + (gap and 0.45 or 0)
	return at(x, H / 2, 12.1) * STAND
end

function Layout.handOpen(index, count, melds, gap)
	local x = (index - (count + 1) / 2) * (W + 0.02) - melds * 1.5 + (gap and 0.45 or 0)
	return at(x, D / 2, 11.06) * FACE_UP
end

-- Returns one CFrame per tile of every meld, packed from the right edge inwards.
function Layout.melds(melds, seat)
	local out = {}
	local x = 11.6
	for _, m in melds do
		local n = #m.tiles
		-- The claimed tile lies sideways on the side it came from.
		local side = nil
		if m.from then
			local rel = (m.from - seat) % 4
			side = rel == 1 and n or rel == 2 and 2 or 1
			if m.type == "kakan" and rel == 1 then
				side = 3
			end
		end
		local slots = m.type == "kakan" and 3 or n
		local order = {}
		local rest = {}
		for i, id in m.tiles do
			if id ~= m.called and not (m.type == "kakan" and i == n) then
				table.insert(rest, id)
			end
		end
		for slot = 1, slots do
			if side == slot and m.called then
				order[slot] = m.called
			else
				order[slot] = table.remove(rest, 1)
			end
		end
		for slot = slots, 1, -1 do
			local id = order[slot]
			local sideways = side == slot
			local width = sideways and H or W
			x -= width / 2
			local z = 11.9 + (sideways and (H - W) / 2 or 0)
			local cf = at(x, D / 2, z)
			if sideways then
				cf *= CFrame.Angles(0, math.pi / 2, 0)
			end
			local down = m.type == "ankan" and (slot == 1 or slot == slots)
			table.insert(out, { id = id, cf = cf * (down and FACE_DOWN or FACE_UP), down = down })
			if sideways and m.type == "kakan" then
				local extra = at(x, D / 2, z - W - 0.03) * CFrame.Angles(0, math.pi / 2, 0)
				table.insert(out, { id = m.tiles[n], cf = extra * FACE_UP })
			end
			x -= width / 2 + 0.03
		end
		x -= 0.25
	end
	return out
end

-- Wall position of draw order `i` (1..136), starting at the dealer's side.
function Layout.wall(i, dealer)
	local stack = (i - 1) // 2
	local side, col = stack // 17, stack % 17
	local top = i % 2 == 1
	local seat = (dealer - 1 - side) % 4 + 1
	return seat, at((8 - col) * (W + 0.02), D / 2 + (top and D or 0), 9.2) * FACE_DOWN
end

Layout.stick = CFrame.new(0, 0.06 * U, 2.95 * U)
Layout.FACE_UP = FACE_UP
Layout.FACE_DOWN = FACE_DOWN

return Layout
