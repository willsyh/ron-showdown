-- The guide for people who have never played: short lessons with a question each, and a list of yaku.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Lessons = require(Shared.Lessons)
local Tiles = require(Shared.Mahjong.Tiles)
local Ui = require("./Ui")
local Hud = require("./Hud")
local Audio = require("./Audio")
local Locale = require("./Locale")
local TileFace = require("./TileFace")

local new, C, L = Ui.new, Ui.color, Locale.t
local UO, US, U2, V2 = UDim2.fromOffset, UDim2.fromScale, UDim2.new, Vector2.new
local LEFT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center
local TOP = Enum.TextYAlignment.Top
local PAGE = 676 -- width of the right side

local Guide: any = {}
local passed = {}
local at = 1 -- a lesson, or #Lessons.list + 1 for the yaku list
local onPractice, onCoach
local coachOn = false

local function say(pair)
	return pair[Locale.lang == "id" and 1 or 2]
end

local function text(parent, x, y, width, height, size, props)
	local t = new("TextLabel", {
		Parent = parent,
		Position = UO(x, y),
		Size = UO(width, height),
		BackgroundTransparency = 1,
		TextSize = size,
		TextXAlignment = LEFT,
		TextWrapped = true,
		Text = "",
	})
	for k, v in props or {} do
		t[k] = v
	end
	return t
end

local root = new("Frame", {
	Parent = Hud.gui,
	Size = US(1, 1),
	BackgroundColor3 = Color3.new(),
	BackgroundTransparency = 0.35,
	Visible = false,
	ZIndex = 32,
	Active = true,
})
local box = Hud.scaled(new("Frame", {
	Parent = root,
	AnchorPoint = V2(0.5, 0.5),
	Position = US(0.5, 0.5),
	Size = UO(980, 630),
	BackgroundColor3 = C.panel,
}, { Ui.corner(14), Ui.stroke(C.line) }))
text(box, 28, 16, 460, 40, 30, { FontFace = Ui.title, Text = L("guide") })

local index = new("Frame", {
	Parent = box,
	Position = UO(24, 72),
	Size = UO(228, 534),
	BackgroundTransparency = 1,
}, { Ui.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })
local page = new("Frame", {
	Parent = box,
	Position = UO(276, 72),
	Size = UO(PAGE, 474),
	BackgroundTransparency = 1,
})
local foot = new("Frame", {
	Parent = box,
	Position = UO(276, 558),
	Size = UO(PAGE, 48),
	BackgroundTransparency = 1,
})

-- A row of tiles. Returns where it ends.
local function tiles(parent, kinds, width, x, y, onTile, gap)
	gap = gap or 4
	for _, kind in kinds do
		local id = (kind - 1) * 4 + 2 -- never the red copy
		local icon
		if onTile then
			local b = new("TextButton", {
				Parent = parent,
				Position = UO(x, y),
				Size = UO(width, math.round(width * 1.34)),
				BackgroundTransparency = 1,
				Text = "",
			})
			icon = TileFace.icon(b, id, "ivory", width)
			b.Activated:Connect(function()
				onTile(kind, b)
			end)
			b.MouseEnter:Connect(function()
				Ui.tween(icon, 0.1, { Position = UO(0, -6) })
			end)
			b.MouseLeave:Connect(function()
				Ui.tween(icon, 0.1, { Position = UO(0, 0) })
			end)
		else
			icon = TileFace.icon(parent, id, "ivory", width)
			icon.Position = UO(x, y)
		end
		x += width + gap
	end
	return x - gap
end

