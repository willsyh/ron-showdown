-- An East-only match: four dealers, repeats while the dealer keeps winning or stays tenpai.

local Match = {}
Match.__index = Match

Match.START_SCORE = 25000

function Match.new(firstDealer)
	return setmetatable({
		firstDealer = firstDealer or 1,
		hand = 1, -- East 1 to East 4
		honba = 0,
		sticks = 0,
		scores = { Match.START_SCORE, Match.START_SCORE, Match.START_SCORE, Match.START_SCORE },
		over = false,
	}, Match)
end

function Match:dealer()
	return (self.firstDealer + self.hand - 2) % 4 + 1
end

-- Seats from first to last. Ties go to whoever sits closer to the first dealer.
function Match:ranking()
	local seats = { 1, 2, 3, 4 }
	table.sort(seats, function(a, b)
		if self.scores[a] ~= self.scores[b] then
			return self.scores[a] > self.scores[b]
		end
		return (a - self.firstDealer) % 4 < (b - self.firstDealer) % 4
	end)
	return seats
end

function Match:advance(result)
	local dealer = self:dealer()
	self.scores = table.clone(result.scores)
	self.sticks = result.sticks
	for s = 1, 4 do
		if self.scores[s] < 0 then
			self.over = true
		end
	end
	if self.hand == 4 and result.renchan and result.type ~= "abort" and self:ranking()[1] == dealer then
		self.over = true
	end
	if result.type == "win" and not result.dealerWon then
		self.honba = 0
	else
		self.honba += 1
	end
	if not result.renchan then
		self.hand += 1
		if self.hand > 4 then
			self.hand = 4
			self.over = true
		end
	end
	if self.over and self.sticks > 0 then
		self.scores[self:ranking()[1]] += self.sticks * 1000
		self.sticks = 0
	end
	return self.over
end

return Match
