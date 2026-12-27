--!strict
-- A tile is an id 1..136. Four consecutive ids share a kind 1..34:
-- 1-9 man, 10-18 pin, 19-27 sou, 28-31 winds E S W N, 32-34 dragons white green red.

local Tiles = {}

Tiles.EAST = 28
Tiles.HAKU = 32
Tiles.HATSU = 33
Tiles.CHUN = 34

local RED = { [17] = true, [53] = true, [89] = true }

function Tiles.kind(id: number): number
	return (id - 1) // 4 + 1
end

function Tiles.isRed(id: number): boolean
	return RED[id] == true
end

-- 0 man, 1 pin, 2 sou, 3 honor
function Tiles.suit(kind: number): number
	return math.min((kind - 1) // 9, 3)
end

function Tiles.rank(kind: number): number
	return (kind - 1) % 9 + 1
end

function Tiles.isHonor(kind: number): boolean
	return kind >= 28
end

function Tiles.isTerminal(kind: number): boolean
	return kind < 28 and (kind % 9 == 1 or kind % 9 == 0)
end

function Tiles.isYaochu(kind: number): boolean
	return kind >= 28 or kind % 9 == 1 or kind % 9 == 0
end

-- The dora that an indicator tile points at.
function Tiles.doraOf(kind: number): number
	if kind >= 32 then
		return kind == 34 and 32 or kind + 1
	elseif kind >= 28 then
		return kind == 31 and 28 or kind + 1
	end
	return kind % 9 == 0 and kind - 8 or kind + 1
end

function Tiles.counts(ids: { number }): { number }
	local c = table.create(34, 0)
	for _, id in ids do
		local k = Tiles.kind(id)
		c[k] += 1
	end
	return c
end

function Tiles.sort(ids: { number })
	table.sort(ids)
end

local HONOR_LETTERS = { E = 28, S = 29, W = 30, N = 31, P = 32, F = 33, C = 34 }
local SUIT_OFFSET = { m = 0, p = 9, s = 18 }

-- "123m55pEEP" -> kinds. Used by tests and debug tools.
function Tiles.parse(text: string): { number }
	local out, digits = {}, {}
	for ch in string.gmatch(text, ".") do
		local n = tonumber(ch)
		if n then
			table.insert(digits, n)
		elseif SUIT_OFFSET[ch] then
			for _, d in digits do
				table.insert(out, SUIT_OFFSET[ch] + d)
			end
			digits = {}
		elseif HONOR_LETTERS[ch] then
			table.insert(out, HONOR_LETTERS[ch])
		end
	end
	return out
end

return Tiles
