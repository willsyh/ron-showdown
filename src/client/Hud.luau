local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Ranks = require(Shared.Ranks)
local Ui = require("./Ui")
local TileFace = require("./TileFace")
local Audio = require("./Audio")
local Locale = require("./Locale")
local Assets = require("./Assets")

local new, C, L = Ui.new, Ui.color, Locale.t
local V2, U2, UO, US = Vector2.new, UDim2.new, UDim2.fromOffset, UDim2.fromScale
local X, Y = Enum.FillDirection.Horizontal, Enum.FillDirection.Vertical

local Hud: any = {}

local gui = new("ScreenGui", {
	Name = "Hud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
})
Hud.gui = gui

-- One scale for the whole interface; layouts are drawn for a 720 px tall screen.
local scales = {}
local function rescale()
	local size = workspace.CurrentCamera.ViewportSize
	local k = math.clamp(math.min(size.Y / 720, size.X / 1180), 0.56, 1.7)
	for _, s in scales do
		s.Scale = k
	end
	Hud.scale = k
end
local function scaled(o)
	local s = new("UIScale", { Parent = o })
	table.insert(scales, s)
	return o
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local function label(props, children: any?)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	return new("TextLabel", props, children)
end

-- Roblox's own player list and chat lie over ours and swallow clicks, even where they look empty. The list only
-- shows in the open hall; a full-screen panel hides the chat too.
local covered, atTable = false, false
local looking = false
local function coreGui()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, not covered and not atTable)
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Chat, not covered and not looking)
end
function Hud.cover(on)
	covered = on
	coreGui()
end
do
	local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if window then
		window.HeightScale, window.WidthScale = 0.6, 0.75
	end
end

---------------------------------------------------------------- hall

local hall = scaled(new("Frame", {
	Parent = gui,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -28),
	Size = UO(760, 68),
	BackgroundTransparency = 1,
}, { Ui.list(X, 12, Enum.HorizontalAlignment.Center) }))
local rankCard = scaled(new("Frame", {
	Parent = gui,
	AnchorPoint = V2(0, 1),
	Position = U2(0, 20, 1, -28),
	Size = UO(236, 72),
	BackgroundColor3 = C.panel,
}, { Ui.corner(10), Ui.stroke(C.line) }))
local rankBar = new(
	"Frame",
	{ Parent = rankCard, Position = UO(0, 0), Size = U2(0, 5, 1, 0) },
	{ Ui.corner(10) }
)
local rankName = label({
	Parent = rankCard,
	Position = UO(18, 8),
	Size = UO(206, 26),
	FontFace = Ui.title,
	TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})
local rankInfo = label({
	Parent = rankCard,
	Position = UO(18, 34),
	Size = UO(206, 18),
	TextSize = 14,
	TextColor3 = C.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})
local progressBack = new(
	"Frame",
	{ Parent = rankCard, Position = UO(18, 57), Size = UO(200, 5), BackgroundColor3 = C.raised },
	{ Ui.corner(3) }
)
local progress = new("Frame", { Parent = progressBack, Size = US(0, 1) }, { Ui.corner(3) })

function Hud.buildHall(onPlay, onShop, onLadder, onGuide)
	Ui.button({
		Parent = rankCard,
		AnchorPoint = V2(0, 1),
		Position = UO(0, -56),
		Size = UO(236, 40),
		Text = L("guide"),
		FontFace = Ui.title,
	}, "quiet", onGuide)
	Ui.button({
		Parent = rankCard,
		AnchorPoint = V2(0, 1),
		Position = UO(0, -8),
		Size = UO(236, 40),
		Text = L("ladder"),
		FontFace = Ui.title,
	}, "quiet", onLadder)
	for i, m in
		{
			{ "classic", Color3.fromRGB(42, 124, 92), C.paper },
			{ "ranked", Color3.fromRGB(56, 86, 168), C.paper },
			{ "sultan", C.gold, C.ink },
		}
	do
		local b = Ui.button(
			{ Parent = hall, LayoutOrder = i, Size = UO(188, 68), Text = "" },
			"quiet",
			function()
				onPlay(m[1])
			end
		)
		b.BackgroundColor3 = m[2]
		label({
			Parent = b,
			Position = UO(0, 9),
			Size = U2(1, 0, 0, 30),
			Text = L(m[1]),
			TextSize = 25,
			FontFace = Ui.title,
			TextColor3 = m[3],
		})
		label({
			Parent = b,
			Position = UO(0, 39),
			Size = U2(1, 0, 0, 18),
			Text = L(m[1] .. "About"),
			TextSize = 14,
			FontFace = Ui.bold,
			TextColor3 = m[3],
		})
	end
	Ui.button({
		Parent = hall,
		LayoutOrder = 9,
		Size = UO(140, 68),
		Text = L("shop"),
		TextSize = 21,
		FontFace = Ui.title,
	}, "quiet", onShop)
end

function Hud.profile(p)
	local placed = p.ranked >= Config.PLACEMENT
	local rank = placed and Ranks.describe(p.rating)
		or {
			name = L("placement", p.ranked, Config.PLACEMENT),
			color = C.gold,
			progress = p.ranked / Config.PLACEMENT,
		}
	rankName.Text = rank.name
	rankName.TextColor3 = rank.color
	rankBar.BackgroundColor3 = rank.color
	progress.BackgroundColor3 = rank.color
	rankInfo.Text = p.rating .. "   " .. L("matches", p.matches, p.wins, p.crowns)
	Ui.tween(progress, 0.6, { Size = US(rank.progress, 1) })
end

function Hud.setHall(on)
	hall.Visible, rankCard.Visible = on, on
end

