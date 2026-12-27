-- The ladder: the world list from the data store with everyone here merged in at their live rating.
-- Shown on the hall's wall and sent to players who open it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Ranks = require(Shared.Ranks)
local DataService = require("./DataService")

local Leaderboard = {}
local names = {}
local world -- { [userId] = rating }, or nil while the store cannot be read

local function learnNames(ids)
	local missing = {}
	for _, id in ids do
		if not names[id] and id > 0 then
			table.insert(missing, id)
		end
	end
	if #missing > 0 then
		local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, missing)
		for _, info in ok and infos or {} do
			names[info.Id] = info.DisplayName
		end
	end
end

local function refresh()
	local top = DataService.top(Config.LADDER_SIZE)
	if not top then
		return
	end
	local out, ids = {}, {}
	for _, e in top do
		local id = tonumber(e.key)
		if id then
			out[id] = e.value
			table.insert(ids, id)
		end
	end
	learnNames(ids)
	world = out
end

local function compile()
	local ratings = world and table.clone(world) or {}
	for _, player in Players:GetPlayers() do
		local p = DataService.get(player)
		names[player.UserId] = player.DisplayName
		if p and p.ranked >= Config.PLACEMENT then
			ratings[player.UserId] = p.rating
		end
	end
	local list = {}
	for id, rating in ratings do
		table.insert(list, { userId = id, name = names[id] or "?", rating = rating })
	end
	table.sort(list, function(a, b)
		if a.rating ~= b.rating then
			return a.rating > b.rating
		end
		return a.userId < b.userId
	end)
	for i = #list, Config.LADDER_SIZE + 1, -1 do
		list[i] = nil
	end
	return list
end

local function paintBoard(board)
	local gui = board:FindFirstChildOfClass("SurfaceGui")
	gui:ClearAllChildren()
	local gold, paper = Color3.fromRGB(255, 214, 132), Color3.fromRGB(240, 226, 206)
	local function add(class, props)
		local o = Instance.new(class)
		o.BorderSizePixel = 0
		if class == "TextLabel" then
			o.BackgroundTransparency = 1
			o.TextScaled = true
			o.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
			o.TextColor3 = paper
		end
		for k, v in props do
			o[k] = v
		end
		return o
	end
	local title = add("TextLabel", {
		Position = UDim2.fromScale(0.05, 0.035),
		Size = UDim2.fromScale(0.9, 0.12),
		FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
		TextColor3 = gold,
		Parent = gui,
	})
	local empty = add("TextLabel", {
		Position = UDim2.fromScale(0.1, 0.42),
		Size = UDim2.fromScale(0.8, 0.09),
		Text = `Selesaikan {Config.PLACEMENT} match Rank untuk masuk papan`,
		Parent = gui,
	})
	local rows = {}
	for i = 1, 8 do
		local row = add("Frame", {
			Position = UDim2.fromScale(0.04, 0.18 + (i - 1) * 0.099),
			Size = UDim2.fromScale(0.92, 0.09),
			BackgroundColor3 = Color3.fromRGB(70, 34, 32),
			BackgroundTransparency = i <= 3 and 0.35 or 0.8,
			Parent = gui,
		})
		local function text(x, width, align)
			return add("TextLabel", {
				Position = UDim2.fromScale(x, 0.12),
				Size = UDim2.fromScale(width, 0.76),
				TextXAlignment = align or Enum.TextXAlignment.Left,
				Parent = row,
			})
		end
		local place = text(0.01, 0.06, Enum.TextXAlignment.Center)
		place.Text, place.TextColor3 = tostring(i), i <= 3 and gold or paper
		local face = add("ImageLabel", {
			Position = UDim2.fromScale(0.085, 0.06),
			Size = UDim2.fromScale(0.88, 0.88),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			BackgroundTransparency = 1,
			Parent = row,
		})
		rows[i] = {
			frame = row,
			face = face,
			name = text(0.15, 0.42),
			rank = text(0.59, 0.24),
			rating = text(0.84, 0.14, Enum.TextXAlignment.Right),
		}
	end
	return function()
		local list = compile()
		title.Text = world and "PERINGKAT DUNIA" or "PERINGKAT SERVER INI"
		empty.Visible = #list == 0
		for i, row in rows do
			local e = list[i]
			row.frame.Visible = e ~= nil
			if e then
				local rank = Ranks.describe(e.rating)
				row.name.Text, row.rating.Text = e.name, tostring(e.rating)
				row.rank.Text, row.rank.TextColor3 = rank.name, rank.color
				row.face.Image = e.userId > 0 and `rbxthumb://type=AvatarHeadShot&id={e.userId}&w=150&h=150`
					or ""
			end
		end
	end
end

function Leaderboard.start(board)
	local paint = paintBoard(board)
	task.spawn(function()
		while true do
			refresh()
			for _ = 1, 9 do
				paint()
				task.wait(10)
			end
		end
	end)

	local asked = {}
	Net.Ladder.OnServerEvent:Connect(function(player)
		local now = os.clock()
		if now - (asked[player] or -10) < 1 then
			return
		end
		asked[player] = now
		Net.Ladder:FireClient(player, compile(), world ~= nil)
	end)
	Players.PlayerRemoving:Connect(function(player)
		asked[player] = nil
	end)
end

return Leaderboard
