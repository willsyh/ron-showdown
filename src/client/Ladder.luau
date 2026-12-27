-- The ranking screen, and the rank shown over each player's head.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Ranks = require(Shared.Ranks)
local Ui = require("./Ui")
local Hud = require("./Hud")
local Locale = require("./Locale")

local new, C, L = Ui.new, Ui.color, Locale.t
local UO, US, U2, V2 = UDim2.fromOffset, UDim2.fromScale, UDim2.new, Vector2.new
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

local Ladder = {}
local me = Players.LocalPlayer
local profile

local root = new("Frame", {
	Parent = Hud.gui,
	Size = US(1, 1),
	BackgroundColor3 = Color3.new(),
	BackgroundTransparency = 0.35,
	Visible = false,
	ZIndex = 30,
	Active = true,
})
local box = Hud.scaled(new("Frame", {
	Parent = root,
	AnchorPoint = V2(0.5, 0.5),
	Position = US(0.5, 0.52),
	Size = UO(980, 590),
	BackgroundColor3 = C.panel,
}, { Ui.corner(14), Ui.stroke(C.line) }))

local function text(parent, x, y, width, height, size, props)
	local t = new("TextLabel", {
		Parent = parent,
		Position = UO(x, y),
		Size = UO(width, height),
		BackgroundTransparency = 1,
		TextSize = size,
		TextXAlignment = LEFT,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	for k, v in props or {} do
		t[k] = v
	end
	return t
end

local heading = text(box, 28, 18, 560, 40, 30, { FontFace = Ui.title })

-- Left: where you stand
local card = new(
	"Frame",
	{ Parent = box, Position = UO(24, 74), Size = UO(300, 492), BackgroundColor3 = C.ink },
	{ Ui.corner(12) }
)
new("ImageLabel", {
	Parent = card,
	Position = UO(20, 20),
	Size = UO(64, 64),
	BackgroundColor3 = C.raised,
	Image = Ui.portrait(me.UserId),
}, { Ui.corner(10) })
local myRank = text(card, 98, 18, 190, 36, 26, { FontFace = Ui.title })
local myRating = text(card, 98, 54, 190, 24, 18, { TextColor3 = C.muted })
local barBack = new(
	"Frame",
	{ Parent = card, Position = UO(20, 100), Size = UO(260, 8), BackgroundColor3 = C.raised },
	{ Ui.corner(4) }
)
local bar = new("Frame", { Parent = barBack, Size = US(0, 1) }, { Ui.corner(4) })
local myGoal = text(card, 20, 114, 260, 22, 15, { TextColor3 = C.muted })
local myStats =
	text(card, 20, 142, 260, 66, 16, { TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.25 })
local tiers = {}
for i, r in Ranks.list do
	local y = 224 + (#Ranks.list - i) * 42
	local row = new(
		"Frame",
		{ Parent = card, Position = UO(12, y), Size = UO(276, 38), BackgroundColor3 = C.raised },
		{ Ui.corner(8) }
	)
	text(row, 14, 0, 160, 38, 18, { Text = r.name, TextColor3 = r.color, FontFace = Ui.bold })
	text(row, 170, 0, 92, 38, 16, {
		Text = i == 1 and "< " .. Ranks.list[2].min or r.min .. "+",
		TextXAlignment = RIGHT,
		TextColor3 = C.muted,
	})
	tiers[r.id] = row
end

-- Right: the ladder
local list = new("ScrollingFrame", {
	Parent = box,
	Position = UO(344, 74),
	Size = UO(612, 492),
	BackgroundTransparency = 1,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UO(0, 0),
}, { Ui.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })
local empty = text(box, 384, 260, 530, 80, 19, {
	TextColor3 = C.muted,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
})

local place
local function showMine()
	if not profile then
		return
	end
	local p = profile
	local placed = p.ranked >= Config.PLACEMENT
	local rank = Ranks.describe(p.rating)
	myRank.Text = placed and rank.name or L("placement", p.ranked, Config.PLACEMENT)
	myRank.TextColor3 = placed and rank.color or C.paper
	myRating.Text = placed and place and L("ratingPlace", p.rating, place) or L("ratingOnly", p.rating)
	bar.BackgroundColor3 = placed and rank.color or C.gold
	bar.Size = US(placed and rank.progress or p.ranked / Config.PLACEMENT, 1)
	myGoal.Text = not placed and L("placementLeft", Config.PLACEMENT - p.ranked)
		or rank.left and L("toNext", rank.left, rank.nextName)
		or L("topRank")
	local sum = 0
	for i, n in p.places do
		sum += i * n
	end
	myStats.Text = L("rankedStats", p.ranked, p.ranked > 0 and math.round(p.places[1] / p.ranked * 100) or 0)
		.. "\n"
		.. L("averagePlace", p.ranked > 0 and string.format("%.2f", sum / p.ranked) or "-")
		.. "\n"
		.. L("peak", p.peak > 0 and tostring(p.peak) or "-")
	for id, row in tiers do
		row.BackgroundTransparency = placed and rank.rank.id == id and 0 or 1
	end
end

local MEDAL = { C.gold, Color3.fromRGB(206, 214, 222), Color3.fromRGB(214, 148, 98) }
local function fill(entries, world)
	heading.Text = L(world and "ladderWorld" or "ladderServer")
	for _, o in list:GetChildren() do
		if o:IsA("Frame") then
			o:Destroy()
		end
	end
	place = nil
	empty.Text = L("ladderEmpty", Config.PLACEMENT)
	empty.Visible = #entries == 0
	for i, e in entries do
		local mine = e.userId == me.UserId
		if mine then
			place = i
		end
		local rank = Ranks.describe(e.rating)
		local row = new("Frame", {
			Parent = list,
			LayoutOrder = i,
			Size = UO(596, 50),
			BackgroundColor3 = mine and C.raised or C.ink,
		}, { Ui.corner(8) })
		if mine then
			Ui.stroke(C.gold, 1).Parent = row
			row.Size, row.Position = UO(594, 50), UO(1, 0)
		end
		text(row, 6, 0, 48, 50, 22, {
			Text = tostring(i),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = MEDAL[i] or C.muted,
			FontFace = Ui.title,
		})
		new("ImageLabel", {
			Parent = row,
			Position = UO(60, 6),
			Size = UO(38, 38),
			BackgroundColor3 = C.panel,
			Image = Ui.portrait(e.userId),
		}, { Ui.corner(8) })
		text(row, 112, 0, 236, 50, 18, { Text = e.name, FontFace = Ui.bold })
		text(row, 356, 0, 130, 50, 17, { Text = rank.name, TextColor3 = rank.color, FontFace = Ui.bold })
		text(
			row,
			486,
			0,
			92,
			50,
			22,
			{ Text = tostring(e.rating), TextXAlignment = RIGHT, FontFace = Ui.title }
		)
	end
	showMine()
end

function Ladder.open()
	root.Visible = true
	Hud.cover(true)
	Hud.rescale()
	showMine()
	Net.Ladder:FireServer()
end

function Ladder.close()
	root.Visible = false
	Hud.cover(false)
end

function Ladder.isOpen()
	return root.Visible
end

function Ladder.profile(p)
	profile = p
	if root.Visible then
		showMine()
	end
end

Ui.button({
	Parent = box,
	AnchorPoint = V2(1, 0),
	Position = U2(1, -24, 0, 18),
	Size = UO(110, 42),
	Text = L("close"),
}, "quiet", Ladder.close)
Net.Ladder.OnClientEvent:Connect(fill)

-- Rank over each head in the hall. Seated players show theirs at the table instead.
local function tag(player)
	local gui = new("BillboardGui", {
		Name = "RankTag",
		Parent = me:WaitForChild("PlayerGui"),
		ResetOnSpawn = false,
		Size = U2(3.4, 24, 0.62, 5),
		StudsOffsetWorldSpace = Vector3.new(0, 3.1, 0),
		MaxDistance = 50,
		LightInfluence = 0,
		Enabled = false,
	})
	local t = text(gui, 0, 0, 0, 0, 16, {
		Size = US(1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Ui.title,
		TextStrokeTransparency = 0.4,
	})
	local function update()
		local rating = player:GetAttribute("Rating")
		local head = player.Character and player.Character:FindFirstChild("Head")
		gui.Adornee = head
		gui.Enabled = rating ~= nil and head ~= nil and player:GetAttribute("Seat") == nil
		if rating then
			local rank = Ranks.describe(rating)
			t.Text, t.TextColor3 = rank.name, rank.color
		end
	end
	player.AttributeChanged:Connect(update)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 10)
		update()
	end)
	update()
	return gui
end

local tags = {}
Players.PlayerAdded:Connect(function(player)
	tags[player] = tag(player)
end)
Players.PlayerRemoving:Connect(function(player)
	if tags[player] then
		tags[player]:Destroy()
		tags[player] = nil
	end
end)
for _, player in Players:GetPlayers() do
	tags[player] = tag(player)
end

return Ladder
