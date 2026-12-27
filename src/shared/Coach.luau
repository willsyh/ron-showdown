-- Advice for beginners: what the bot would do in your seat, and why.
-- Works from the view the server sends, so it knows nothing that the player cannot see.

local Tiles = require("./Mahjong/Tiles")
local Shanten = require("./Mahjong/Shanten")
local Bot = require("./Mahjong/Bot")

local Coach = {}

-- The parts of a Round the bot looks at, filled from a view.
local function seatRound(v)
	local round = {
		phase = v.phase,
		roundWind = Tiles.EAST,
		hands = {},
		melds = {},
		discards = {},
		riichi = {},
		claim = v.claimTile and { tile = v.claimTile } or nil,
	}
	for s = 1, 4 do
		local seat = v.seats[s]
		round.hands[s] = seat.hand or {}
		round.melds[s] = seat.melds
		round.discards[s] = seat.discards
		round.riichi[s] = seat.riichi
	end
	function round.doraIndicators()
		return v.dora
	end
	function round.seatWind(_, s)
		return v.seats[s].wind
	end
	function round.legal()
		return v.legal
	end
	return round
end

local function lonely(counts, kind)
	local r = Tiles.rank(kind)
	if counts[kind] > 1 then
		return false
	end
	for d = -2, 2 do
		if d ~= 0 and r + d >= 1 and r + d <= 9 and counts[kind + d] > 0 then
			return false
		end
	end
	return true
end

local function whyDiscard(v, move, counts, melds)
	local me = v.seats[v.you]
	local kind = Tiles.kind(move.tile)
	if me.riichi then
		return "locked"
	end
	local after = table.clone(counts)
	after[kind] -= 1
	local steps = Shanten.of(after, melds)
	if move.riichi then
		return "riichi", steps
	end
	if Shanten.of(counts, melds) == -1 then
		return "noYaku", steps
	end
	if steps == 0 then
		return "ready", steps
	end
	for s = 1, 4 do
		if s ~= v.you and v.seats[s].riichi and steps >= 2 then
			return "danger", steps
		end
	end
	if kind >= 28 and counts[kind] == 1 then
		return "honor", steps
	elseif kind < 28 and lonely(counts, kind) then
		return "lonely", steps
	end
	return "best", steps
end

-- { type, tile, tiles, kind, riichi, why, steps }, or nil when there is nothing to decide.
-- steps: how many tiles the hand is away from being ready.
function Coach.advise(v)
	if not v.you or not v.legal then
		return nil
	end
	local move = Bot.choose(seatRound(v), v.you)
	if not move then
		return nil
	end
	local me = v.seats[v.you]
	local counts, melds = Tiles.counts(me.hand), #me.melds
	if move.type == "discard" then
		move.why, move.steps = whyDiscard(v, move, counts, melds)
	elseif move.type == "pon" or move.type == "chi" then
		local kind = Tiles.kind(v.claimTile)
		local value = kind >= 32 or kind == Tiles.EAST or kind == me.wind
		move.why = move.type == "pon" and value and "ponYaku" or "call"
	elseif move.type == "pass" then
		move.why = melds == 0 and "passClosed" or "pass"
	else
		move.why = move.type
	end
	return move
end

return Coach
