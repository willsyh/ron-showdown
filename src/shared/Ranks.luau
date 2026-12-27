local Rating = require("./Rating")

local Ranks = {
	{ id = "bronze", min = 850, name = "Bronze", color = Color3.fromRGB(190, 128, 84) },
	{ id = "silver", min = 1100, name = "Silver", color = Color3.fromRGB(196, 206, 216) },
	{ id = "gold", min = 1250, name = "Gold", color = Color3.fromRGB(240, 190, 84) },
	{ id = "platinum", min = 1400, name = "Platinum", color = Color3.fromRGB(126, 220, 208) },
	{ id = "diamond", min = 1600, name = "Diamond", color = Color3.fromRGB(128, 178, 255) },
	{ id = "master", min = 1850, name = "Jade Master", color = Color3.fromRGB(94, 224, 150) },
}

local module = { list = Ranks }

function module.of(rating)
	local current, nextRank = Ranks[1], nil
	for _, r in Ranks do
		if rating >= r.min then
			current = r
		elseif not nextRank then
			nextRank = r
		end
	end
	return current, nextRank
end

local NUMERALS = { "I", "II", "III" }

-- Everything a screen shows about a rating: full name, colour, progress to the next step and the points it takes.
function module.describe(rating)
	local rank, nextRank = module.of(rating)
	if not nextRank then
		return { name = rank.name, color = rank.color, progress = 1, rank = rank }
	end
	local division, progress, goal = Rating.division(rating, rank.min, nextRank.min)
	return {
		name = rank.name .. " " .. NUMERALS[division],
		color = rank.color,
		progress = progress,
		left = goal - rating,
		nextName = division > 1 and rank.name .. " " .. NUMERALS[division - 1]
			or nextRank.name .. (nextRank == Ranks[#Ranks] and "" or " III"),
		rank = rank,
	}
end

return module
