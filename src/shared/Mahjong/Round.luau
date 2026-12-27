-- One hand of riichi mahjong as a pure state machine. No Roblox APIs, so it runs in tests.
-- Callers read `legal(seat)`, send one of those moves to `apply`, and drain `events`.

local Tiles = require("./Tiles")
local Shanten = require("./Shanten")
local Yaku = require("./Yaku")

local Round = {}
Round.__index = Round

local LIVE_END = 122
local DORA_AT = { 123, 125, 127, 129, 131 }
local PRIORITY = { pass = 0, chi = 1, pon = 2, minkan = 2, ron = 3 }

local function nextSeat(s)
	return s % 4 + 1
end

local function removeId(list, id)
	local i = table.find(list, id)
	if i then
		table.remove(list, i)
		return true
	end
	return false
end

-- opts: dealer, roundWind, honba, sticks, scores, random(n) -> 1..n, wall (tests only)
function Round.new(opts)
	local self = setmetatable({}, Round)
	self.dealer = opts.dealer
	self.roundWind = opts.roundWind or Tiles.EAST
	self.honba = opts.honba or 0
	self.sticks = opts.sticks or 0
	self.scores = table.clone(opts.scores or { 25000, 25000, 25000, 25000 })
	local wall = opts.wall
	if not wall then
		wall = table.create(136)
		for i = 1, 136 do
			wall[i] = i
		end
		for i = 136, 2, -1 do
			local j = opts.random(i)
			wall[i], wall[j] = wall[j], wall[i]
		end
	end
	self.wall = wall
	self.cursor = 1
	self.kans = 0
	self.kanSeats = {}
	self.hands, self.melds, self.discards, self.waits = {}, {}, {}, {}
	self.riichi, self.doubleRiichi, self.ippatsu = {}, {}, {}
	self.tempFuriten, self.riichiFuriten = {}, {}
	self.untouched = true -- nobody has called yet
	self.events = {}
	self.forbidden = {}
	for s = 1, 4 do
		self.hands[s] = {}
		self.melds[s] = {}
		self.discards[s] = {}
		self.waits[s] = {}
	end
	-- Three passes of four tiles, then one each.
	for i = 0, 51 do
		local turn = i < 48 and i // 4 or i
		table.insert(self.hands[(self.dealer - 1 + turn) % 4 + 1], wall[i + 1])
	end
	self.cursor = 53
	for s = 1, 4 do
		Tiles.sort(self.hands[s])
		self:_updateWaits(s)
	end
	self:_emit({ type = "deal" })
	self:_draw(self.dealer, false)
	return self
end

function Round:_emit(e)
	table.insert(self.events, e)
end

function Round:drain()
	local e = self.events
	self.events = {}
	return e
end

function Round:seatWind(seat)
	return Tiles.EAST + (seat - self.dealer) % 4
end

function Round:wallLeft()
	return LIVE_END - self.kans - self.cursor + 1
end

function Round:doraIndicators()
	local out = {}
	for i = 1, math.min(self.kans + 1, 5) do
		table.insert(out, self.wall[DORA_AT[i]])
	end
	return out
end

function Round:uraIndicators()
	local out = {}
	for i = 1, math.min(self.kans + 1, 5) do
		table.insert(out, self.wall[DORA_AT[i] + 1])
	end
	return out
end

function Round:isClosed(seat)
	for _, m in self.melds[seat] do
		if m.type ~= "ankan" then
			return false
		end
	end
	return true
end

function Round:_meldCounts(seat)
	local c = table.create(34, 0)
	for _, m in self.melds[seat] do
		for _, id in m.tiles do
			local k = Tiles.kind(id)
			c[k] += 1
		end
	end
	return c
end

