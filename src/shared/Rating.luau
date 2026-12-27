-- Rating maths. Pure functions, so tests/rules can check them.
local Rating = {}

-- Placement matches move the rating fast, the top moves slowly.
function Rating.k(config, rating, played)
	if played < config.PLACEMENT then
		return config.RATING_K * 2
	end
	return rating >= config.RATING_K_TOP_FROM and config.RATING_K_TOP or config.RATING_K
end

-- Elo over every pair at the table. Bots count as one fixed, low rating, so beating them pays less and less
-- as a player climbs. ranking: seats from first to last; ratings and ks: by seat. Returns the change by seat.
function Rating.changes(ranking, ratings, ks)
	local place = {}
	for i, seat in ranking do
		place[seat] = i
	end
	local out = {}
	for s = 1, 4 do
		local sum = 0
		for o = 1, 4 do
			if o ~= s then
				sum += (place[s] < place[o] and 1 or 0) - 1 / (1 + 10 ^ ((ratings[o] - ratings[s]) / 400))
			end
		end
		out[s] = math.round(ks[s] * sum / 1.5)
	end
	return out
end

-- Splits a tier in three. Returns the division (3 lowest, 1 highest), the progress through it, and where it ends.
function Rating.division(rating, from, to)
	local width = (to - from) / 3
	local index = math.clamp(math.floor((rating - from) / width), 0, 2)
	local low = from + index * width
	return 3 - index, math.clamp((rating - low) / width, 0, 1), math.ceil(low + width)
end

return Rating
