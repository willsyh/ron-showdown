-- lune run tests/rules
local process = require("@lune/process")
local Tiles = require("../src/shared/Mahjong/Tiles")
local Shanten = require("../src/shared/Mahjong/Shanten")
local Yaku = require("../src/shared/Mahjong/Yaku")
local Round = require("../src/shared/Mahjong/Round")

local failed, passed = 0, 0
local function check(name, got, want)
	if got == want then
		passed += 1
	else
		failed += 1
		print(`FAIL {name}: got {got}, want {want}`)
	end
end

local function counts(text)
	local c = table.create(34, 0)
	for _, k in Tiles.parse(text) do
		c[k] += 1
	end
	return c
end
local function meld(kind, text)
	local ids, used = {}, {}
	for _, k in Tiles.parse(text) do
		used[k] = (used[k] or 0) + 1
		table.insert(ids, (k - 1) * 4 + 5 - used[k])
	end
	return { type = kind, kind = math.min(table.unpack(Tiles.parse(text))), tiles = ids }
end

check("shanten complete", Shanten.of(counts("123m456p789sEEESS"), 0), -1)
check("shanten tenpai", Shanten.of(counts("123m456p789sEEES"), 0), 0)
check("shanten far", Shanten.of(counts("147m258p369sESWN"), 0), 6)
check("shanten 2", Shanten.of(counts("123456m11p35s7sEE"), 0), 1)
check("chiitoi tenpai", Shanten.of(counts("1133m5577p2299sE"), 0), 0)
check("kokushi 13", #Shanten.waits(counts("19m19p19sESWNPFC"), 0), 13)
check("nine gates", #Shanten.waits(counts("1112345678999m"), 0), 9)
check("no fifth tile", #Shanten.waits(counts("1111m"), 3), 0)
check("ryanmen", table.concat(Shanten.waits(counts("23m456p789sEEESS"), 0), ","), "1,4")

-- name, concealed incl. win, melds, win, ctx overrides, han, fu, yakuman, ids
local function hand(name, text, melds, win, over, han, fu, ids)
	local ctx = {
		counts = counts(text),
		melds = melds,
		winKind = Tiles.parse(win)[1],
		tsumo = false,
		seatWind = 29,
		roundWind = 28,
	}
	for k, v in over do
		ctx[k] = v
	end
	local r = Yaku.evaluate(ctx)
	if not r then
		check(name, "no yaku", han == 0 and "no yaku" or "a win")
		return
	end
	local got = {}
	for _, y in r.yaku do
		table.insert(got, y.id)
	end
	table.sort(got)
	check(name .. " yaku", table.concat(got, " "), ids)
	check(name .. " han", r.han, han)
	check(name .. " fu", r.fu, fu)
	return r
end

hand("pinfu ron", "123m456m234p678s99s", {}, "8s", {}, 0 + 1, 30, "pinfu")
hand("pinfu tsumo", "123m456m234p678s99s", {}, "8s", { tsumo = true }, 2, 20, "menzenTsumo pinfu")
hand("no yaku open", "456m234p678s99s", { meld("chi", "123m") }, "8s", {}, 0, 0, "")
hand("kuitan", "456m234p678s88s", { meld("chi", "234m") }, "6s", {}, 1, 30, "tanyao")
hand("chiitoi", "1133m5577p2299sEE", {}, "E", {}, 2, 25, "chiitoitsu")
hand("ryanpeikou over chiitoi", "223344m667788p55s", {}, "2m", {}, 5, 30, "pinfu ryanpeikou tanyao")
hand("toitoi sanankou", "222m444p666s88sNNN", {}, "8s", {}, 13, 60, "suuankou")
hand("shanpon ron", "222m444p666s88mNNN", {}, "2m", {}, 4, 50, "sanankou toitoi")
hand("yakuhai pon", "123m456p78999s", { meld("pon", "PPP") }, "7s", {}, 1, 30, "haku")
hand("honitsu", "123m456m789mEEECC", {}, "E", {}, 6, 40, "honitsu ittsuu roundWind")
hand("nine gates win", "11123455678999m", {}, "5m", {}, 13, 50, "chuuren")
hand("sanshoku", "234m234p234s567m99s", {}, "2m", {}, 3, 30, "pinfu sanshokuDoujun")
hand("junchan", "123m789p123s999s11p", {}, "1m", {}, 3, 40, "junchan")
hand("kokushi", "119m19p19sESWNPFC", {}, "1m", {}, 13, 30, "kokushi")
hand(
	"daisangen",
	"123m99p",
	{ meld("pon", "PPP"), meld("pon", "FFF"), meld("pon", "CCC") },
	"1m",
	{},
	13,
	40,
	"daisangen"
)
hand("double wind pair", "123m456m234p678sEE", {}, "8s", { seatWind = 28, riichi = true }, 1, 40, "riichi")
hand("dora alone is no yaku", "456m234p678s99s", { meld("chi", "123m") }, "8s", { dora = 3 }, 0, 0, "")

local function pay(base, w, f, d, h)
	return table.concat(Yaku.payments(base, w, f, d, h), " ")
end
check("mangan child ron", pay(2000, 2, 3, 1, 0), "0 8000 -8000 0")
check("mangan dealer tsumo", pay(2000, 1, nil, 1, 0), "12000 -4000 -4000 -4000")
check("30fu1han tsumo honba", pay(240, 2, nil, 1, 1), "-600 1400 -400 -400")
check("30fu3han ron", pay(960, 2, 1, 1, 2), "-4500 4500 0 0")
check("dora wraps 9 to 1", Tiles.doraOf(9), 1)
check("dora north to east", Tiles.doraOf(31), 28)
check("dora red to white", Tiles.doraOf(34), 32)

-- Builds a wall that deals the given hands; the rest fills in order. Seat 1 deals.
local function stacked(hands, draws)
	local pool = {}
	for k = 1, 34 do
		pool[k] = { k * 4, k * 4 - 1, k * 4 - 2, k * 4 - 3 }
	end
	local function take(k)
		return (assert(table.remove(pool[k], 1), "tile used five times"))
	end
	local wall, flat = {}, { {}, {}, {}, {} }
	for s = 1, 4 do
		for _, k in Tiles.parse(hands[s]) do
			table.insert(flat[s], take(k))
		end
	end
	for i = 0, 51 do
		local turn = i < 48 and i // 4 or i
		wall[i + 1] = table.remove(flat[turn % 4 + 1], 1)
	end
	for _, k in Tiles.parse(draws) do
		table.insert(wall, take(k))
	end
	for k = 34, 1, -1 do
		while #pool[k] > 0 do
			table.insert(wall, take(k))
		end
	end
	return wall
end

do -- furiten: a seat that discarded its own winning tile cannot ron
	local r = Round.new({
		dealer = 1,
		wall = stacked(
			{ "19m19p19sESWNPFC", "23456m456p78899s", "147m258p369sSSWW", "147m258p36sFFFCC" },
			"2p1m"
		),
	})
	check("every seat holds 13", #r.hands[2] + #r.hands[3] + #r.hands[4], 39)
	check("dealer holds 14", #r.hands[1], 14)
	check("illegal discard refused", r:apply(1, { type = "discard", tile = 999 }), false)
	check("wrong seat refused", r:apply(2, { type = "discard", tile = r.hands[2][1] }), false)
	check("nine terminals offered", r:legal(1).kyuushu, true)
end

do -- a seat that already discarded one of its waits is furiten and gets no ron offer
	local r = Round.new({
		dealer = 1,
		wall = stacked(
			{ "23m456m234p678s99p", "147m258p369sSSWW", "258m147p369sNNPP", "369m369p147sFFCC" },
			"1m4m"
		),
	})
	r:apply(1, { type = "discard", tile = r.drawn })
	for s = 2, 4 do
		if r.phase == "claim" and r:legal(s) then
			r:apply(s, { type = "pass" })
		end
	end
	check("waits known", table.concat(r.waits[1], ","), "1,4,7")
	check("furiten", r:isFuriten(1), true)
	check("seat 2 drew 4m", Tiles.kind(r.drawn), 4)
	r:apply(2, { type = "discard", tile = r.drawn })
	local o = r:legal(1)
	check("no ron while furiten", o == nil or o.ron == false, true)
end

do -- riichi, ippatsu ron, stick and payment
	local r = Round.new({
		dealer = 1,
		wall = stacked(
			{ "23m456m234p678s99p", "147m258p369sSSWW", "258m147p369sNNPP", "369m369p147sFFCC" },
			"E4m"
		),
	})
	local o = r:legal(1)
	check("riichi offered", #o.riichi > 0, true)
	check("riichi accepted", r:apply(1, { type = "discard", tile = r.drawn, riichi = true }), true)
	for s = 2, 4 do
		if r.phase == "claim" and r:legal(s) then
			r:apply(s, { type = "pass" })
		end
	end
	check("stick paid", r.scores[1], 24000)
	check("seat 2 to act", r.turn, 2)
	r:apply(2, { type = "discard", tile = r.drawn })
	check("ron offered", r:legal(1) ~= nil and r:legal(1).ron, true)
	r:apply(1, { type = "ron" })
	for s = 2, 4 do
		if r.phase == "claim" and r:legal(s) then
			r:apply(s, { type = "pass" })
		end
	end
	check("round over", r.phase, "over")
	local ids = {}
	for _, y in r.result.wins[1].result.yaku do
		ids[y.id] = true
	end
	check("has double riichi ippatsu pinfu", ids.doubleRiichi and ids.ippatsu and ids.pinfu, true)
	local total = r.sticks * 1000
	for s = 1, 4 do
		total += r.scores[s]
	end
	check("points conserved", total, 100000)
end

do -- rating
	local Rating = require("../src/shared/Rating")
	local config = { PLACEMENT = 5, RATING_K = 36, RATING_K_TOP = 24, RATING_K_TOP_FROM = 1600 }
	check("k in placement", Rating.k(config, 1000, 4), 72)
	check("k after placement", Rating.k(config, 1000, 5), 36)
	check("k at the top", Rating.k(config, 1600, 50), 24)
	local even = Rating.changes({ 3, 1, 4, 2 }, { 1000, 1000, 1000, 1000 }, { 36, 36, 36, 36 })
	check("first of equals", even[3], 36)
	check("second of equals", even[1], 12)
	check("third of equals", even[4], -12)
	check("last of equals", even[2], -36)
	local high = Rating.changes({ 1, 2, 3, 4 }, { 1700, 900, 900, 900 }, { 24, 36, 36, 36 })
	check("beating weak bots pays almost nothing", high[1] <= 1 and high[1] >= 0, true)
	local upset = Rating.changes({ 2, 3, 4, 1 }, { 1700, 900, 900, 900 }, { 24, 36, 36, 36 })
	check("losing to them costs the most", upset[1] <= -45, true)
	check("division at the floor", (Rating.division(1100, 1100, 1250)), 3)
	check("division in the middle", (Rating.division(1160, 1100, 1250)), 2)
	check("division at the top", (Rating.division(1249, 1100, 1250)), 1)
	local below, progress = Rating.division(200, 850, 1100)
	check("below the lowest tier", below == 3 and progress == 0, true)
end

do -- what is sold and chosen matches what the server knows
	local readFile = require("@lune/fs").readFile
	local catalog = string.match(readFile("src/shared/Catalog.luau"), "elebrations = (%b{})") or ""
	local source = readFile("src/shared/Config.luau")
	local times = string.match(source, "CELEBRATION_SECONDS = (%b{})") or ""
	local count = 0
	for id in string.gmatch(catalog, 'id = "(%a+)"') do
		count += 1
		check(`{id} has a length`, string.find(times, id .. " = %d") ~= nil, true)
	end
	check("seven celebrations", count, 7)
	local _, emotes = string.gsub(string.match(source, "EMOTES = (%b{})") or "", '"%a+"', "")
	check("six emotes", emotes, 6)
end

do -- the guide teaches only what the rules agree with
	local Lessons = require("../src/shared/Lessons")
	local function score(text, win, how)
		local ctx = {
			counts = counts(text),
			melds = {},
			winKind = Tiles.parse(win)[1],
			seatWind = 29,
			roundWind = 28,
		}
		ctx.tsumo = false
		for k, v in how or {} do
			ctx[k] = v
		end
		return Yaku.evaluate(ctx)
	end
	local function isSet(text)
		local k = Tiles.parse(text)
		table.sort(k)
		return k[1] == k[2] and k[2] == k[3]
			or k[3] < 28
				and Tiles.suit(k[1]) == Tiles.suit(k[3])
				and k[2] == k[1] + 1
				and k[3] == k[1] + 2
	end
	for _, y in Lessons.yaku do
		local r = score(y.hand, y.win, y.how)
		local han
		for _, got in r and r.yaku or {} do
			if got.id == y.id then
				han = got.han
			end
		end
		check(`guide: example of {y.id}`, han, y.closed)
	end
	local seen = {}
	for _, l in Lessons.list do
		local q = l.quiz
		seen[l.id] = q
		if q.pick ~= "hand" then
			check(`guide: {l.id} has its answer`, q.pick[q.answer] ~= nil, true)
		end
		if q.hand and q.pick ~= "hand" then
			local waits = Shanten.waits(counts(q.hand), 0)
			for i, tile in q.pick do
				local wins = table.find(waits, Tiles.parse(tile)[1]) ~= nil
				check(`guide: {l.id} choice {tile}`, wins, i == q.answer)
			end
		end
	end
	for i, set in seen.sets.pick do
		check(`guide: {set} is a set`, isSet(set), i ~= seen.sets.answer)
	end
	for i, text in seen.yaku.pick do
		local r = score(text, "8p")
		check(`guide: {text} is tanyao`, r ~= nil and r.yaku[1].id == "tanyao", i == seen.yaku.answer)
	end
	check("guide: dora after 9", Tiles.doraOf(27), Tiles.parse(seen.score.pick[seen.score.answer])[1])
	local turn = counts(seen.turn.hand)
	local best, lowest = {}, 9
	for k = 1, 34 do
		if turn[k] > 0 then
			turn[k] -= 1
			local now = Shanten.of(turn, 0)
			turn[k] += 1
			if now < lowest then
				best, lowest = { k }, now
			elseif now == lowest then
				table.insert(best, k)
			end
		end
	end
	check("guide: the discard to teach", table.concat(best, ","), tostring(Tiles.parse(seen.turn.answer)[1]))
end

do -- the coach only ever suggests legal moves, for a whole game against itself
	local Coach = require("../src/shared/Coach")
	local why, asked, illegal = {}, 0, 0
	for game = 1, 30 do
		math.randomseed(game)
		local r = Round.new({ dealer = 1, random = math.random })
		for _ = 1, 400 do
			if r.phase == "over" then
				break
			end
			local moves = {}
			for s = 1, 4 do
				if r:legal(s) then
					local seats = {}
					for o = 1, 4 do
						seats[o] = {
							hand = o == s and r.hands[o] or nil,
							melds = r.melds[o],
							discards = r.discards[o],
							riichi = r.riichi[o] or false,
							wind = r:seatWind(o),
						}
					end
					moves[s] = Coach.advise({
						you = s,
						seats = seats,
						phase = r.phase,
						dora = r:doraIndicators(),
						legal = r:legal(s),
						claimTile = r.phase == "claim" and r.claim.tile or nil,
					})
				end
			end
			for s = 1, 4 do
				if moves[s] and r:legal(s) then
					asked += 1
					why[moves[s].why or "?"] = true
					if not r:apply(s, moves[s]) then
						illegal += 1
					end
				end
			end
		end
		check(`coach: game {game} ends`, r.phase, "over")
	end
	check("coach: illegal advice", illegal, 0)
	check("coach: unexplained advice", why["?"], nil)
	local list = {}
	for k in why do
		table.insert(list, k)
	end
	table.sort(list)
	print(`coach: {asked} pieces of advice, reasons: {table.concat(list, " ")}`)
end

print(`{passed} passed, {failed} failed`)
process.exit(failed > 0 and 1 or 0)