-- Floating sign over each table: its area, and whether there is room.
local MODE_COLOR = {
	classic = Color3.fromRGB(126, 226, 170),
	ranked = Color3.fromRGB(166, 196, 255),
	sultan = Color3.fromRGB(255, 214, 132),
}
function Hud.tableLabel(adornee)
	local g = new("BillboardGui", {
		Parent = gui.Parent,
		Name = "TableLabel",
		ResetOnSpawn = false,
		Adornee = adornee,
		Size = U2(7, 30, 1.9, 8),
		StudsOffsetWorldSpace = Vector3.new(0, 6, 0),
		MaxDistance = 85,
		LightInfluence = 0,
	})
	label({ Parent = g, Name = "Title", Size = US(1, 0.58), TextScaled = true, FontFace = Ui.title })
	label({
		Parent = g,
		Name = "State",
		Position = US(0, 0.58),
		Size = US(1, 0.36),
		TextScaled = true,
		FontFace = Ui.bold,
	})
	return g
end
function Hud.setTableLabel(g, id, mode, playing, seated)
	g.Title.Text = L(mode) .. "  " .. id
	g.Title.TextColor3 = MODE_COLOR[mode]
	g.State.Text = playing and L("playing") or L("open", seated)
	g.State.TextColor3 = playing and C.muted or C.paper
end

---------------------------------------------------------------- waiting for a match

local waiting = scaled(new("Frame", {
	Parent = gui,
	AnchorPoint = V2(0.5, 0),
	Position = U2(0.5, 0, 0, 70),
	Size = UO(420, 62),
	BackgroundColor3 = C.panel,
	Visible = false,
}, { Ui.corner(10), Ui.stroke(C.line) }))
local waitText = label({
	Parent = waiting,
	Position = UO(0, 9),
	Size = U2(1, 0, 0, 26),
	FontFace = Ui.bold,
	TextSize = 20,
	Text = "",
})
label({
	Parent = waiting,
	Position = UO(0, 34),
	Size = U2(1, 0, 0, 18),
	TextSize = 14,
	TextColor3 = C.muted,
	Text = L("botsFill"),
})
local startsAt
function Hud.waitingUntil(time)
	startsAt = time
	waiting.Visible = time ~= nil
end

---------------------------------------------------------------- table

local board = new("Frame", { Parent = gui, Size = US(1, 1), BackgroundTransparency = 1, Visible = false })

local doraBox = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(1, 0),
	Position = U2(1, -20, 0, 112),
	Size = UO(290, 74),
	BackgroundColor3 = C.panel,
	BackgroundTransparency = 0.08,
}, { Ui.corner(10) }))
local doraRow = new(
	"Frame",
	{ Parent = doraBox, Position = UO(12, 0), Size = U2(1, -24, 1, 0), BackgroundTransparency = 1 },
	{ Ui.list(X, 6) }
)

local plates = {}
local PLATE_AT = {
	{ V2(0, 1), U2(0, 20, 1, -118) }, -- you
	{ V2(1, 0.5), U2(1, -20, 0.42, 0) }, -- right
	{ V2(0.5, 0), U2(0.5, 0, 0, 60) }, -- across
	{ V2(0, 0.5), U2(0, 20, 0.42, 0) }, -- left
}
for i = 1, 4 do
	local f = scaled(new("Frame", {
		Parent = board,
		AnchorPoint = PLATE_AT[i][1],
		Position = PLATE_AT[i][2],
		Size = UO(198, 58),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0.08,
	}, { Ui.corner(10) }))
	local glow = Ui.stroke(C.gold, 2, 1)
	glow.Parent = f
	local face = new(
		"ImageLabel",
		{ Parent = f, Position = UO(7, 7), Size = UO(44, 44), BackgroundColor3 = C.raised },
		{ Ui.corner(8) }
	)
	local bot = label({
		Parent = face,
		Size = US(1, 1),
		Text = "",
		TextSize = 24,
		FontFace = Ui.title,
		TextColor3 = C.gold,
	})
	local name = label({
		Parent = f,
		Position = UO(60, 7),
		Size = UO(132, 20),
		TextSize = 15,
		FontFace = Ui.bold,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local score = label({
		Parent = f,
		Position = UO(60, 27),
		Size = UO(90, 24),
		TextSize = 22,
		FontFace = Ui.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
	local tag = label({
		Parent = f,
		AnchorPoint = V2(1, 1),
		Position = U2(1, -8, 1, -8),
		Size = UO(54, 18),
		TextSize = 13,
		FontFace = Ui.bold,
		BackgroundColor3 = C.red,
		BackgroundTransparency = 0,
		Text = "RIICHI",
		Visible = false,
	}, { Ui.corner(4) })
	plates[i] = { frame = f, glow = glow, face = face, bot = bot, name = name, score = score, tag = tag }
end

local actions = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(1, 1),
	Position = U2(1, -28, 1, -150),
	Size = UO(900, 74),
	BackgroundTransparency = 1,
}, { Ui.list(X, 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom) }))
local hint = scaled(label({
	Parent = board,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -132),
	Size = UO(420, 30),
	TextSize = 18,
	FontFace = Ui.bold,
	BackgroundColor3 = C.panel,
	BackgroundTransparency = 0.1,
	Text = "",
	Visible = false,
}))
Ui.corner(8).Parent = hint

local timerBack = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -6),
	Size = UO(560, 6),
	BackgroundColor3 = C.panel,
	Visible = false,
}, { Ui.corner(3) }))
local timerFill = new(
	"Frame",
	{ Parent = timerBack, Size = US(1, 1), BackgroundColor3 = C.gold },
	{ Ui.corner(3) }
)

local waits = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(0, 1),
	Position = U2(0, 20, 1, -188),
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UO(0, 84),
	BackgroundColor3 = C.panel,
	BackgroundTransparency = 0.05,
	Visible = false,
}, { Ui.corner(10), Ui.pad(12, 8), Ui.list(X, 8) }))

local menu = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(1, 0),
	Position = U2(1, -20, 0, 62),
	Size = UO(470, 40),
	BackgroundTransparency = 1,
}, { Ui.list(X, 8, Enum.HorizontalAlignment.Right) }))