local function drawRow(row, y)
	local x, height = 0, 0
	if row.label then
		text(page, 0, y, 96, row.groups and 42 or 26, 17, {
			FontFace = Ui.bold,
			TextColor3 = C.gold,
			Text = say(row.label),
			TextYAlignment = row.groups and Enum.TextYAlignment.Center or TOP,
		})
		x = 100
	end
	if row.groups then
		local count = 0
		for _, g in row.groups do
			count += #Tiles.parse(g[1])
		end
		local width = row.names and 30 or row.label and 32 or math.min(48, (PAGE - 120) // count)
		local tall = math.round(width * 1.34)
		for _, g in row.groups do
			local kinds = Tiles.parse(g[1])
			local gap = row.names and kinds[1] >= 28 and 20 or 4 -- room for the names
			local last = tiles(page, kinds, width, x, y, nil, gap)
			if row.names then
				for i, kind in kinds do
					text(page, x + (i - 1) * (width + gap) - 9, y + tall + 1, width + 18, 15, 13, {
						TextXAlignment = CENTER,
						TextColor3 = C.muted,
						Text = kind < 28 and tostring(Tiles.rank(kind)) or Locale.honor(kind),
					})
				end
			elseif g[2] then
				-- Captions may be wider than a single tile.
				local wide = math.max(last - x, 124)
				text(page, x, y + tall + 5, wide, 34, 15, {
					TextColor3 = C.muted,
					TextYAlignment = TOP,
					Text = say(g[2]),
				})
				last = math.max(last, x + (#kinds < 3 and 116 or 0))
			end
			x = last + 22
		end
		height = tall + (row.names and 13 or row.label and 0 or 42)
	end
	if row.text then
		local beside = row.label and not row.groups
		text(page, 100, y + (beside and 0 or height + 3), PAGE - 100, 44, 16, {
			TextYAlignment = TOP,
			Text = say(row.text),
		})
		height += beside and 40 or 24
	end
	return y + height + 10
end

local show

local function drawQuiz(lesson, y)
	local q = lesson.quiz
	local card = new("Frame", {
		Parent = page,
		Position = UO(0, y),
		BackgroundColor3 = C.ink,
	}, { Ui.corner(12) })
	-- As tall as the choices, with room for the reply under them.
	local function fit(bottom)
		card.Size = UO(PAGE, math.min(bottom + 58, 474 - y))
	end
	text(card, 18, 10, PAGE - 36, 26, 18, { FontFace = Ui.bold, Text = say(q.ask) })
	local result = text(card, 18, 0, PAGE - 36, 42, 16, {
		AnchorPoint = V2(0, 1),
		Position = U2(0, 18, 1, -8),
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	local done = false
	local function answer(right, mark)
		if done then
			return
		end
		local stroke = mark:FindFirstChild("Mark") or Ui.stroke(C.red, 3)
		stroke.Name, stroke.Color = "Mark", right and C.green or C.red
		stroke.Parent = mark
		result.TextColor3 = right and C.green or C.paper
		result.Text = (right and L("right") or L("wrong")) .. " " .. (right and say(q.why) or L("tryAgain"))
		Audio.play(right and "sparkle" or "tap", 0.5)
		if right then
			done = true
			passed[lesson.id] = true
			show(at, true)
		end
	end

	local top = 44
	if q.pick == "hand" then
		local want = Tiles.parse(q.answer)[1]
		tiles(card, Tiles.parse(q.hand), 40, 18, top + 6, function(kind, b)
			answer(kind == want, b)
		end)
		fit(top + 62)
		return
	end
	local x = 18
	if q.hand then
		local last = tiles(card, Tiles.parse(q.hand), 28, x, top + 12)
		x = last + 20
	end
	local line, bottom = top, top
	for i, choice in q.pick do
		local words = type(choice) == "table"
		local kinds = not words and Tiles.parse(choice) or {}
		local width = #kinds > 4 and 28 or 38
		local wide = words and 150 or #kinds * (width + 4) + 16
		local tall = words and 46 or math.round(width * 1.34) + 14
		local b
		b = Ui.button(
			{
				Parent = card,
				Position = UO(x, line),
				Size = UO(wide, tall),
				Text = words and say(choice) or "",
			},
			"quiet",
			function()
				answer(i == q.answer, b)
			end
		)
		tiles(b, kinds, width, 10, 7)
		bottom = line + tall
		if #kinds > 4 then
			line += tall + 6
		else
			x += wide + 12
		end
	end
	fit(bottom)
end

local function drawYaku()
	text(page, 0, 0, PAGE, 44, 16, { Text = L("yakuAbout"), TextYAlignment = TOP })
	local list = new("ScrollingFrame", {
		Parent = page,
		Position = UO(0, 50),
		Size = UO(PAGE, 424),
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = C.line,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UO(0, 0),
	}, { Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })
	for i, y in Lessons.yaku do
		local row = new("Frame", {
			Parent = list,
			LayoutOrder = i,
			Size = UO(PAGE - 14, 116),
			BackgroundColor3 = C.ink,
		}, { Ui.corner(10) })
		text(row, 16, 8, 250, 24, 19, {
			FontFace = Ui.title,
			TextColor3 = C.gold,
			Text = y.name and say(y.name) or (Locale.yaku(y.id)),
		})
		text(row, 270, 8, PAGE - 300, 24, 15, {
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = C.muted,
			Text = y.closed >= 13 and L("yakumanL")
				or y.open and L(y.open == y.closed and "hanBoth" or "hanOpen", y.closed, y.open)
				or L("hanClosed", y.closed),
		})
		text(row, 16, 32, PAGE - 46, 22, 16, { Text = say(y.text) })
		tiles(row, Tiles.parse(y.hand), 34, 16, 61)
	end
end

local tabs = {}
-- keep: only the list and the buttons change, the page stays as it is.
show = function(i, keep)
	at = i
	local count = #Lessons.list
	for k, t in tabs do
		local on = k == i
		t.stroke.Color, t.stroke.Thickness = on and C.gold or C.line, on and 2 or 1
		t.done.BackgroundColor3 = t.id and passed[t.id] and C.green or C.line
	end
	for _, o in foot:GetChildren() do
		o:Destroy()
	end
	if i > 1 then
		Ui.button({ Parent = foot, Size = UO(130, 48), Text = L("back") }, "quiet", function()
			show(i - 1)
		end)
	end
	local last = i >= count
	local forward = Ui.button(
		{
			Parent = foot,
			AnchorPoint = V2(1, 0),
			Position = US(1, 0),
			Size = UO(last and 250 or 150, 48),
			Text = L(last and (onPractice and onPractice.seated() and "backToTable" or "practice") or "next"),
		},
		(last or passed[Lessons.list[i].id]) and "primary" or "quiet",
		function()
			if not last then
				show(i + 1)
				return
			end
			Guide.close()
			if not onPractice.seated() then
				onCoach(true)
				onPractice.start()
			end
		end
	)
	if i == count then
		Ui.button(
			{
				Parent = foot,
				AnchorPoint = V2(1, 0),
				Position = U2(1, -262, 0, 0),
				Size = UO(150, 48),
				Text = L("yakuList"),
			},
			"quiet",
			function()
				show(count + 1)
			end
		)
	end
	if UserInputService:GetLastInputType().Name:find("Gamepad") then
		GuiService.SelectedObject = forward
	end
	if keep then
		return
	end
	for _, o in page:GetChildren() do
		o:Destroy()
	end
	if i > count then
		drawYaku()
		return
	end
	local lesson = Lessons.list[i]
	text(page, 0, 0, PAGE, 74, 18, { Text = say(lesson.body), TextYAlignment = TOP, LineHeight = 1.1 })
	local lines = math.ceil(#say(lesson.body) / 92)
	local y = 12 + lines * 23
	for _, row in lesson.rows do
		y = drawRow(row, y)
	end
	drawQuiz(lesson, y + 4)
end

for i = 1, #Lessons.list + 1 do
	local lesson = Lessons.list[i]
	local b = Ui.button(
		{ Parent = index, LayoutOrder = i, Size = UO(228, 46), Text = "" },
		"quiet",
		function()
			show(i)
		end
	)
	local stroke = b:FindFirstChildOfClass("UIStroke")
	local done = new("Frame", {
		Parent = b,
		AnchorPoint = V2(0, 0.5),
		Position = U2(0, 14, 0.5, 0),
		Size = UO(10, 10),
		Visible = lesson ~= nil,
	}, { Ui.corner(5) })
	text(b, 34, 0, 190, 46, 17, {
		FontFace = Ui.bold,
		Text = lesson and say(lesson.title) or L("yakuList"),
	})
	tabs[i] = { button = b, stroke = stroke, done = done, id = lesson and lesson.id }
end

local coachButton
local function drawCoach()
	coachButton.Text = L(coachOn and "coachOn" or "coachOff")
	coachButton.TextColor3 = coachOn and C.green or C.muted
end
coachButton = Ui.button(
	{
		Parent = box,
		AnchorPoint = V2(1, 0),
		Position = U2(1, -146, 0, 16),
		Size = UO(210, 42),
		Text = "",
	},
	"quiet",
	function()
		onCoach(not coachOn)
	end
)
Ui.button(
	{
		Parent = box,
		AnchorPoint = V2(1, 0),
		Position = U2(1, -24, 0, 16),
		Size = UO(110, 42),
		Text = L("close"),
	},
	"quiet",
	function()
		Guide.close()
	end
)

---------------------------------------------------------------- the offer to newcomers

local offer = Hud.scaled(new("Frame", {
	Parent = Hud.gui,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -118),
	Size = UO(560, 104),
	BackgroundColor3 = C.panel,
	Visible = false,
}, { Ui.corner(12), Ui.stroke(C.gold, 2) }))
text(offer, 20, 14, 270, 28, 21, { FontFace = Ui.title, Text = L("newHere"), TextColor3 = C.gold })
text(offer, 20, 42, 270, 48, 16, { Text = L("newHereAbout"), TextYAlignment = TOP })
local offered = false

function Guide.offer(on)
	offer.Visible = on and not offered
end

Ui.button(
	{
		Parent = offer,
		AnchorPoint = V2(1, 0.5),
		Position = U2(1, -16, 0.5, 0),
		Size = UO(124, 52),
		Text = L("learn"),
	},
	"primary",
	function()
		offered = true
		Guide.open(1)
	end
)
Ui.button(
	{
		Parent = offer,
		AnchorPoint = V2(1, 0.5),
		Position = U2(1, -150, 0.5, 0),
		Size = UO(112, 52),
		Text = L("iKnow"),
	},
	"quiet",
	function()
		offered = true
		offer.Visible = false
		onCoach(false)
	end
)

---------------------------------------------------------------- outside

-- practice: { start(), seated() }; coach(on) saves the choice.
function Guide.setup(practice, coach)
	onPractice, onCoach = practice, coach
end

function Guide.setCoach(on)
	coachOn = on
	drawCoach()
end

function Guide.open(i)
	offer.Visible = false
	root.Visible = true
	Hud.cover(true)
	Hud.rescale()
	drawCoach()
	show(type(i) == "number" and i or at)
end

function Guide.close()
	root.Visible = false
	Hud.cover(false)
end

function Guide.isOpen()
	return root.Visible
end

return Guide
