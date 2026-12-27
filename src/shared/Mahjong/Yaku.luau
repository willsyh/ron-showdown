--!strict
-- Turns a complete hand into yaku, fu and points. Picks the highest-paying reading of the hand.

local Tiles = require("./Tiles")
local Shanten = require("./Shanten")

local Yaku = {}

export type Meld = { type: string, kind: number, tiles: { number }, from: number?, called: number? }
export type Context = {
	counts: { number }, -- concealed tiles including the winning tile
	melds: { Meld },
	winKind: number,
	tsumo: boolean,
	seatWind: number,
	roundWind: number,
	riichi: boolean?,
	doubleRiichi: boolean?,
	ippatsu: boolean?,
	lastTile: boolean?,
	rinshan: boolean?,
	chankan: boolean?,
	firstTurn: boolean?,
	dora: number?,
	red: number?,
	ura: number?,
}
export type Entry = { id: string, han: number }
export type Result = {
	yaku: { Entry },
	han: number,
	fu: number,
	yakuman: number,
	base: number,
	limit: string?,
}

type Group = { run: boolean, kind: number, open: boolean, kan: boolean }

local function limitOf(han: number, fu: number, yakuman: number): (number, string?)
	if yakuman > 0 then
		return 8000 * yakuman, "yakuman"
	elseif han >= 13 then
		return 8000, "yakuman"
	elseif han >= 11 then
		return 6000, "sanbaiman"
	elseif han >= 8 then
		return 4000, "baiman"
	elseif han >= 6 then
		return 3000, "haneman"
	end
	local base = fu * 2 ^ (2 + han)
	if han >= 5 or base >= 2000 then
		return 2000, "mangan"
	end
	return base, nil
end

-- Every way to split the concealed tiles into one pair and sets.
local function decompose(counts: { number }, setsNeeded: number): { { head: number, groups: { Group } } }
	local out = {}
	local stack: { Group } = {}
	local function rec(k: number, head: number)
		while k <= 34 and counts[k] == 0 do
			k += 1
		end
		if k > 34 then
			if #stack == setsNeeded then
				table.insert(out, { head = head, groups = table.clone(stack) })
			end
			return
		end
		if counts[k] >= 3 then
			counts[k] -= 3
			table.insert(stack, { run = false, kind = k, open = false, kan = false })
			rec(k, head)
			table.remove(stack)
			counts[k] += 3
		end
		if k < 28 and Tiles.rank(k) <= 7 and counts[k + 1] > 0 and counts[k + 2] > 0 then
			for i = 0, 2 do
				counts[k + i] -= 1
			end
			table.insert(stack, { run = true, kind = k, open = false, kan = false })
			rec(k, head)
			table.remove(stack)
			for i = 0, 2 do
				counts[k + i] += 1
			end
		end
	end
	for h = 1, 34 do
		if counts[h] >= 2 then
			counts[h] -= 2
			rec(1, h)
			counts[h] += 2
		end
	end
	return out
end

local function isGreen(k: number): boolean
	return k == 20 or k == 21 or k == 22 or k == 24 or k == 26 or k == Tiles.HATSU
end

local function better(a: Result?, b: Result): Result
	if
		not a
		or b.base > a.base
		or (b.base == a.base and (b.han > a.han or (b.han == a.han and b.fu > a.fu)))
	then
		return b
	end
	return a
end

