-- lune run tests/shanten_brute [seed] : compares the fast solver with a slow, obvious one.
local process = require("@lune/process")
local Shanten = require("../src/shared/Mahjong/Shanten")
math.randomseed(tonumber(process.args[1]) or 1)

local function slow(c, melds)
	local best = 8
	local function rec(k, m, t, p)
		while k <= 34 and c[k] == 0 do
			k += 1
		end
		if k > 34 then
			best = math.min(best, 8 - 2 * m - math.min(t, 4 - m) - p)
			return
		end
		local function try(list, dm, dt, dp)
			for _, x in list do
				c[x] -= 1
			end
			local ok = true
			for _, x in list do
				ok = ok and c[x] >= 0
			end
			if ok then
				rec(k, m + dm, t + dt, p + dp)
			end
			for _, x in list do
				c[x] += 1
			end
		end
		local r = (k - 1) % 9 + 1
		if m < 4 then
			try({ k, k, k }, 1, 0, 0)
			if k < 28 and r <= 7 then
				try({ k, k + 1, k + 2 }, 1, 0, 0)
			end
		end
		if p == 0 then
			try({ k, k }, 0, 0, 1)
		end
		if m + t < 4 then
			try({ k, k }, 0, 1, 0)
			if k < 28 and r <= 8 then
				try({ k, k + 1 }, 0, 1, 0)
			end
			if k < 28 and r <= 7 then
				try({ k, k + 2 }, 0, 1, 0)
			end
		end
		local n = c[k]
		c[k] = 0
		rec(k + 1, m, t, p)
		c[k] = n
	end
	rec(1, melds, 0, 0)
	return best
end

local bad = 0
local N = 400
for i = 1, N do
	local melds = math.random(0, 3)
	local pool = {}
	-- Narrow pools make strong hands common enough to matter.
	local lo = math.random(1, 20)
	local hi = i % 2 == 0 and 34 or lo + 12
	for k = lo, hi do
		for _ = 1, 4 do
			table.insert(pool, k)
		end
	end
	local c = table.create(34, 0)
	for _ = 1, 14 - 3 * melds do
		local k = table.remove(pool, math.random(#pool))
		c[k] += 1
	end
	local a, b = Shanten.standard(c, melds), slow(c, melds)
	if a ~= b then
		bad += 1
		if bad <= 5 then
			print("mismatch fast", a, "slow", b, "melds", melds, table.concat(c, ""))
		end
	end
end
print(`{N - bad}/{N} hands agree`)
process.exit(bad > 0 and 1 or 0)