-- The coach: what to do now and why, with a marker over the tile it means.
local coach = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -146),
	Size = UO(520, 86),
	BackgroundColor3 = C.panel,
	Visible = false,
}, { Ui.corner(12), Ui.stroke(C.gold, 2) }))
local coachTile = new("Frame", {
	Parent = coach,
	Position = UO(14, 15),
	Size = UO(42, 56),
	BackgroundTransparency = 1,
})
local coachDo = label({
	Parent = coach,
	Position = UO(62, 7),
	Size = U2(1, -110, 0, 26),
	TextSize = 21,
	FontFace = Ui.title,
	TextColor3 = C.gold,
	TextXAlignment = Enum.TextXAlignment.Left,
})
local coachWhy = label({
	Parent = coach,
	Position = UO(62, 33),
	Size = U2(1, -110, 0, 24),
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
})
local marker = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(0.5, 1),
	Size = UO(22, 22),
	BackgroundTransparency = 1,
	Visible = false,
}, {
	new("Frame", {
		AnchorPoint = V2(0.5, 0.5),
		Position = US(0.5, 0.5),
		Size = UO(16, 16),
		Rotation = 45,
		BackgroundColor3 = C.gold,
	}, { Ui.stroke(C.ink, 2) }),
}))
local tileName = scaled(label({
	Parent = board,
	AnchorPoint = V2(0.5, 1),
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UO(0, 26),
	TextSize = 15,
	FontFace = Ui.bold,
	BackgroundColor3 = C.panel,
	BackgroundTransparency = 0,
	Visible = false,
}, { Ui.corner(7), Ui.pad(10, 0) }))

function Hud.buildCoach(onClose)
	Ui.button({
		Parent = coach,
		AnchorPoint = V2(1, 0.5),
		Position = U2(1, -10, 0.5, 0),
		Size = UO(36, 36),
		Text = "X",
		TextSize = 15,
	}, "quiet", onClose)
end

-- tip: { title, why, tile, set }, or nil to hide it. high: clear of a wide row of buttons.
local hasTip = false
function Hud.coach(tip, high)
	hasTip = tip ~= nil
	coach.Visible = hasTip and not looking
	if not tip then
		return
	end
	coachTile:ClearAllChildren()
	if tip.tile then
		TileFace.icon(coachTile, tip.tile, tip.set, 42)
	end
	local x = tip.tile and 70 or 18
	coachDo.Position, coachWhy.Position = UO(x, 7), UO(x, 33)
	coachDo.Size, coachWhy.Size = U2(1, -x - 56, 0, 26), U2(1, -x - 56, 0, 44)
	coachDo.Text, coachWhy.Text = tip.title, tip.why
	coach.Position = U2(0.5, 0, 1, high and -232 or -146)
end

-- Where the marker and the name of the raised tile hang, in screen pixels; nil hides them.
function Hud.pointAt(at, nameAt, name)
	at = at and at - Vector3.new(gui.AbsolutePosition.X, gui.AbsolutePosition.Y, 0)
	nameAt = nameAt and nameAt - Vector3.new(gui.AbsolutePosition.X, gui.AbsolutePosition.Y, 0)
	marker.Visible = at ~= nil
	if at then
		marker.Position = UO(at.X, at.Y - 4 - math.abs(math.sin(os.clock() * 4)) * 8)
	end
	tileName.Visible = nameAt ~= nil
	if nameAt then
		tileName.Position =
			UO(nameAt.X, nameAt.Y - (at and math.abs(at.X - nameAt.X) < 4 and 36 or 6) * Hud.scale)
		tileName.Text = name
	end
end

-- The six emotes, over your tiles while you look at the others
local emotes = scaled(new("Frame", {
	Parent = board,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -146),
	Size = UO(500, 78),
	BackgroundTransparency = 1,
	Visible = false,
}, { Ui.list(X, 8, Enum.HorizontalAlignment.Center) }))
-- items: { { icon, name } }
function Hud.buildEmotes(items, onPick)
	for i, item in items do
		local b = Ui.button(
			{ Parent = emotes, LayoutOrder = i, Size = UO(74, 78), Text = "" },
			"quiet",
			function()
				onPick(i)
			end
		)
		label({ Parent = b, Position = UO(0, 5), Size = U2(1, 0, 0, 42), Text = item.icon, TextSize = 34 })
		label({
			Parent = b,
			Position = UO(0, 50),
			Size = U2(1, 0, 0, 22),
			Text = item.name,
			TextSize = 15,
			FontFace = Ui.bold,
		})
	end
end
local hasWaits = false
function Hud.emotes(on)
	emotes.Visible = on
	-- The chat window takes every press over the player on the left, even where nothing of it shows.
	looking = on
	coreGui()
	coach.Visible = hasTip and not on
	waits.Visible = hasWaits and not on -- it would cover a face
	-- The plates at the sides make room for the bubbles over the heads
	Ui.tween(plates[2].frame, 0.35, { Position = U2(1, -20, on and 0.35 or 0.42, 0) })
	Ui.tween(plates[4].frame, 0.35, { Position = U2(0, 20, on and 0.28 or 0.42, 0) })
	if not on then
		return
	end
	if UserInputService:GetLastInputType().Name:find("Gamepad") then
		GuiService.SelectedObject = emotes:FindFirstChildWhichIsA("TextButton")
	end
end
-- Greys the buttons out until the next emote is allowed.
function Hud.emotesReady(on)
	for _, b in emotes:GetChildren() do
		if b:IsA("TextButton") then
			b.Active, b.AutoButtonColor = on, false
			for _, c in b:GetChildren() do
				if c:IsA("TextLabel") then
					c.TextTransparency = on and 0 or 0.6
				end
			end
		end
	end
end

