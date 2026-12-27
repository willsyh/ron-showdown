-- Plays a seat using only what that seat can see.

local Tiles = require("./Tiles")
local Shanten = require("./Shanten")

local Bot = {}

local function visibleCounts(round, seat)
	local seen = Tiles.counts(round.hands[seat])
	local function add(id)
		local k = Tiles.kind(id)
		seen[k] += 1
	end
	for s = 1, 4 do
		for _, d in round.discards[s] do
			if not d.calledBy then
				add(d.tile)
			end
		end
		for _, m in round.melds[s] do
			for _, id in m.tiles do
				add(id)
			end
		end
	end
	for _, id in round:doraIndicators() do
		add(id)
	end
	return seen
end

local function doraKinds(round)
	local out = {}
	for _, id in round:doraIndicators() do
		out[Tiles.doraOf(Tiles.kind(id))] = true
	end
	return out
end

-- 0 is safe, higher is riskier, against every seat in riichi.
local function danger(round, seat, kind, seen)
	local worst = 0
	for s = 1, 4 do
		if s ~= seat and round.riichi[s] then
			local own = {}
			for _, d in round.discards[s] do
				own[Tiles.kind(d.tile)] = true
			end
			local risk
			if own[kind] then
				risk = 0
			elseif kind >= 28 then
				risk = math.max(0, 3 - seen[kind]) * 2 + 1
			else
				local r = Tiles.rank(kind)
				local low = r <= 3 or own[kind - 3]
				local high = r >= 7 or own[kind + 3]
				if low and high then
					risk = (r == 1 or r == 9) and 2 or 4
				else
					risk = (r == 1 or r == 9) and 6 or (r == 2 or r == 8) and 8 or 11
				end
			end
			worst = math.max(worst, risk)
		end
	end
	return worst
end

local function yakuhai(round, seat, kind)
	return kind >= 32 or kind == round.roundWind or kind == round:seatWind(seat)
end

function Bot.bestDiscard(round, seat, choices)
	local hand = round.hands[seat]
	local counts = Tiles.counts(hand)
	local melds = #round.melds[seat]
	local seen = visibleCounts(round, seat)
	local dora = doraKinds(round)

	local shantenAfter, lowest = {}, 99
	for _, id in choices do
		local k = Tiles.kind(id)
		if not shantenAfter[k] then
			counts[k] -= 1
			shantenAfter[k] = Shanten.of(counts, melds)
			counts[k] += 1
			lowest = math.min(lowest, shantenAfter[k])
		end
	end

	local threatened = false
	for s = 1, 4 do
		threatened = threatened or (s ~= seat and round.riichi[s] == true)
	end
	local folding = threatened and lowest >= 2

	local best, bestScore = choices[1], -math.huge
	local cache = {}
	for _, id in choices do
		local k = Tiles.kind(id)
		local score = cache[k]
		if not score then
			score = -1000 * shantenAfter[k]
			if shantenAfter[k] == lowest and not folding then
				counts[k] -= 1
				local tiles = 0
				for _, w in (Shanten.improving(counts, melds, lowest)) do
					tiles += 4 - seen[w]
				end
				counts[k] += 1
				score += tiles * 10
			end
			if dora[k] then
				score -= 25
			end
			if k >= 28 then
				score += counts[k] == 1 and (yakuhai(round, seat, k) and 2 or 6) or 0
			else
				score += math.abs(Tiles.rank(k) - 5)
			end
			if threatened then
				score -= danger(round, seat, k, seen) * (folding and 2000 or lowest == 1 and 14 or 4)
			end
			cache[k] = score
		end
		if Tiles.isRed(id) then
			score -= 30
		end
		if score > bestScore then
			best, bestScore = id, score
		end
	end
	return best
end

-- Would the hand still have a yaku after calling? Only simple, reliable plans count.
local function openPlan(round, seat, kind, used)
	if used == "pon" and yakuhai(round, seat, kind) then
		return true
	end
	for _, m in round.melds[seat] do
		if m.type ~= "chi" and yakuhai(round, seat, m.kind) then
			return true
		end
	end
	local outer = Tiles.isYaochu(kind) and 1 or 0
	for _, m in round.melds[seat] do
		for _, id in m.tiles do
			if Tiles.isYaochu(Tiles.kind(id)) then
				return false
			end
		end
	end
	if outer > 0 then
		return false
	end
	local n = 0
	for _, id in round.hands[seat] do
		if Tiles.isYaochu(Tiles.kind(id)) then
			n += 1
		end
	end
	return n <= 2
end

function Bot.choose(round, seat)
	local o = round:legal(seat)
	if not o then
		return nil
	end
	if round.phase == "claim" then
		if o.ron then
			return { type = "ron" }
		end
		local threatened = false
		for s = 1, 4 do
			threatened = threatened or (s ~= seat and round.riichi[s] == true)
		end
		local counts = Tiles.counts(round.hands[seat])
		local melds = #round.melds[seat]
		local now = Shanten.of(counts, melds)
		if threatened and now >= 2 then
			return { type = "pass" }
		end
		local kind = Tiles.kind(round.claim.tile)
		for _, name in { "pon", "chi" } do
			if openPlan(round, seat, kind, name) then
				for _, pair in o[name] do
					local a, b = Tiles.kind(pair[1]), Tiles.kind(pair[2])
					local clean = (not Tiles.isYaochu(a) and not Tiles.isYaochu(b))
						or yakuhai(round, seat, kind)
					counts[a] -= 1
					counts[b] -= 1
					local after = Shanten.of(counts, melds + 1)
					counts[a] += 1
					counts[b] += 1
					if clean and after < now then
						return { type = name, tiles = pair }
					end
				end
			end
		end
		return { type = "pass" }
	end

	if o.tsumo then
		return { type = "tsumo" }
	end
	if o.kyuushu and Shanten.thirteenOrphans(Tiles.counts(round.hands[seat])) > 3 then
		return { type = "kyuushu" }
	end
	if #o.riichi > 0 then
		return { type = "discard", tile = Bot.bestDiscard(round, seat, o.riichi), riichi = true }
	end
	for _, k in o.ankan do
		local counts = Tiles.counts(round.hands[seat])
		local before = Shanten.of(counts, #round.melds[seat])
		counts[k] = 0
		if Shanten.of(counts, #round.melds[seat] + 1) <= before then
			return { type = "ankan", kind = k }
		end
	end
	return { type = "discard", tile = Bot.bestDiscard(round, seat, o.discards) }
end

return Bot
