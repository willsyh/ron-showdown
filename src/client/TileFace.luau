-- Draws a tile face from frames and text, so no image uploads are needed and every skin recolours it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tiles = require(ReplicatedStorage.Shared.Mahjong.Tiles)
local Catalog = require(ReplicatedStorage.Shared.Catalog)

local TileFace = {}

local NUMERALS = { "一", "二", "三", "四", "伍", "六", "七", "八", "九" }
local HONORS = { [28] = "東", [29] = "南", [30] = "西", [31] = "北", [33] = "發", [34] = "中" }
local SERIF = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local function frame(parent, x, y, w, h, color, round, rotation)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = rotation or 0
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(round, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function glyph(parent, text, x, y, w, h, color)
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t.FontFace = SERIF
	t.Parent = parent
	return t
end

-- Width to height of a face; keeps circles round.
local ASPECT = 1 / 1.34

local function pin(parent, x, y, d, color, core, body)
	local ring = frame(parent, x, y, d, d * ASPECT, color, 0.5)
	local gap = frame(ring, 0.5, 0.5, 0.68, 0.68, body, 0.5)
	frame(gap, 0.5, 0.5, 0.62, 0.62, core, 0.5)
end

local function stick(parent, x, y, w, h, color, body, rotation)
	local s = frame(parent, x, y, w, h, color, 0.4, rotation)
	frame(s, 0.5, 0.5, 1.25, 0.1, color, 0.5)
	frame(s, 0.5, 0.5, 0.26, 0.8, body, 0.5).BackgroundTransparency = 0.45
end

-- g green, r red, b blue; positions in face space
local PINS = {
	{ { 0.5, 0.5, "r", 0.7 } },
	{ { 0.5, 0.27, "g", 0.36 }, { 0.5, 0.73, "b", 0.36 } },
	{ { 0.25, 0.2, "b", 0.32 }, { 0.5, 0.5, "r", 0.32 }, { 0.75, 0.8, "g", 0.32 } },
	{
		{ 0.29, 0.26, "b", 0.34 },
		{ 0.71, 0.26, "g", 0.34 },
		{ 0.29, 0.74, "g", 0.34 },
		{ 0.71, 0.74, "b", 0.34 },
	},
	{
		{ 0.25, 0.2, "b", 0.31 },
		{ 0.75, 0.2, "g", 0.31 },
		{ 0.5, 0.5, "r", 0.31 },
		{ 0.25, 0.8, "g", 0.31 },
		{ 0.75, 0.8, "b", 0.31 },
	},
	{
		{ 0.3, 0.19, "g", 0.31 },
		{ 0.7, 0.19, "g", 0.31 },
		{ 0.3, 0.54, "r", 0.31 },
		{ 0.7, 0.54, "r", 0.31 },
		{ 0.3, 0.82, "r", 0.31 },
		{ 0.7, 0.82, "r", 0.31 },
	},
	{
		{ 0.2, 0.13, "g", 0.26 },
		{ 0.5, 0.23, "g", 0.26 },
		{ 0.8, 0.33, "g", 0.26 },
		{ 0.32, 0.62, "r", 0.28 },
		{ 0.68, 0.62, "r", 0.28 },
		{ 0.32, 0.86, "r", 0.28 },
		{ 0.68, 0.86, "r", 0.28 },
	},
	{
		{ 0.3, 0.14, "b", 0.26 },
		{ 0.7, 0.14, "b", 0.26 },
		{ 0.3, 0.38, "b", 0.26 },
		{ 0.7, 0.38, "b", 0.26 },
		{ 0.3, 0.62, "b", 0.26 },
		{ 0.7, 0.62, "b", 0.26 },
		{ 0.3, 0.86, "b", 0.26 },
		{ 0.7, 0.86, "b", 0.26 },
	},
	{
		{ 0.2, 0.18, "g", 0.26 },
		{ 0.5, 0.18, "g", 0.26 },
		{ 0.8, 0.18, "g", 0.26 },
		{ 0.2, 0.5, "r", 0.26 },
		{ 0.5, 0.5, "r", 0.26 },
		{ 0.8, 0.5, "r", 0.26 },
		{ 0.2, 0.82, "b", 0.26 },
		{ 0.5, 0.82, "b", 0.26 },
		{ 0.8, 0.82, "b", 0.26 },
	},
}
local STICKS = {
	{},
	{ { 0.5, 0.27, "g" }, { 0.5, 0.73, "g" } },
	{ { 0.5, 0.27, "g" }, { 0.28, 0.73, "g" }, { 0.72, 0.73, "g" } },
	{ { 0.28, 0.27, "g" }, { 0.72, 0.27, "g" }, { 0.28, 0.73, "g" }, { 0.72, 0.73, "g" } },
	{ { 0.24, 0.27, "g" }, { 0.76, 0.27, "g" }, { 0.5, 0.5, "r" }, { 0.24, 0.73, "g" }, { 0.76, 0.73, "g" } },
	{
		{ 0.22, 0.27, "g" },
		{ 0.5, 0.27, "g" },
		{ 0.78, 0.27, "g" },
		{ 0.22, 0.73, "g" },
		{ 0.5, 0.73, "g" },
		{ 0.78, 0.73, "g" },
	},
	{
		{ 0.5, 0.17, "r", 0.26 },
		{ 0.22, 0.5, "g", 0.27 },
		{ 0.5, 0.5, "g", 0.27 },
		{ 0.78, 0.5, "g", 0.27 },
		{ 0.22, 0.82, "g", 0.27 },
		{ 0.5, 0.82, "g", 0.27 },
		{ 0.78, 0.82, "g", 0.27 },
	},
	{
		{ 0.17, 0.27, "g" },
		{ 0.4, 0.27, "g", nil, 24 },
		{ 0.6, 0.27, "g", nil, -24 },
		{ 0.83, 0.27, "g" },
		{ 0.17, 0.73, "g" },
		{ 0.4, 0.73, "g", nil, -24 },
		{ 0.6, 0.73, "g", nil, 24 },
		{ 0.83, 0.73, "g" },
	},
	{
		{ 0.22, 0.18, "g", 0.27 },
		{ 0.5, 0.18, "r", 0.27 },
		{ 0.78, 0.18, "g", 0.27 },
		{ 0.22, 0.5, "g", 0.27 },
		{ 0.5, 0.5, "r", 0.27 },
		{ 0.78, 0.5, "g", 0.27 },
		{ 0.22, 0.82, "g", 0.27 },
		{ 0.5, 0.82, "r", 0.27 },
		{ 0.78, 0.82, "g", 0.27 },
	},
}

function TileFace.draw(parent, kind, isRed, set)
	local box = Instance.new("Frame")
	box.Name = "Face"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromScale(0.82, 0.86)
	box.BackgroundTransparency = 1
	box.Parent = parent
	local palette = { g = set.green, r = set.red, b = set.blue }
	local suit, rank = Tiles.suit(kind), Tiles.rank(kind)
	local function color(code)
		return isRed and set.red or palette[code]
	end
	if suit == 0 then
		glyph(box, NUMERALS[rank], 0.5, 0.25, 1, 0.54, isRed and set.red or set.ink)
		glyph(box, "萬", 0.5, 0.75, 1, 0.52, set.red)
	elseif suit == 1 then
		for _, p in PINS[rank] do
			pin(box, p[1], p[2], p[4], color(p[3]), rank == 1 and set.green or color(p[3]), set.body)
		end
	elseif suit == 2 then
		if rank == 1 then
			-- The bird: body, head, tail fan
			for i = -2, 2 do
				frame(
					box,
					0.5 + i * 0.09,
					0.76,
					0.1,
					0.36,
					i % 2 == 0 and set.green or set.blue,
					0.5,
					-i * 15
				)
			end
			frame(box, 0.5, 0.48, 0.42, 0.36, set.green, 0.5)
			frame(box, 0.52, 0.5, 0.2, 0.2, set.red, 0.5)
			frame(box, 0.42, 0.22, 0.27, 0.2, set.green, 0.5)
			frame(box, 0.24, 0.23, 0.18, 0.06, set.red, 0.4)
			frame(box, 0.39, 0.2, 0.06, 0.045, set.body, 0.5)
		else
			for _, s in STICKS[rank] do
				stick(box, s[1], s[2], 0.13, s[4] or 0.4, color(s[3]), set.body, s[5])
			end
		end
	elseif kind == Tiles.HAKU then
		local b = frame(box, 0.5, 0.5, 0.84, 0.86, set.body, 0.08)
		b.BackgroundTransparency = 1
		local s = Instance.new("UIStroke")
		s.Color = set.blue
		s.Thickness = 5
		s.Parent = b
		local inner = frame(b, 0.5, 0.5, 0.78, 0.84, set.body, 0.06)
		inner.BackgroundTransparency = 1
		local s2 = s:Clone()
		s2.Thickness = 2
		s2.Parent = inner
	else
		local c = kind == 34 and set.red or kind == 33 and set.green or set.ink
		glyph(box, HONORS[kind], 0.5, 0.5, 1.1, 0.84, c)
	end
	if isRed then
		frame(box, 0.93, 0.05, 0.13, 0.13 * ASPECT, set.red, 0.5)
	end
	return box
end

-- A flat tile for menus.
function TileFace.icon(parent, id, setId, width)
	local set = Catalog.get("tileSet", setId or "ivory")
	local h = math.round(width * 1.34)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(width, h)
	f.BackgroundColor3 = set.body
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.max(3, width // 9))
	c.Parent = f
	local edge = Instance.new("UIStroke")
	edge.Color = set.back
	edge.Thickness = math.max(1, width // 22)
	edge.Parent = f
	TileFace.draw(f, Tiles.kind(id), Tiles.isRed(id), set)
	for _, d in f:GetDescendants() do
		if d:IsA("UIStroke") and d ~= edge then
			d.Thickness = math.max(1, d.Thickness * width / 90)
		end
	end
	f.Parent = parent
	return f
end

local templates = {}
local LIP = Color3.new(1, 1, 1)
function TileFace.surface(id, setId)
	local key = setId .. Tiles.kind(id) .. (Tiles.isRed(id) and "r" or "")
	local t = templates[key]
	if not t then
		t = Instance.new("SurfaceGui")
		t.Name = "Face"
		t.Face = Enum.NormalId.Back
		t.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		t.PixelsPerStud = 200
		t.LightInfluence = 0.55
		t.Brightness = 1.15
		t.ClipsDescendants = true
		-- A pale copy just below and to the right reads as the lit lip of an engraving.
		local set = Catalog.get("tileSet", setId)
		local lip = table.clone(set)
		lip.ink, lip.red, lip.green, lip.blue = LIP, LIP, LIP, LIP
		local under = TileFace.draw(t, Tiles.kind(id), Tiles.isRed(id), lip)
		under.Position += UDim2.fromScale(0.014, 0.011)
		TileFace.draw(t, Tiles.kind(id), Tiles.isRed(id), set)
		templates[key] = t
	end
	return t:Clone()
end

return TileFace