-- An emote beside someone's plate, for when their face is not in the picture. place: 1 you, then to the right.
local BESIDE = { V2(1.16, 0.5), V2(-0.16, 0.5), V2(1.16, 0.5), V2(1.16, 0.5) }
function Hud.plateEmote(place, icon, seconds)
	local t = label({
		Parent = plates[place].frame,
		AnchorPoint = V2(0.5, 0.5),
		Position = US(BESIDE[place].X, BESIDE[place].Y),
		Size = UO(56, 56),
		Text = icon,
		TextSize = 1,
	})
	Ui.tween(t, 0.3, { TextSize = 46 }, Enum.EasingStyle.Back)
	task.delay(seconds, function()
		Ui.tween(t, 0.25, { TextTransparency = 1 })
		task.delay(0.3, t.Destroy, t)
	end)
end

-- Pressing a plate looks that player in the face.
function Hud.onPlate(run)
	for i = 2, 4 do
		local b = new("TextButton", {
			Parent = plates[i].frame,
			Size = US(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 5,
		})
		b.Activated:Connect(function()
			run(i)
		end)
	end
end

local deadline, total

RunService.PreRender:Connect(function()
	local now = workspace:GetServerTimeNow()
	if startsAt then
		waitText.Text = L("waiting", math.max(0, math.ceil(startsAt - now)))
	end
	if deadline then
		local left = math.max(0, deadline - now)
		local k = math.clamp(left / total, 0, 1)
		timerFill.Size = US(k, 1)
		timerFill.BackgroundColor3 = left < 5 and C.red or C.gold
	end
end)

function Hud.buildTable(onLeave, onShop, onSound, onEmote, onGuide)
	Ui.button({ Parent = menu, Size = UO(88, 38), Text = L("guide"), TextSize = 15 }, "quiet", onGuide)
	Ui.button({ Parent = menu, Size = UO(80, 38), Text = L("emote"), TextSize = 15 }, "quiet", onEmote)
	Ui.button({ Parent = menu, Size = UO(96, 38), Text = L("shop"), TextSize = 15 }, "quiet", onShop)
	Ui.button({ Parent = menu, Size = UO(80, 38), Text = L("sound"), TextSize = 15 }, "quiet", onSound)
	Ui.button({ Parent = menu, Size = UO(80, 38), Text = L("leave"), TextSize = 15 }, "quiet", function()
		Hud.confirm(L(Hud.mode == "ranked" and "leaveAsk" or "leaveAskFree"), L("leave"), onLeave)
	end)
end

function Hud.setTable(on)
	board.Visible = on
	if not on then
		Hud.actions({})
		Hud.waits(nil)
		Hud.coach(nil)
		deadline = nil
		timerBack.Visible = false
	end
end

local doraKey
Hud.tileSet = "ivory" -- what your own tiles look like, on every face the interface draws

function Hud.view(v)
	Hud.setPlates(true)
	Hud.mode = v.mode
	local key = table.concat(v.dora, ",")
	if key ~= doraKey then
		doraKey = key
		for _, c in doraRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		label({
			Parent = doraRow,
			Size = UO(44, 40),
			Text = "Dora",
			TextSize = 16,
			FontFace = Ui.bold,
			TextColor3 = C.gold,
		})
		local set = Hud.tileSet
		for i = 1, 5 do
			if v.dora[i] then
				TileFace.icon(doraRow, v.dora[i], set, 38)
			else
				new("Frame", {
					Parent = doraRow,
					Size = UO(38, 51),
					BackgroundColor3 = C.raised,
					BackgroundTransparency = 0.4,
				}, { Ui.corner(4) })
			end
		end
	end
	local me = v.you or 1
	for i = 1, 4 do
		local s = (me - 1 + i - 1) % 4 + 1
		local seat, p = v.seats[s], plates[i]
		p.name.Text = Locale.wind(seat.wind) .. "  " .. seat.name
		p.score.Text = Locale.number(seat.score)
		p.face.Image = Ui.portrait(seat.userId)
		p.bot.Text = seat.bot and "B" or ""
		p.tag.Visible = seat.riichi
		p.name.TextColor3 = seat.wind == 28 and C.gold or C.paper
		local active = v.phase == "turn" and v.turn == s
		Ui.tween(p.glow, 0.2, { Transparency = active and 0 or 1 })
	end
end

function Hud.timeLeft()
	return deadline and deadline - workspace:GetServerTimeNow() or math.huge
end

function Hud.timer(untilTime, seconds)
	deadline, total = untilTime, seconds
	timerBack.Visible = untilTime ~= nil
end

function Hud.hint(text, color)
	hint.Visible = text ~= nil
	hint.Text = text or ""
	hint.TextColor3 = color or C.paper
end

-- list: { label, kind, tiles, set, run, tip }; tip: the coach means this one
function Hud.actions(list)
	for _, c in actions:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, a in list do
		local tiles = a.tiles or {}
		local w = 84 + (#tiles > 0 and #tiles * 34 + 10 or 0)
		local b = Ui.button({
			Parent = actions,
			LayoutOrder = i,
			Size = UO(math.max(w, 104), 64),
			Text = #tiles == 0 and a.label or "",
			TextSize = 26,
			FontFace = Ui.title,
		}, a.kind, a.run)
		if #tiles > 0 then
			label({
				Parent = b,
				Position = UO(12, 0),
				Size = U2(0, 62, 1, 0),
				Text = a.label,
				TextSize = 24,
				FontFace = Ui.title,
				TextColor3 = b.TextColor3,
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			for k, id in tiles do
				local icon = TileFace.icon(b, id, a.set, 32)
				icon.Position = U2(0, 74 + (k - 1) * 35, 0.5, -21)
			end
		end
		if a.tip then
			local ring = b:FindFirstChildOfClass("UIStroke") or Ui.stroke(C.gold, 3)
			ring.Color, ring.Thickness = a.kind == "primary" and C.paper or C.gold, 4
			ring.Parent = b
		end
		local scale = b:FindFirstChildOfClass("UIScale")
		scale.Scale = 0.7
		Ui.tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- info: { kinds, left = {[kind] = n}, furiten, set }
function Hud.waits(info)
	hasWaits = info ~= nil
	waits.Visible = hasWaits and not emotes.Visible
	if not info then
		return
	end
	for _, c in waits:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	label({
		Parent = waits,
		LayoutOrder = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UO(0, 40),
		TextSize = 15,
		FontFace = Ui.bold,
		TextColor3 = info.furiten and C.red or C.gold,
		Text = info.furiten and "Furiten" or L("waits"),
	})
	for i, kind in info.kinds do
		local cell =
			new("Frame", { Parent = waits, LayoutOrder = i, Size = UO(38, 68), BackgroundTransparency = 1 })
		TileFace.icon(cell, kind * 4, info.set, 36)
		label({
			Parent = cell,
			Position = UO(0, 51),
			Size = UO(38, 16),
			TextSize = 13,
			FontFace = Ui.bold,
			Text = tostring(info.left[kind]),
			TextColor3 = info.left[kind] == 0 and C.muted or C.paper,
		})
	end
end

---------------------------------------------------------------- moments

local stage = new("Frame", { Parent = gui, Size = US(1, 1), BackgroundTransparency = 1, ZIndex = 20 })

local function brush(parent, color, height)
	local id = Assets.textures.brush
	if id ~= "" then
		return new("ImageLabel", {
			Parent = parent,
			AnchorPoint = V2(0.5, 0.5),
			Position = US(0.5, 0.5),
			Size = U2(1.1, 0, 0, height),
			BackgroundTransparency = 1,
			Image = id,
			ImageColor3 = color,
			ScaleType = Enum.ScaleType.Stretch,
		})
	end
	local f = new("Frame", {
		Parent = parent,
		AnchorPoint = V2(0.5, 0.5),
		Position = US(0.5, 0.5),
		Size = U2(1.2, 0, 0, height * 0.62),
		BackgroundColor3 = color,
		Rotation = -3,
	})
	new("UIGradient", {
		Parent = f,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0),
			NumberSequenceKeypoint.new(0.8, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	return f
end

-- A shout across the screen: RIICHI!, RON!, TSUMO!
function Hud.callout(text, color, seat, seconds, big)
	local holder = scaled(new("Frame", {
		Parent = stage,
		AnchorPoint = V2(0.5, 0.5),
		Position = US(0.5, 0.42),
		Size = UO(980, big and 230 or 150),
		BackgroundTransparency = 1,
	}))
	rescale()
	local stroke = brush(holder, color, big and 210 or 130)
	local full = stroke.Size
	stroke.Size = U2(0, 0, full.Y.Scale, full.Y.Offset)
	Ui.tween(stroke, 0.18, { Size = full }, Enum.EasingStyle.Quint)
	local word = label({
		Parent = holder,
		AnchorPoint = V2(0.5, 0.5),
		Position = US(0.56, 0.47),
		Size = UO(620, 170),
		Text = text,
		FontFace = Ui.brush,
		TextSize = big and 132 or 84,
		Rotation = -4,
		TextColor3 = C.paper,
	})
	new("UIStroke", { Parent = word, Color = C.ink, Thickness = big and 5 or 3 })
	local pop = new("UIScale", { Parent = word, Scale = 2.4 })
	word.TextTransparency = 1
	Ui.tween(word, 0.1, { TextTransparency = 0 })
	Ui.tween(pop, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	if seat then
		local face = new("ImageLabel", {
			Parent = holder,
			AnchorPoint = V2(0.5, 0.5),
			Position = US(-0.05, 0.5),
			Size = big and UO(170, 170) or UO(110, 110),
			BackgroundColor3 = C.panel,
			Image = Ui.portrait(seat.userId, 180),
		}, { Ui.corner(UDim.new(0.5, 0)), Ui.stroke(C.gold, 4) })
		if seat.bot then
			label({
				Parent = face,
				Size = US(1, 1),
				Text = "B",
				FontFace = Ui.title,
				TextSize = 70,
				TextColor3 = C.gold,
			})
		end
		Ui.tween(face, 0.25, { Position = US(0.17, 0.5) }, Enum.EasingStyle.Back)
		label({
			Parent = holder,
			AnchorPoint = V2(0.5, 0),
			Position = US(0.56, big and 0.86 or 0.88),
			Size = UO(500, 28),
			Text = seat.name,
			TextSize = 24,
			FontFace = Ui.bold,
		}, {})
	end
	task.delay(seconds, function()
		for _, d in holder:GetDescendants() do
			if d:IsA("TextLabel") then
				Ui.tween(d, 0.16, { TextTransparency = 1 })
			elseif d:IsA("ImageLabel") then
				Ui.tween(d, 0.16, { ImageTransparency = 1, BackgroundTransparency = 1 })
			elseif d:IsA("UIStroke") then
				Ui.tween(d, 0.16, { Transparency = 1 })
			elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
				Ui.tween(d, 0.16, { BackgroundTransparency = 1 })
			end
		end
		task.wait(0.2)
		table.remove(scales, table.find(scales, holder:FindFirstChildOfClass("UIScale")))
		holder:Destroy()
	end)
end

local bars = {}
for i, a in { 0, 1 } do
	bars[i] = new("Frame", {
		Parent = gui,
		AnchorPoint = V2(0, a),
		Position = US(0, a),
		Size = US(1, 0),
		BackgroundColor3 = Color3.new(),
		ZIndex = 15,
	})
end
local caption = new("TextLabel", {
	Parent = gui,
	AnchorPoint = V2(0.5, 1),
	Position = US(0.5, 0.885),
	Size = UO(700, 54),
	BackgroundTransparency = 1,
	FontFace = Ui.title,
	TextSize = 40,
	TextColor3 = C.gold,
	TextStrokeColor3 = Color3.new(),
	TextStrokeTransparency = 0.5,
	Text = "",
	ZIndex = 16,
})
-- Black bars for a win. title: the finisher's name, spelled out as it starts.
function Hud.cinema(on, title)
	for _, b in bars do
		Ui.tween(b, 0.35, { Size = US(1, on and 0.09 or 0) })
	end
	caption.Text = on and title and string.upper(title) or ""
	if caption.Text ~= "" then
		caption.TextTransparency, caption.TextStrokeTransparency = 0, 0.5
		caption.MaxVisibleGraphemes = 0
		Ui.tween(caption, 0.55, { MaxVisibleGraphemes = #caption.Text }, Enum.EasingStyle.Linear)
		local shown = caption.Text
		task.delay(2.3, function()
			if caption.Text == shown then
				Ui.tween(caption, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end)
	end
	board.Visible = not on and board:GetAttribute("Seated") == true
end
-- Plates and dora stay away until this match sends its first view; until then they hold the last one.
function Hud.setPlates(on)
	doraBox.Visible = on
	for _, p in plates do
		p.frame.Visible = on
	end
end
function Hud.seated(on)
	atTable = on
	coreGui()
	Hud.setPlates(false)
	board:SetAttribute("Seated", on)
	Hud.setTable(on)
end

---------------------------------------------------------------- panels

local panel
function Hud.closePanel()
	if panel then
		local s = panel:FindFirstChild("Box") and panel.Box:FindFirstChildOfClass("UIScale")
		local at = s and table.find(scales, s)
		if at then
			table.remove(scales, at)
		end
		panel:Destroy()
		panel = nil
	end
end

local function openPanel(w, h, dim, position)
	Hud.closePanel()
	panel = new("Frame", {
		Parent = stage,
		Size = US(1, 1),
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = dim or 0.45,
	})
	local box = scaled(new("Frame", {
		Name = "Box",
		Parent = panel,
		AnchorPoint = V2(0.5, 0.5),
		Position = position or US(0.5, 0.5),
		Size = UO(w, h),
		BackgroundColor3 = C.panel,
	}, { Ui.corner(14), Ui.stroke(C.line) }))
	rescale()
	return box
end

local LIMIT_COLOR = {
	mangan = C.gold,
	haneman = Color3.fromRGB(255, 160, 70),
	baiman = Color3.fromRGB(255, 110, 90),
	sanbaiman = Color3.fromRGB(214, 120, 255),
	yakuman = Color3.fromRGB(255, 72, 72),
}

-- Score sheet: yaku land one at a time, then the total. Yields until it has played.
function Hud.score(win, v, onContinue, cancelled)
	local seat = v.seats[win.seat]
	local r = win.result
	local rows = #r.yaku
	local two = rows > 6
	-- The sheet is only as tall as its list of yaku.
	local cut = (6 - math.clamp(rows, 3, 6)) * 33
	local box = openPanel(860, 452 - cut, 1, US(0.5, 0.53))
	local tint = LIMIT_COLOR[r.limit or ""] or C.gold
	label({
		Parent = box,
		Position = UO(28, 18),
		Size = UO(520, 34),
		FontFace = Ui.title,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = seat.name,
	})
	label({
		Parent = box,
		AnchorPoint = V2(1, 0),
		Position = U2(1, -28, 0, 20),
		Size = UO(300, 30),
		FontFace = Ui.bold,
		TextSize = 20,
		TextColor3 = win.from and C.red or C.green,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = win.from and "Ron: " .. v.seats[win.from].name or "Tsumo",
	})

	local strip = new(
		"Frame",
		{ Parent = box, Position = UO(28, 62), Size = U2(1, -56, 0, 58), BackgroundTransparency = 1 },
		{ Ui.list(X, 2) }
	)
	local set = Hud.tileSet
	for _, id in win.hand do
		TileFace.icon(strip, id, set, 40)
	end
	for _, m in win.melds do
		new("Frame", { Parent = strip, Size = UO(6, 10), BackgroundTransparency = 1 })
		for _, id in m.tiles do
			TileFace.icon(strip, id, set, 34)
		end
	end
	new("Frame", { Parent = strip, Size = UO(8, 10), BackgroundTransparency = 1 })
	local lastIcon = TileFace.icon(strip, win.tile, set, 42)
	Ui.stroke(tint, 3).Parent = lastIcon

	local dora = new("Frame", {
		Parent = box,
		AnchorPoint = V2(1, 0),
		Position = U2(1, -28, 0, 136),
		Size = UO(250, 84),
		BackgroundTransparency = 1,
	}, { Ui.list(Y, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top) })
	local function doraLine(ids, text)
		local line = new(
			"Frame",
			{ Parent = dora, Size = UO(250, 36), BackgroundTransparency = 1 },
			{ Ui.list(X, 4, Enum.HorizontalAlignment.Right) }
		)
		label({ Parent = line, Size = UO(44, 30), Text = text, TextSize = 14, TextColor3 = C.muted })
		for _, id in ids do
			TileFace.icon(line, id, set, 26)
		end
	end
	doraLine(v.dora, "Dora")
	if win.ura then
		doraLine(win.ura, "Ura")
	end

	local list = new("Frame", {
		Parent = box,
		Position = UO(28, 136),
		Size = UO(two and 560 or 480, 192),
		BackgroundTransparency = 1,
	})
	new("UIGridLayout", {
		Parent = list,
		CellSize = two and UO(272, 30) or UO(480, 30),
		CellPadding = UO(12, 3),
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirectionMaxCells = 6,
	})
	task.wait(0.25)
	for i, y in r.yaku do
		if cancelled() then
			return
		end
		local name, about = Locale.yaku(y.id)
		local row = new("Frame", { Parent = list, LayoutOrder = i, BackgroundTransparency = 1 })
		local n = label({
			Parent = row,
			Size = U2(1, -64, 1, 0),
			Position = UO(24, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			RichText = true,
			TextSize = 19,
			FontFace = Ui.bold,
			TextTransparency = 1,
			Text = two and name or `{name}  <font size="14" color="#c4ac9c">{about}</font>`,
		})
		local h = label({
			Parent = row,
			AnchorPoint = V2(1, 0),
			Position = US(1, 0),
			Size = U2(0, 60, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 19,
			FontFace = Ui.title,
			TextColor3 = tint,
			TextTransparency = 1,
			Text = r.yakuman > 0 and "Yakuman" or y.han .. " han",
		})
		Ui.tween(n, 0.18, { TextTransparency = 0, Position = UO(0, 0) })
		Ui.tween(h, 0.18, { TextTransparency = 0 })
		Audio.play("tap", 0.7, 0.9 + i * 0.07, true)
		task.wait(r.yakuman > 0 and 0.5 or 0.24)
	end
	if cancelled() then
		return
	end
	new(
		"Frame",
		{ Parent = box, Position = UO(28, 340 - cut), Size = U2(1, -56, 0, 1), BackgroundColor3 = C.line }
	)
	label({
		Parent = box,
		Position = UO(28, 352 - cut),
		Size = UO(190, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 20,
		FontFace = Ui.bold,
		TextColor3 = C.muted,
		Text = r.yakuman > 0 and "" or L("han", r.han, r.fu),
	})
	local points = label({
		Parent = box,
		Position = UO(28, 380 - cut),
		Size = UO(300, 52),
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Ui.title,
		TextSize = 46,
		TextColor3 = tint,
		Text = "0",
	})
	if r.limit then
		local limit = label({
			Parent = box,
			AnchorPoint = V2(0.5, 0.5),
			Position = UO(430, 396 - cut),
			Size = UO(360, 70),
			FontFace = Ui.brush,
			TextSize = 52,
			TextColor3 = tint,
			Rotation = -4,
			Text = L(r.limit == "yakuman" and "yakumanL" or r.limit),
		})
		local pop = new("UIScale", { Parent = limit, Scale = 2.6 })
		Ui.tween(pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
		Audio.play(r.limit == "yakuman" and "gongLong" or "gong", 0.9)
		require("./Fx").shake(0.4)
	else
		Audio.play("coin", 0.6)
	end
	local start = os.clock()
	local step
	step = RunService.PreRender:Connect(function()
		local k = math.min(1, (os.clock() - start) / 0.7)
		if points.Parent then
			points.Text = Locale.number(math.round(win.points * (1 - (1 - k) ^ 3) / 100) * 100)
		end
		if k >= 1 or not points.Parent then
			step:Disconnect()
		end
	end)
	if onContinue then
		Ui.button({
			Parent = box,
			AnchorPoint = V2(1, 1),
			Position = U2(1, -28, 1, -22),
			Size = UO(150, 50),
			Text = L("continue"),
			TextSize = 22,
			FontFace = Ui.title,
		}, "primary", onContinue)
	end
end

-- Exhaustive draw or redeal.
function Hud.drawn(result, v, onContinue)
	local box = openPanel(560, 330, 0.55)
	label({
		Parent = box,
		Position = UO(0, 18),
		Size = U2(1, 0, 0, 44),
		FontFace = Ui.title,
		TextSize = 34,
		TextColor3 = C.gold,
		Text = result.type == "draw" and L("exhaustive") or L("aborted"),
	})
	for s = 1, 4 do
		local y = 76 + (s - 1) * 42
		local d = result.deltas[s]
		label({
			Parent = box,
			Position = UO(36, y),
			Size = UO(230, 34),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextSize = 19,
			FontFace = Ui.bold,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = v.seats[s].name,
		})
		if result.tenpai then
			label({
				Parent = box,
				Position = UO(280, y),
				Size = UO(110, 34),
				TextSize = 17,
				TextColor3 = result.tenpai[s] and C.green or C.muted,
				Text = result.tenpai[s] and L("tenpai") or L("noten"),
			})
		end
		label({
			Parent = box,
			AnchorPoint = V2(1, 0),
			Position = U2(1, -36, 0, y),
			Size = UO(110, 34),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 22,
			FontFace = Ui.title,
			TextColor3 = d > 0 and C.green or d < 0 and C.red or C.muted,
			Text = (d > 0 and "+" or "") .. Locale.number(d),
		})
	end
	if onContinue then
		Ui.button({
			Parent = box,
			AnchorPoint = V2(0.5, 1),
			Position = U2(0.5, 0, 1, -20),
			Size = UO(160, 46),
			Text = L("continue"),
			TextSize = 20,
			FontFace = Ui.title,
		}, "primary", onContinue)
	end
end

-- Your rating after a rated match: it counts from old to new, and a new rank gets its moment.
local function ratingStrip(box, e)
	local placed = e.ranked >= Config.PLACEMENT
	local first = e.ranked == Config.PLACEMENT
	local before, after = Ranks.describe(e.before), Ranks.describe(e.rating)
	local strip = new("Frame", {
		Parent = box,
		Position = UO(28, 394),
		Size = U2(1, -56, 0, 82),
		BackgroundColor3 = C.ink,
	}, { Ui.corner(10) })
	local shown = (first or not placed)
			and { name = L("placement", e.ranked, Config.PLACEMENT), color = C.gold }
		or before
	local name = label({
		Parent = strip,
		Position = UO(18, 8),
		Size = UO(400, 36),
		FontFace = Ui.title,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = shown.color,
		Text = shown.name,
	})
	local number = label({
		Parent = strip,
		AnchorPoint = V2(1, 0),
		Position = U2(1, -18, 0, 8),
		Size = UO(200, 36),
		FontFace = Ui.title,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = tostring(e.before),
	})
	local back = new("Frame", {
		Parent = strip,
		Position = UO(18, 56),
		Size = U2(1, -36, 0, 10),
		BackgroundColor3 = C.raised,
	}, { Ui.corner(5) })
	local fill = new("Frame", {
		Parent = back,
		Size = US(placed and not first and before.progress or (e.ranked - 1) / Config.PLACEMENT, 1),
		BackgroundColor3 = shown.color,
	}, { Ui.corner(5) })
	task.delay(1, function()
		local start = os.clock()
		while strip.Parent do
			local k = math.min((os.clock() - start) / 1.1, 1)
			number.Text = tostring(math.round(e.before + (e.rating - e.before) * k))
			local now = placed and not first and Ranks.describe(e.before + (e.rating - e.before) * k)
			fill.Size = US(now and now.progress or (e.ranked - 1 + k) / Config.PLACEMENT, 1)
			if now then
				fill.BackgroundColor3 = now.color
			end
			if k == 1 then
				break
			end
			RunService.PreRender:Wait()
		end
		if not strip.Parent or not placed or (not first and before.name == after.name) then
			return
		end
		local up = first or e.change > 0
		name.Text = first and L("rankGiven", string.upper(after.name))
			or L(up and "rankUp" or "rankDown", up and string.upper(after.name) or after.name)
		name.TextColor3 = after.color
		if up then
			Ui.stroke(after.color, 2).Parent = strip
			local pop = new("UIScale", { Parent = name, Scale = 1.25 })
			Ui.tween(pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
			Audio.play("gong", 0.8, 1.2)
			Audio.play("sparkle", 0.9)
		end
	end)
end

function Hud.standings(list, onContinue)
	local mine
	for _, e in list do
		if e.change and e.userId == Players.LocalPlayer.UserId then
			mine = e
		end
	end
	local box = openPanel(640, mine and 560 or 470, 0.5)
	if mine then
		ratingStrip(box, mine)
	end
	label({
		Parent = box,
		Position = UO(0, 20),
		Size = U2(1, 0, 0, 24),
		FontFace = Ui.bold,
		TextSize = 18,
		TextColor3 = C.muted,
		Text = L("champion"),
	})
	label({
		Parent = box,
		Position = UO(0, 40),
		Size = U2(1, 0, 0, 62),
		FontFace = Ui.brush,
		TextSize = 48,
		TextColor3 = C.gold,
		Text = list[1].name,
	})
	for place, e in list do
		local row = new("Frame", {
			Parent = box,
			Position = UO(68, 114 + (place - 1) * 68),
			Size = U2(1, -56, 0, 60),
			BackgroundColor3 = place == 1 and C.raised or C.ink,
			BackgroundTransparency = 1,
		}, { Ui.corner(10) })
		label({
			Parent = row,
			Position = UO(14, 0),
			Size = U2(0, 36, 1, 0),
			FontFace = Ui.title,
			TextSize = 32,
			TextColor3 = place == 1 and C.gold or C.muted,
			Text = tostring(place),
		})
		new("ImageLabel", {
			Parent = row,
			Position = UO(60, 8),
			Size = UO(44, 44),
			BackgroundColor3 = C.panel,
			Image = Ui.portrait(e.userId),
		}, { Ui.corner(8) })
		label({
			Parent = row,
			Position = UO(118, 0),
			Size = U2(0, 210, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			FontFace = Ui.bold,
			TextSize = 20,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = e.name,
		})
		label({
			Parent = row,
			AnchorPoint = V2(1, 0),
			Position = U2(1, -150, 0, 0),
			Size = U2(0, 110, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = Ui.title,
			TextSize = 26,
			Text = Locale.number(e.score),
		})
		if e.change then
			label({
				Parent = row,
				AnchorPoint = V2(1, 0),
				Position = U2(1, -18, 0, 0),
				Size = U2(0, 120, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				FontFace = Ui.title,
				TextSize = 22,
				TextColor3 = e.change >= 0 and C.green or C.red,
				Text = `{e.rating}  {e.change >= 0 and "+" or ""}{e.change}`,
			})
		end
		task.delay(0.15 + (4 - place) * 0.16, function()
			Ui.tween(
				row,
				0.3,
				{ Position = UO(28, 114 + (place - 1) * 68), BackgroundTransparency = 0 },
				Enum.EasingStyle.Back
			)
			Audio.play("smack", 0.5, 0.9 + (4 - place) * 0.08, true)
		end)
	end
	if onContinue then
		Ui.button({
			Parent = box,
			AnchorPoint = V2(0.5, 1),
			Position = U2(0.5, 0, 1, -20),
			Size = UO(230, 48),
			Text = L("backToHall"),
			TextSize = 21,
			FontFace = Ui.title,
		}, "primary", onContinue)
	end
end

function Hud.confirm(text, yes, run)
	local box = openPanel(440, 180, 0.5)
	label({
		Parent = box,
		Position = UO(28, 22),
		Size = U2(1, -56, 0, 70),
		TextWrapped = true,
		TextSize = 19,
		Text = text,
	})
	Ui.button({
		Parent = box,
		AnchorPoint = V2(0, 1),
		Position = U2(0, 28, 1, -22),
		Size = UO(184, 48),
		Text = L("stay"),
	}, "primary", Hud.closePanel)
	Ui.button(
		{
			Parent = box,
			AnchorPoint = V2(1, 1),
			Position = U2(1, -28, 1, -22),
			Size = UO(184, 48),
			Text = yes,
		},
		"danger",
		function()
			Hud.closePanel()
			run()
		end
	)
end

local toasts = scaled(new("Frame", {
	Parent = gui,
	AnchorPoint = V2(0.5, 0),
	Position = U2(0.5, 0, 0, 140),
	Size = UO(500, 200),
	BackgroundTransparency = 1,
	ZIndex = 40,
}, { Ui.list(Y, 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top) }))
function Hud.toast(text)
	local t = label({
		Parent = toasts,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UO(0, 42),
		BackgroundColor3 = C.panel,
		BackgroundTransparency = 0,
		TextSize = 18,
		FontFace = Ui.bold,
		Text = text,
	})
	Ui.corner(8).Parent = t
	Ui.pad(18, 0).Parent = t
	Ui.stroke(C.gold, 1).Parent = t
	task.delay(3.2, t.Destroy, t)
end

Hud.scaled, Hud.rescale = scaled, rescale
rescale()
return Hud