function Yaku.evaluate(ctx: Context): Result?
	local counts, melds = ctx.counts, ctx.melds
	local closed = true
	for _, m in melds do
		if m.type ~= "ankan" then
			closed = false
		end
	end

	-- Counts over the whole hand decide the suit and terminal based yaku.
	local all = table.clone(counts)
	for _, m in melds do
		for _, id in m.tiles do
			local k = Tiles.kind(id)
			all[k] += 1
		end
	end
	local suits, honors, simples, terminals, green = {}, false, false, false, true
	local suitCount = 0
	for k = 1, 34 do
		if all[k] > 0 then
			if k >= 28 then
				honors = true
			else
				if not suits[Tiles.suit(k)] then
					suits[Tiles.suit(k)] = true
					suitCount += 1
				end
				if Tiles.isTerminal(k) then
					terminals = true
				else
					simples = true
				end
			end
			if not isGreen(k) then
				green = false
			end
		end
	end

	local bonus = (ctx.dora or 0) + (ctx.red or 0) + (ctx.ura or 0)
	local best: Result? = nil

	local function finish(yaku: { Entry }, fu: number, yakumanList: { Entry })
		if #yakumanList > 0 then
			local base, limit = limitOf(0, 0, #yakumanList)
			best = better(best, {
				yaku = yakumanList,
				han = 13 * #yakumanList,
				fu = fu,
				yakuman = #yakumanList,
				base = base,
				limit = limit,
			})
			return
		end
		if #yaku == 0 then
			return
		end
		local list = table.clone(yaku)
		if (ctx.dora or 0) > 0 then
			table.insert(list, { id = "dora", han = ctx.dora :: number })
		end
		if (ctx.red or 0) > 0 then
			table.insert(list, { id = "akadora", han = ctx.red :: number })
		end
		if (ctx.ura or 0) > 0 then
			table.insert(list, { id = "uradora", han = ctx.ura :: number })
		end
		local han = bonus
		for _, y in yaku do
			han += y.han
		end
		local base, limit = limitOf(han, fu, 0)
		best = better(best, { yaku = list, han = han, fu = fu, yakuman = 0, base = base, limit = limit })
	end

	local function situational(): { Entry }
		local y = {}
		if ctx.doubleRiichi then
			table.insert(y, { id = "doubleRiichi", han = 2 })
		elseif ctx.riichi then
			table.insert(y, { id = "riichi", han = 1 })
		end
		if ctx.ippatsu then
			table.insert(y, { id = "ippatsu", han = 1 })
		end
		if ctx.tsumo and closed then
			table.insert(y, { id = "menzenTsumo", han = 1 })
		end
		if ctx.lastTile and not ctx.rinshan then
			table.insert(y, { id = ctx.tsumo and "haitei" or "houtei", han = 1 })
		end
		if ctx.rinshan then
			table.insert(y, { id = "rinshan", han = 1 })
		end
		if ctx.chankan then
			table.insert(y, { id = "chankan", han = 1 })
		end
		return y
	end

	local function sharedYaku(y: { Entry })
		if not honors and not terminals then
			table.insert(y, { id = "tanyao", han = 1 })
		end
		if not simples and honors and terminals then
			table.insert(y, { id = "honroutou", han = 2 })
		end
		if suitCount == 1 then
			if honors then
				table.insert(y, { id = "honitsu", han = closed and 3 or 2 })
			else
				table.insert(y, { id = "chinitsu", han = closed and 6 or 5 })
			end
		end
	end

	local function sharedYakuman(): { Entry }
		local y = {}
		if ctx.firstTurn and closed and #melds == 0 and ctx.tsumo then
			table.insert(y, { id = ctx.seatWind == Tiles.EAST and "tenhou" or "chiihou", han = 13 })
		end
		if suitCount == 0 then
			table.insert(y, { id = "tsuuiisou", han = 13 })
		end
		if not honors and not simples then
			table.insert(y, { id = "chinroutou", han = 13 })
		end
		if green then
			table.insert(y, { id = "ryuuiisou", han = 13 })
		end
		return y
	end

	if #melds == 0 then
		if Shanten.thirteenOrphans(counts) == -1 then
			local y = sharedYakuman()
			table.insert(y, 1, { id = "kokushi", han = 13 })
			finish({}, 30, y)
			return best
		end
		if Shanten.sevenPairs(counts) == -1 then
			local y = situational()
			table.insert(y, { id = "chiitoitsu", han = 2 })
			sharedYaku(y)
			finish(y, 25, sharedYakuman())
		end
	end

	for _, split in decompose(counts, 4 - #melds) do
		-- The winning tile may finish the pair or any concealed set that holds it.
		local spots: { number } = {}
		if split.head == ctx.winKind then
			table.insert(spots, 0)
		end
		for i, g in split.groups do
			local d = ctx.winKind - g.kind
			if (g.run and d >= 0 and d <= 2) or (not g.run and d == 0) then
				table.insert(spots, i)
			end
		end

		for _, spot in spots do
			local groups: { Group } = {}
			for i, g in split.groups do
				local copy = table.clone(g)
				-- A triplet finished by a discard counts as open.
				if i == spot and not ctx.tsumo then
					copy.open = true
				end
				table.insert(groups, copy)
			end
			for _, m in melds do
				table.insert(groups, {
					run = m.type == "chi",
					kind = m.kind,
					open = m.type ~= "ankan",
					kan = m.type == "minkan" or m.type == "ankan" or m.type == "kakan",
				})
			end

			local waitFu = 0
			local twoSided = false
			if spot == 0 then
				waitFu = 2
			else
				local g = split.groups[spot]
				if g.run then
					local d, r = ctx.winKind - g.kind, Tiles.rank(g.kind)
					if d == 1 or (d == 2 and r == 1) or (d == 0 and r == 7) then
						waitFu = 2
					else
						twoSided = true
					end
				end
			end

			local head = split.head
			local headFu = 0
			if head >= 32 then
				headFu = 2
			else
				if head == ctx.seatWind then
					headFu += 2
				end
				if head == ctx.roundWind then
					headFu += 2
				end
			end

			local runs, trips, closedTrips, kans, setFu = 0, 0, 0, 0, 0
			local runCount: { [number]: number } = {}
			local tripSet: { [number]: boolean } = {}
			local outsideAll = Tiles.isYaochu(head)
			for _, g in groups do
				if g.run then
					runs += 1
					runCount[g.kind] = (runCount[g.kind] or 0) + 1
					local r = Tiles.rank(g.kind)
					if r ~= 1 and r ~= 7 then
						outsideAll = false
					end
				else
					trips += 1
					tripSet[g.kind] = true
					local outer = Tiles.isYaochu(g.kind)
					if not outer then
						outsideAll = false
					end
					local f = outer and 4 or 2
					if not g.open then
						f *= 2
						closedTrips += 1
					end
					if g.kan then
						f *= 4
						kans += 1
					end
					setFu += f
				end
			end

			local pinfu = closed and runs == 4 and headFu == 0 and twoSided
			local fu
			if pinfu then
				fu = ctx.tsumo and 20 or 30
			else
				fu = 20 + setFu + headFu + waitFu
				if ctx.tsumo then
					fu += 2
				elseif closed then
					fu += 10
				end
				fu = math.max(30, math.ceil(fu / 10) * 10)
			end

			local y = situational()
			if pinfu then
				table.insert(y, { id = "pinfu", han = 1 })
			end
			sharedYaku(y)
			for i, id in { "haku", "hatsu", "chun" } do
				if tripSet[31 + i] then
					table.insert(y, { id = id, han = 1 })
				end
			end
			if tripSet[ctx.seatWind] then
				table.insert(y, { id = "seatWind", han = 1 })
			end
			if tripSet[ctx.roundWind] then
				table.insert(y, { id = "roundWind", han = 1 })
			end
			if closed then
				local doubles = 0
				for _, n in runCount do
					doubles += n // 2
				end
				if doubles == 2 then
					table.insert(y, { id = "ryanpeikou", han = 3 })
				elseif doubles == 1 then
					table.insert(y, { id = "iipeikou", han = 1 })
				end
			end
			for r = 1, 7 do
				if runCount[r] and runCount[r + 9] and runCount[r + 18] then
					table.insert(y, { id = "sanshokuDoujun", han = closed and 2 or 1 })
				end
			end
			for r = 1, 9 do
				if tripSet[r] and tripSet[r + 9] and tripSet[r + 18] then
					table.insert(y, { id = "sanshokuDoukou", han = 2 })
				end
			end
			for s = 0, 2 do
				if runCount[s * 9 + 1] and runCount[s * 9 + 4] and runCount[s * 9 + 7] then
					table.insert(y, { id = "ittsuu", han = closed and 2 or 1 })
				end
			end
			if outsideAll and runs > 0 then
				if honors then
					table.insert(y, { id = "chanta", han = closed and 2 or 1 })
				else
					table.insert(y, { id = "junchan", han = closed and 3 or 2 })
				end
			end
			if trips == 4 then
				table.insert(y, { id = "toitoi", han = 2 })
			end
			if closedTrips == 3 then
				table.insert(y, { id = "sanankou", han = 2 })
			end
			if kans == 3 then
				table.insert(y, { id = "sankantsu", han = 2 })
			end

			local dragons, winds = 0, 0
			for k = 32, 34 do
				if tripSet[k] then
					dragons += 1
				end
			end
			for k = 28, 31 do
				if tripSet[k] then
					winds += 1
				end
			end
			if dragons == 2 and head >= 32 then
				table.insert(y, { id = "shousangen", han = 2 })
			end

			local ym = sharedYakuman()
			if closedTrips == 4 then
				table.insert(ym, { id = "suuankou", han = 13 })
			end
			if dragons == 3 then
				table.insert(ym, { id = "daisangen", han = 13 })
			end
			if winds == 4 then
				table.insert(ym, { id = "daisuushii", han = 13 })
			elseif winds == 3 and head >= 28 and head <= 31 then
				table.insert(ym, { id = "shousuushii", han = 13 })
			end
			if kans == 4 then
				table.insert(ym, { id = "suukantsu", han = 13 })
			end
			if #melds == 0 and suitCount == 1 and not honors then
				local base = Tiles.suit(head) * 9
				local ok = counts[base + 1] >= 3 and counts[base + 9] >= 3
				for r = 2, 8 do
					ok = ok and counts[base + r] >= 1
				end
				if ok then
					table.insert(ym, { id = "chuuren", han = 13 })
				end
			end

			finish(y, fu, ym)
		end
	end
	return best
end

local function up100(n: number): number
	return math.ceil(n / 100) * 100
end

-- Point changes for one winner. `from` is nil on tsumo. Riichi sticks are added by the caller.
function Yaku.payments(base: number, winner: number, from: number?, dealer: number, honba: number): { number }
	local d = { 0, 0, 0, 0 }
	if from then
		local pay = up100(base * (winner == dealer and 6 or 4)) + honba * 300
		d[winner] += pay
		d[from] -= pay
		return d
	end
	for s = 1, 4 do
		if s ~= winner then
			local pay = up100(base * ((winner == dealer or s == dealer) and 2 or 1)) + honba * 100
			d[s] -= pay
			d[winner] += pay
		end
	end
	return d
end

return Yaku