function Round:_updateWaits(seat)
	self.waits[seat] =
		Shanten.waits(Tiles.counts(self.hands[seat]), #self.melds[seat], self:_meldCounts(seat))
end

function Round:isFuriten(seat)
	if self.riichiFuriten[seat] or self.tempFuriten[seat] then
		return true
	end
	for _, d in self.discards[seat] do
		if table.find(self.waits[seat], Tiles.kind(d.tile)) then
			return true
		end
	end
	return false
end

local function countMatching(ids, indicators)
	local n = 0
	for _, ind in indicators do
		local target = Tiles.doraOf(Tiles.kind(ind))
		for _, id in ids do
			if Tiles.kind(id) == target then
				n += 1
			end
		end
	end
	return n
end

-- Scores the hand `seat` would win with `tile`. nil when it has no yaku.
function Round:evaluate(seat, tile, tsumo, chankan)
	local ids = table.clone(self.hands[seat])
	if not tsumo then
		table.insert(ids, tile)
	end
	local counts = Tiles.counts(ids)
	if Shanten.of(counts, #self.melds[seat]) ~= -1 then
		return nil
	end
	for _, m in self.melds[seat] do
		table.move(m.tiles, 1, #m.tiles, #ids + 1, ids)
	end
	local red = 0
	for _, id in ids do
		if Tiles.isRed(id) then
			red += 1
		end
	end
	return Yaku.evaluate({
		counts = counts,
		melds = self.melds[seat],
		winKind = Tiles.kind(tile),
		tsumo = tsumo,
		seatWind = self:seatWind(seat),
		roundWind = self.roundWind,
		riichi = self.riichi[seat],
		doubleRiichi = self.doubleRiichi[seat],
		ippatsu = self.ippatsu[seat],
		lastTile = self:wallLeft() == 0,
		rinshan = tsumo and self.rinshan,
		chankan = chankan,
		firstTurn = tsumo and self.untouched and #self.discards[seat] == 0,
		dora = countMatching(ids, self:doraIndicators()),
		red = red,
		ura = self.riichi[seat] and countMatching(ids, self:uraIndicators()) or 0,
	})
end

function Round:_draw(seat, rinshan)
	local tile
	if rinshan then
		-- The four replacement tiles sit at the very end of the wall.
		tile = self.wall[137 - self.kans]
	else
		tile = self.wall[self.cursor]
		self.cursor += 1
	end
	table.insert(self.hands[seat], tile)
	self.turn = seat
	self.phase = "turn"
	self.drawn = tile
	self.rinshan = rinshan
	self.forbidden = {}
	self.tempFuriten[seat] = false
	self:_emit({ type = "draw", seat = seat, tile = tile, rinshan = rinshan })
end

-- Tiles whose discard leaves the hand tenpai.
function Round:riichiDiscards(seat)
	local out = {}
	local hand = self.hands[seat]
	local counts = Tiles.counts(hand)
	local melds, meldCounts = #self.melds[seat], self:_meldCounts(seat)
	if Shanten.of(counts, melds) > 0 then
		return out
	end
	local verdict = {}
	for _, id in hand do
		local k = Tiles.kind(id)
		if verdict[k] == nil then
			counts[k] -= 1
			verdict[k] = #Shanten.waits(counts, melds, meldCounts) > 0
			counts[k] += 1
		end
		if verdict[k] then
			table.insert(out, id)
		end
	end
	return out
end

local function sameSet(a, b)
	if #a ~= #b then
		return false
	end
	for _, v in a do
		if not table.find(b, v) then
			return false
		end
	end
	return true
end

function Round:_turnOptions(seat)
	local hand = self.hands[seat]
	local opts = { discards = {}, riichi = {}, ankan = {}, kakan = {}, tsumo = false, kyuushu = false }
	if self.riichi[seat] then
		opts.discards = { self.drawn }
	else
		for _, id in hand do
			if not self.forbidden[Tiles.kind(id)] then
				table.insert(opts.discards, id)
			end
		end
		if #opts.discards == 0 then
			opts.discards = table.clone(hand)
		end
	end
	if not self.drawn then
		return opts
	end
	local counts = Tiles.counts(hand)
	opts.tsumo = self:evaluate(seat, self.drawn, true) ~= nil
	if
		not self.riichi[seat]
		and self:isClosed(seat)
		and self.scores[seat] >= 1000
		and self:wallLeft() >= 4
	then
		opts.riichi = self:riichiDiscards(seat)
	end
	if self:wallLeft() > 0 and self.kans < 4 then
		for k = 1, 34 do
			if counts[k] == 4 then
				if not self.riichi[seat] then
					table.insert(opts.ankan, k)
				elseif k == Tiles.kind(self.drawn) then
					-- After riichi a kan must not change the waits.
					counts[k] = 0
					local after = Shanten.waits(counts, #self.melds[seat] + 1, self:_meldCounts(seat))
					counts[k] = 4
					if sameSet(after, self.waits[seat]) then
						table.insert(opts.ankan, k)
					end
				end
			end
		end
		for _, m in self.melds[seat] do
			if m.type == "pon" then
				for _, id in hand do
					if Tiles.kind(id) == m.kind then
						table.insert(opts.kakan, id)
					end
				end
			end
		end
	end
	if self.untouched and #self.discards[seat] == 0 then
		local kinds = 0
		for k = 1, 34 do
			if counts[k] > 0 and Tiles.isYaochu(k) then
				kinds += 1
			end
		end
		opts.kyuushu = kinds >= 9
	end
	return opts
end

-- Two tiles of a kind, both with and without the red five when that is a real choice.
local function pickPairs(hand, kind)
	local ids = {}
	for _, id in hand do
		if Tiles.kind(id) == kind then
			table.insert(ids, id)
		end
	end
	if #ids < 2 then
		return {}
	end
	table.sort(ids, function(a, b)
		local ra, rb = Tiles.isRed(a), Tiles.isRed(b)
		if ra ~= rb then
			return ra
		end
		return a < b
	end)
	local out = { { ids[1], ids[2] } }
	if #ids >= 3 and Tiles.isRed(ids[1]) then
		table.insert(out, { ids[2], ids[3] })
	end
	return out
end

local function pickVariants(hand, kind)
	local plain, red
	for _, id in hand do
		if Tiles.kind(id) == kind then
			if Tiles.isRed(id) then
				red = id
			else
				plain = plain or id
			end
		end
	end
	local out = {}
	if red then
		table.insert(out, red)
	end
	if plain then
		table.insert(out, plain)
	end
	return out
end

local function kuikae(kind, tiles)
	-- Forbids handing back the tile just claimed, or the one on the far side of the same run.
	local f = { [kind] = true }
	if tiles then
		local a, b = Tiles.kind(tiles[1]), Tiles.kind(tiles[2])
		local lo, hi = math.min(a, b), math.max(a, b)
		if hi - lo == 1 then
			if kind < lo and Tiles.rank(hi) < 9 then
				f[hi + 1] = true
			elseif kind > hi and Tiles.rank(lo) > 1 then
				f[lo - 1] = true
			end
		end
	end
	return f
end

local function hasLegalDiscard(hand, used, forbidden)
	for _, id in hand do
		if not table.find(used, id) and not forbidden[Tiles.kind(id)] then
			return true
		end
	end
	return false
end

function Round:_openClaims(tile, from, chankan)
	local kind = Tiles.kind(tile)
	local claims, any = {}, false
	for off = 1, 3 do
		local s = (from - 1 + off) % 4 + 1
		local o = { ron = false, pon = {}, chi = {}, minkan = false }
		local offered = false
		if table.find(self.waits[s], kind) and not self:isFuriten(s) then
			if self:evaluate(s, tile, false, chankan) then
				o.ron = true
				offered = true
			end
		end
		if not chankan and not self.riichi[s] and self:wallLeft() > 0 then
			local hand = self.hands[s]
			for _, pair in pickPairs(hand, kind) do
				if hasLegalDiscard(hand, pair, { [kind] = true }) then
					table.insert(o.pon, pair)
					offered = true
				end
			end
			if self.kans < 4 and Tiles.counts(hand)[kind] == 3 then
				o.minkan = true
				offered = true
			end
			if off == 1 and kind < 28 then
				local r = Tiles.rank(kind)
				for _, d in { { -2, -1 }, { -1, 1 }, { 1, 2 } } do
					if r + d[1] >= 1 and r + d[2] <= 9 then
						for _, a in pickVariants(hand, kind + d[1]) do
							for _, b in pickVariants(hand, kind + d[2]) do
								local pair = { a, b }
								if hasLegalDiscard(hand, pair, kuikae(kind, pair)) then
									table.insert(o.chi, pair)
									offered = true
								end
							end
						end
					end
				end
			end
		end
		if offered then
			claims[s] = o
			any = true
		end
	end
	self.claim = { tile = tile, from = from, chankan = chankan, options = claims, answers = {} }
	self.phase = "claim"
	if not any then
		self:_resolveClaims()
	end
end

-- What a seat may do right now, or nil when it has nothing to decide.
function Round:legal(seat)
	if self.phase == "turn" and self.turn == seat then
		if self._optsFor ~= seat or self._optsTile ~= self.drawn or self._optsSize ~= #self.hands[seat] then
			self._opts = self:_turnOptions(seat)
			self._optsFor, self._optsTile, self._optsSize = seat, self.drawn, #self.hands[seat]
		end
		return self._opts
	elseif self.phase == "claim" and not self.claim.answers[seat] then
		return self.claim.options[seat]
	end
	return nil
end

local function findPair(list, wanted)
	if type(wanted) ~= "table" then
		return nil
	end
	for _, p in list do
		if (p[1] == wanted[1] and p[2] == wanted[2]) or (p[1] == wanted[2] and p[2] == wanted[1]) then
			return p
		end
	end
	return nil
end

-- Returns true when the move was legal and has been played.
function Round:apply(seat, move)
	local o = self:legal(seat)
	if not o or type(move) ~= "table" then
		return false
	end
	if self.phase == "claim" then
		local answer
		if move.type == "pass" then
			answer = { type = "pass" }
		elseif move.type == "ron" and o.ron then
			answer = { type = "ron" }
		elseif move.type == "minkan" and o.minkan then
			answer = { type = "minkan" }
		elseif move.type == "pon" or move.type == "chi" then
			local pair = findPair(o[move.type], move.tiles)
			if pair then
				answer = { type = move.type, tiles = pair }
			end
		end
		if not answer then
			return false
		end
		self.claim.answers[seat] = answer
		self:_tryResolve()
		return true
	end

	self._optsFor = nil
	if move.type == "discard" then
		local declare = move.riichi == true
		if not table.find(declare and o.riichi or o.discards, move.tile) then
			return false
		end
		self:_discard(seat, move.tile, declare)
		return true
	elseif move.type == "tsumo" and o.tsumo then
		self:_win({ { seat = seat, tile = self.drawn } }, nil)
		return true
	elseif move.type == "ankan" and table.find(o.ankan, move.kind) then
		local tiles = {}
		for i = #self.hands[seat], 1, -1 do
			if Tiles.kind(self.hands[seat][i]) == move.kind then
				table.insert(tiles, table.remove(self.hands[seat], i))
			end
		end
		self:_addKan(seat, { type = "ankan", kind = move.kind, tiles = tiles })
		self:_draw(seat, true)
		return true
	elseif move.type == "kakan" and table.find(o.kakan, move.tile) then
		self.kakan = { seat = seat, tile = move.tile }
		self:_openClaims(move.tile, seat, true)
		return true
	elseif move.type == "kyuushu" and o.kyuushu then
		self:_finish({
			type = "abort",
			reason = "kyuushu",
			seat = seat,
			deltas = { 0, 0, 0, 0 },
			renchan = true,
		})
		return true
	end
	return false
end

function Round:_addKan(seat, meld)
	table.insert(self.melds[seat], meld)
	self.kans += 1
	self.kanSeats[seat] = true
	self:_breakTurn()
	self:_emit({ type = "call", seat = seat, call = meld.type, meld = meld })
	self:_emit({ type = "dora", tile = self.wall[DORA_AT[self.kans + 1]] })
end

function Round:_breakTurn()
	self.untouched = false
	self.ippatsu = {}
end

function Round:_discard(seat, tile, declare)
	local tsumogiri = tile == self.drawn
	removeId(self.hands[seat], tile)
	Tiles.sort(self.hands[seat])
	self.ippatsu[seat] = false
	local entry = { tile = tile, riichi = declare or nil, tsumogiri = tsumogiri or nil }
	table.insert(self.discards[seat], entry)
	self.drawn = nil
	self.rinshan = false
	self.forbidden = {}
	if not self.riichi[seat] then
		self:_updateWaits(seat)
	end
	self.pendingRiichi = declare and seat or nil
	self:_emit({ type = "discard", seat = seat, tile = tile, riichi = declare, tsumogiri = tsumogiri })
	self:_openClaims(tile, seat, false)
end

function Round:_tryResolve()
	local best, open = -1, -1
	for s, o in self.claim.options do
		local a = self.claim.answers[s]
		if a then
			best = math.max(best, PRIORITY[a.type])
		else
			local top = 1
			if o.ron then
				top = 3
			elseif #o.pon > 0 or o.minkan then
				top = 2
			end
			open = math.max(open, top)
		end
	end
	-- Wait only for seats that could still outrank, or share, the best answer.
	if open < best or open == -1 then
		self:_resolveClaims()
	end
end

function Round:_acceptRiichi()
	local s = self.pendingRiichi
	if not s then
		return
	end
	self.pendingRiichi = nil
	self.riichi[s] = true
	self.ippatsu[s] = true
	if self.untouched and #self.discards[s] == 1 then
		self.doubleRiichi[s] = true
	end
	self.scores[s] -= 1000
	self.sticks += 1
	self:_emit({ type = "riichi", seat = s })
end

function Round:_resolveClaims()
	local c = self.claim
	local kind = Tiles.kind(c.tile)
	local winners, call = {}, nil
	for off = 1, 3 do
		local s = (c.from - 1 + off) % 4 + 1
		local a = c.answers[s]
		if a and a.type == "ron" then
			table.insert(winners, { seat = s, tile = c.tile })
		elseif a and a.type ~= "pass" then
			if not call or PRIORITY[a.type] > PRIORITY[call.type] then
				call = { type = a.type, seat = s, tiles = a.tiles }
			end
		end
	end
	if #winners > 0 then
		self.pendingRiichi = nil
		self:_win(winners, c.from, c.chankan)
		return
	end

	for s = 1, 4 do
		if s ~= c.from and table.find(self.waits[s], kind) then
			self.tempFuriten[s] = true
			if self.riichi[s] then
				self.riichiFuriten[s] = true
			end
		end
	end
	self.claim = nil

	if c.chankan then
		local seat = c.from
		removeId(self.hands[seat], c.tile)
		for i, m in self.melds[seat] do
			if m.type == "pon" and m.kind == kind then
				local upgraded = {
					type = "kakan",
					kind = kind,
					tiles = table.clone(m.tiles),
					from = m.from,
					called = m.called,
				}
				table.insert(upgraded.tiles, c.tile)
				table.remove(self.melds[seat], i)
				self.kakan = nil
				self:_addKan(seat, upgraded)
				break
			end
		end
		self:_draw(seat, true)
		return
	end

	self:_acceptRiichi()
	if call then
		self:_call(call, c)
		return
	end
	if self.kans == 4 then
		local owners = 0
		for _ in self.kanSeats do
			owners += 1
		end
		if owners > 1 then
			self:_finish({ type = "abort", reason = "fourKans", deltas = { 0, 0, 0, 0 }, renchan = true })
			return
		end
	end
	if self:wallLeft() <= 0 then
		self:_exhaust()
		return
	end
	self:_draw(nextSeat(c.from), false)
end

function Round:_call(call, c)
	local seat, kind = call.seat, Tiles.kind(c.tile)
	local pond = self.discards[c.from]
	pond[#pond].calledBy = seat
	local tiles = call.tiles
	if call.type == "minkan" then
		tiles = {}
		for _, id in self.hands[seat] do
			if Tiles.kind(id) == kind then
				table.insert(tiles, id)
			end
		end
	end
	local all = { c.tile }
	local lowest = kind
	for _, id in tiles do
		removeId(self.hands[seat], id)
		table.insert(all, id)
		lowest = math.min(lowest, Tiles.kind(id))
	end
	local meld = { type = call.type, kind = lowest, tiles = all, from = c.from, called = c.tile }
	if call.type == "minkan" then
		self:_addKan(seat, meld)
		self:_draw(seat, true)
		return
	end
	table.insert(self.melds[seat], meld)
	self:_breakTurn()
	self:_emit({ type = "call", seat = seat, call = call.type, meld = meld })
	self.turn = seat
	self.phase = "turn"
	self.drawn = nil
	self.rinshan = false
	self.tempFuriten[seat] = false
	self.forbidden = kuikae(kind, call.type == "chi" and call.tiles or nil)
end

function Round:_win(winners, from, chankan)
	local deltas = { 0, 0, 0, 0 }
	local wins = {}
	local dealerWon = false
	for i, w in winners do
		local result = self:evaluate(w.seat, w.tile, from == nil, chankan)
		-- Honba and riichi sticks go to the winner closest to the discarder.
		local d = Yaku.payments(result.base, w.seat, from, self.dealer, i == 1 and self.honba or 0)
		local gained = d[w.seat]
		if i == 1 then
			d[w.seat] += self.sticks * 1000
		end
		for s = 1, 4 do
			deltas[s] += d[s]
		end
		dealerWon = dealerWon or w.seat == self.dealer
		local hand = table.clone(self.hands[w.seat])
		if from == nil then
			removeId(hand, w.tile)
		end
		Tiles.sort(hand)
		table.insert(wins, {
			seat = w.seat,
			from = from,
			tile = w.tile,
			hand = hand,
			melds = self.melds[w.seat],
			result = result,
			points = gained,
			deltas = d,
			ura = self.riichi[w.seat] and self:uraIndicators() or nil,
		})
	end
	self.sticks = 0
	self:_finish({ type = "win", wins = wins, deltas = deltas, renchan = dealerWon, dealerWon = dealerWon })
end

function Round:_exhaust()
	local tenpai, n = {}, 0
	local reveal = {}
	for s = 1, 4 do
		if #self.waits[s] > 0 then
			tenpai[s] = true
			n += 1
			reveal[s] = table.clone(self.hands[s])
		else
			tenpai[s] = false
			reveal[s] = false
		end
	end
	local deltas = { 0, 0, 0, 0 }
	if n > 0 and n < 4 then
		for s = 1, 4 do
			deltas[s] = tenpai[s] and 3000 // n or -(3000 // (4 - n))
		end
	end
	self:_finish({
		type = "draw",
		tenpai = tenpai,
		hands = reveal,
		deltas = deltas,
		renchan = tenpai[self.dealer],
	})
end

function Round:_finish(result)
	self.phase = "over"
	for s = 1, 4 do
		self.scores[s] += result.deltas[s]
	end
	result.scores = table.clone(self.scores)
	result.sticks = self.sticks
	self.result = result
	self:_emit({ type = "over", result = result })
end

return Round
