--!strict
-- Distance to a ready hand. 0 = tenpai, -1 = complete.
-- Each suit is solved on its own and memoised, then the four suits are combined.

local Tiles = require("./Tiles")

local Shanten = {}

-- Packed result per suit vector: for (pair 0..1, sets 0..4) the most partial sets, +1, in base 6.
local memo: { [number]: number } = {}
local POW6 = {}
for i = 0, 9 do
	POW6[i] = 6 ^ i
end

local function solveSuit(c: { number }, isHonor: boolean): number
	local best = table.create(10, 0)
	local function rec(i: number, sets: number, partial: number, pair: number)
		while i <= 9 and c[i] == 0 do
			i += 1
		end
		if i > 9 then
			local slot = pair * 5 + sets + 1
			if partial + 1 > best[slot] then
				best[slot] = partial + 1
			end
			return
		end
		local n = c[i]
		if sets < 4 then
			if n >= 3 then
				c[i] -= 3
				rec(i, sets + 1, partial, pair)
				c[i] += 3
			end
			if not isHonor and i <= 7 and c[i + 1] > 0 and c[i + 2] > 0 then
				c[i] -= 1
				c[i + 1] -= 1
				c[i + 2] -= 1
				rec(i, sets + 1, partial, pair)
				c[i] += 1
				c[i + 1] += 1
				c[i + 2] += 1
			end
		end
		if n >= 2 and pair == 0 then
			c[i] -= 2
			rec(i, sets, partial, 1)
			c[i] += 2
		end
		if partial < 4 then
			if n >= 2 then
				c[i] -= 2
				rec(i, sets, partial + 1, pair)
				c[i] += 2
			end
			if not isHonor then
				if i <= 8 and c[i + 1] > 0 then
					c[i] -= 1
					c[i + 1] -= 1
					rec(i, sets, partial + 1, pair)
					c[i] += 1
					c[i + 1] += 1
				end
				if i <= 7 and c[i + 2] > 0 then
					c[i] -= 1
					c[i + 2] -= 1
					rec(i, sets, partial + 1, pair)
					c[i] += 1
					c[i + 2] += 1
				end
			end
		end
		rec(i + 1, sets, partial, pair)
	end
	rec(1, 0, 0, 0)
	local packed = 0
	for s = 1, 10 do
		packed += best[s] * POW6[s - 1]
	end
	return packed
end

local scratch = table.create(9, 0)

local function suitResult(counts: { number }, suit: number): number
	local key = suit == 3 and 1 or 0
	local size = suit == 3 and 7 or 9
	local base = suit * 9
	for i = 1, 9 do
		local v = i <= size and counts[base + i] or 0
		scratch[i] = v
		key = key * 5 + v
	end
	local hit = memo[key]
	if not hit then
		hit = solveSuit(scratch, suit == 3)
		memo[key] = hit
	end
	return hit
end

function Shanten.standard(counts: { number }, melds: number): number
	-- acc[pair*5 + sets + 1] = most partial sets, -1 = impossible
	local acc = { 0, -1, -1, -1, -1, -1, -1, -1, -1, -1 }
	for suit = 0, 3 do
		local packed = suitResult(counts, suit)
		local cur = table.create(10, -1)
		for s = 1, 10 do
			cur[s] = packed % 6 - 1
			packed = packed // 6
		end
		local nxt = table.create(10, -1)
		for a = 1, 10 do
			local ta = acc[a]
			if ta >= 0 then
				local pa, ma = (a - 1) // 5, (a - 1) % 5
				for b = 1, 10 do
					local tb = cur[b]
					if tb >= 0 then
						local p, m = pa + (b - 1) // 5, ma + (b - 1) % 5
						if p <= 1 and m <= 4 then
							local slot = p * 5 + m + 1
							if ta + tb > nxt[slot] then
								nxt[slot] = ta + tb
							end
						end
					end
				end
			end
		end
		acc = nxt
	end
	local result = 8
	for slot = 1, 10 do
		local t = acc[slot]
		if t >= 0 then
			local p, m = (slot - 1) // 5, (slot - 1) % 5 + melds
			if m <= 4 then
				result = math.min(result, 8 - 2 * m - math.min(t, 4 - m) - p)
			end
		end
	end
	return result
end

function Shanten.sevenPairs(counts: { number }): number
	local pairsFound, kinds = 0, 0
	for k = 1, 34 do
		if counts[k] > 0 then
			kinds += 1
			if counts[k] >= 2 then
				pairsFound += 1
			end
		end
	end
	return 6 - pairsFound + math.max(0, 7 - kinds)
end

function Shanten.thirteenOrphans(counts: { number }): number
	local kinds, hasPair = 0, 0
	for k = 1, 34 do
		if counts[k] > 0 and Tiles.isYaochu(k) then
			kinds += 1
			if counts[k] >= 2 then
				hasPair = 1
			end
		end
	end
	return 13 - kinds - hasPair
end

function Shanten.of(counts: { number }, melds: number): number
	local s = Shanten.standard(counts, melds)
	if melds == 0 then
		s = math.min(s, Shanten.sevenPairs(counts), Shanten.thirteenOrphans(counts))
	end
	return s
end

-- Kinds that lower the shanten of a hand that is waiting to draw (13 - 3*melds tiles).
function Shanten.improving(counts: { number }, melds: number, current: number?): ({ number }, number)
	local now = current or Shanten.of(counts, melds)
	local out = {}
	for k = 1, 34 do
		if counts[k] < 4 then
			local useful = counts[k] > 0 or now >= 3 or Tiles.isYaochu(k)
			if not useful and k < 28 then
				local r = Tiles.rank(k)
				useful = (r > 1 and counts[k - 1] > 0)
					or (r < 9 and counts[k + 1] > 0)
					or (r > 2 and counts[k - 2] > 0)
					or (r < 8 and counts[k + 2] > 0)
			end
			if useful then
				counts[k] += 1
				if Shanten.of(counts, melds) < now then
					table.insert(out, k)
				end
				counts[k] -= 1
			end
		end
	end
	return out, now
end

-- Winning kinds of a hand that is waiting to draw. Empty when not tenpai.
function Shanten.waits(counts: { number }, melds: number, meldCounts: { number }?): { number }
	if Shanten.of(counts, melds) ~= 0 then
		return {}
	end
	local out = {}
	for _, k in (Shanten.improving(counts, melds, 0)) do
		-- Holding all four copies leaves nothing to win on.
		if counts[k] + (if meldCounts then meldCounts[k] else 0) < 4 then
			table.insert(out, k)
		end
	end
	return out
end

return Shanten
