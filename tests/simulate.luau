-- lune run tests/simulate [seed] [matches] : bots play whole matches while invariants are checked.
local process = require("@lune/process")
local Tiles = require("../src/shared/Mahjong/Tiles")
local Round = require("../src/shared/Mahjong/Round")
local Match = require("../src/shared/Mahjong/Match")
local Bot = require("../src/shared/Mahjong/Bot")

local seed = tonumber(process.args[1]) or 1
local matches = tonumber(process.args[2]) or 20
local rng = Random and Random.new(seed)
math.randomseed(seed)
local function random(n)
	return rng and rng:NextInteger(1, n) or math.random(1, n)
end

local stats =
	{ rounds = 0, win = 0, tsumo = 0, draw = 0, abort = 0, riichi = 0, call = 0, moves = 0, slowest = 0 }
local yakuSeen = {}

local function checkTiles(r)
	local seen, n = {}, 0
	local function add(id)
		assert(not seen[id], "tile appears twice: " .. id)
		seen[id] = true
		n += 1
	end
	for s = 1, 4 do
		for _, id in r.hands[s] do
			add(id)
		end
		local holds = #r.hands[s] + 3 * #r.melds[s]
		local acting = r.phase == "turn" and r.turn == s
		assert(holds == 13 or (acting and holds == 14), `seat {s} holds {holds} in {r.phase}`)
		for _, m in r.melds[s] do
			for _, id in m.tiles do
				add(id)
			end
		end
		for _, d in r.discards[s] do
			if not d.calledBy then
				add(d.tile)
			end
		end
	end
	assert(n == r.cursor - 1 + r.kans, `tile count {n} vs {r.cursor - 1 + r.kans}`)
	assert(r:wallLeft() >= 0, "wall overdrawn")
end

for _ = 1, matches do
	local m = Match.new(random(4))
	local guard = 0
	repeat
		guard += 1
		assert(guard < 60, "match never ends")
		local r = Round.new({
			dealer = m:dealer(),
			honba = m.honba,
			sticks = m.sticks,
			scores = m.scores,
			random = random,
		})
		stats.rounds += 1
		local steps = 0
		while r.phase ~= "over" do
			steps += 1
			assert(steps < 900, "round never ends")
			local acted = false
			for s = 1, 4 do
				if r.phase ~= "over" and r:legal(s) then
					local t = os.clock()
					local move = Bot.choose(r, s)
					stats.slowest = math.max(stats.slowest, os.clock() - t)
					assert(r:apply(s, move), "bot made an illegal move: " .. tostring(move and move.type))
					stats.moves += 1
					acted = true
				end
			end
			assert(acted, "nobody can act in phase " .. r.phase)
			if r.phase ~= "over" then
				checkTiles(r)
			end
		end
		for _, e in r:drain() do
			if
				stats[e.type]
				and type(stats[e.type]) == "number"
				and (e.type == "riichi" or e.type == "call")
			then
				stats[e.type] += 1
			end
		end
		local res = r.result
		stats[res.type] += 1
		if res.type == "win" then
			if not res.wins[1].from then
				stats.tsumo += 1
			end
			for _, w in res.wins do
				for _, y in w.result.yaku do
					yakuSeen[y.id] = (yakuSeen[y.id] or 0) + 1
				end
			end
		end
		local total = r.sticks * 1000
		for s = 1, 4 do
			total += r.scores[s]
		end
		assert(total == 100000, "points not conserved: " .. total)
	until m:advance(res)
	local total = 0
	for s = 1, 4 do
		total += m.scores[s]
	end
	assert(total == 100000, "match points not conserved")
end

local names = {}
for id, n in yakuSeen do
	table.insert(names, `{id}={n}`)
end
table.sort(names)
print(
	`seed {seed}: {matches} matches, {stats.rounds} rounds, win {stats.win} (tsumo {stats.tsumo}), draw {stats.draw}, abort {stats.abort}, riichi {stats.riichi}, calls {stats.call}, moves {stats.moves}, slowest bot move {math.floor(
		stats.slowest * 1e5
	) / 100}ms`
)
print("  " .. table.concat(names, " "))
