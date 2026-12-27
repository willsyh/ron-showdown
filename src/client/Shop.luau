local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Catalog = require(Shared.Catalog)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Ui = require("./Ui")
local Hud = require("./Hud")
local Locale = require("./Locale")
local MeshLibrary = require("./MeshLibrary")
local TileFace = require("./TileFace")
local Materials = require("./Materials")
local TableView = require("./TableView")
local Clips = require("./Clips")
local Performer = require("./Performer")
local Dragon = require("./Dragon")

local new, C, L = Ui.new, Ui.color, Locale.t
local UO, US, U2, V2 = UDim2.fromOffset, UDim2.fromScale, UDim2.new, Vector2.new
local U = Config.UNIT

local Shop: any = {}
local profile = {
	equipped = table.clone(Catalog.defaults),
	owned = { table = {}, tileSet = {}, celebration = {} },
	wins = 0,
}
local slot, chosen = "table", nil
local prices = {}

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
	Size = UO(1080, 590),
	BackgroundColor3 = C.panel,
}, { Ui.corner(14), Ui.stroke(C.line) }))
local tabs = new(
	"Frame",
	{ Parent = box, Position = UO(24, 20), Size = UO(560, 44), BackgroundTransparency = 1 },
	{ Ui.list(Enum.FillDirection.Horizontal, 8) }
)
local list = new("ScrollingFrame", {
	Parent = box,
	Position = UO(24, 80),
	Size = UO(420, 486),
	BackgroundTransparency = 1,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.line,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UO(0, 0),
}, { Ui.list(Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top) })
local stage = new(
	"Frame",
	{ Parent = box, Position = UO(464, 80), Size = UO(592, 486), BackgroundColor3 = C.ink },
	{ Ui.corner(12) }
)
local viewport = new("ViewportFrame", {
	Parent = stage,
	Size = U2(1, 0, 1, -128),
	BackgroundTransparency = 1,
	Ambient = Color3.fromRGB(150, 140, 136),
	LightColor = Color3.fromRGB(255, 240, 220),
	LightDirection = Vector3.new(-0.5, -1, -0.4),
})
local world = new("WorldModel", { Parent = viewport })
local camera = new("Camera", { Parent = viewport, FieldOfView = 36 })
viewport.CurrentCamera = camera
local faces = new("Frame", {
	Parent = stage,
	AnchorPoint = V2(0.5, 1),
	Position = U2(0.5, 0, 1, -140),
	Size = UO(560, 90),
	BackgroundTransparency = 1,
}, { Ui.list(Enum.FillDirection.Horizontal, 8, Enum.HorizontalAlignment.Center) })
local title = new("TextLabel", {
	Parent = stage,
	AnchorPoint = V2(0, 1),
	Position = U2(0, 24, 1, -76),
	Size = UO(350, 36),
	BackgroundTransparency = 1,
	FontFace = Ui.title,
	TextSize = 30,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
})
local blurb = new("TextLabel", {
	Parent = stage,
	AnchorPoint = V2(0, 1),
	Position = U2(0, 24, 1, -24),
	Size = UO(340, 46),
	BackgroundTransparency = 1,
	TextSize = 17,
	TextColor3 = C.muted,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
})
local action = new("Frame", {
	Parent = stage,
	AnchorPoint = V2(1, 1),
	Position = U2(1, -24, 1, -32),
	Size = UO(190, 56),
	BackgroundTransparency = 1,
})

local animate, cleanup

local function owns(item)
	return profile.owned[item.slot][item.id] == true
end

local function priceText(item)
	return tostring(prices[item.passId] or item.price or "?")
end

local function clearPreview()
	animate = nil
	if cleanup then
		cleanup()
		cleanup = nil
	end
	world:ClearAllChildren()
	for _, c in faces:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function put(name, color, material, reflectance, cf)
	local p, offset = MeshLibrary.get(name, U)
	if p then
		p.Color, p.Material, p.Reflectance = color, material, reflectance or 0
		p.CFrame = cf * offset
		p.Parent = world
	end
	return p, offset
end

local function block(size, cf, color, material)
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, material
	p.Parent = world
	return p
end

local function previewTable(item)
	local half = Config.TABLE_HALF * U
	local material = Enum.Material[item.frameMaterial]
	local rim = put("table_rim", item.frame, material, 0.05, CFrame.new())
	local trim = put("table_trim", item.trim, Enum.Material.Metal, 0.2, CFrame.new())
	local leg = put("table_leg", item.frame, material, 0.05, CFrame.new())
	if rim and trim and leg then
		Materials.frame(rim, item)
		Materials.frame(leg, item)
		Materials.apply(trim, "metal", item.trim)
	end
	local cloth = MeshLibrary.get("sheet", 1)
	if cloth then
		cloth.Size = Vector3.new(half * 2, 0.02, half * 2)
		cloth.CFrame = CFrame.new(0, 0.012, 0)
		cloth.Color = item.felt
		cloth.Parent = world
		Materials.apply(cloth, "felt", item.felt, item.feltEdge, item.trim)
	end
	block(
		Vector3.new(half * 2, 0.2, half * 2),
		CFrame.new(0, -0.1, 0),
		item.felt,
		Enum.Material.SmoothPlastic
	)
	block(Vector3.new(2.4, 0.2, 2.4), CFrame.new(0, 0.1, 0), item.frame, Enum.Material.SmoothPlastic)
	if item.trimGlow then
		for s = 0, 3 do
			block(
				Vector3.new(half * 2 - 1, 0.05, 0.07),
				CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.new(0, 0.05, half - 0.14),
				s % 2 == 0 and item.trim or item.trim2 or item.trim,
				Enum.Material.Neon
			)
		end
	end
	local dragon
	local last = 0
	animate = function(t)
		local a = t * 0.35
		camera.CFrame =
			CFrame.lookAt(Vector3.new(math.sin(a) * 19, 10.5, math.cos(a) * 19), Vector3.new(0, -1, 0))
		if item.aura == "dragon" then
			dragon = dragon or Dragon.guardian(world) -- nil until its mesh has loaded
		end
		if dragon then
			dragon:pose(function(back)
				return Dragon.rim(t * 1.5, back)
			end, math.clamp(t - last, 0, 0.1))
		end
		last = t
	end
end

local function previewTiles(item)
	local material = Enum.Material[item.material]
	local pieces = {}
	for i = 1, 3 do
		local body, bo = put("tile_body", item.body, material, item.reflectance, CFrame.new())
		local back, ko = put("tile_back", item.back, material, item.reflectance, CFrame.new())
		if body and back then
			Materials.tile(body, back, item)
			table.insert(pieces, { body = body, bo = bo, back = back, ko = ko, i = i })
		end
	end
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.55, 3.3), Vector3.new(0, -0.18, 0))
	for _, id in { 17, 40, 73, 125, 133, 129 } do
		TileFace.icon(faces, id, item.id, 62)
	end
	animate = function(t)
		for _, p in pieces do
			local cf = CFrame.new((p.i - 2) * 0.72, 0.12 + math.sin(t * 1.6 + p.i) * 0.05, 0)
				* CFrame.Angles(0.12, t * 0.8 + p.i * 0.9, 0)
			p.body.CFrame, p.back.CFrame = cf * p.bo, cf * p.ko
		end
	end
end

local function previewCelebration(item)
	local set = Catalog.get("tileSet", profile.equipped.tileSet)
	local skin = Catalog.get("table", profile.equipped.table)
	local clip = Clips.get(item.id)
	block(Vector3.new(13, 0.3, 13), CFrame.new(0, -0.15, 0), skin.felt, Enum.Material.SmoothPlastic)
	local tiles = {}
	for i = 1, 14 do
		tiles[i] = TableView.newTile(world, set.id, nil)
	end
	local character = Players.LocalPlayer.Character
	local performer = character and Performer.new(character, world, true)
	cleanup = function()
		if performer then
			performer:destroy()
		end
	end
	local began
	animate = function(t)
		began = began or t
		local at = math.max(0, (t - began) % (clip.duration + 0.8))
		local s = Clips.sample(clip, at)
		for i, tile in tiles do
			tile:place(s.tiles[i])
		end
		if performer then
			performer:pose(
				CFrame.new(s.x, performer.hip - Config.TABLE_HEIGHT, s.z) * CFrame.Angles(0, s.yaw, 0),
				s.waist,
				s.head,
				s.right,
				s.left
			)
		end
		camera.CFrame = CFrame.lookAt(Vector3.new(1.4, 3.6, -3.6), Vector3.new(0, 1.0, 6))
		camera.FieldOfView = 46
	end
end

local render
local note -- who gets to see what is on sale here

local function show(item)
	chosen = item
	clearPreview()
	camera.FieldOfView = 36
	title.Text = item.name
	blurb.Text = Locale.pick(item.blurb)
	if item.slot == "table" then
		previewTable(item)
	elseif item.slot == "tileSet" then
		previewTiles(item)
	else
		previewCelebration(item)
	end
	action:ClearAllChildren()
	local props = { Parent = action, Size = US(1, 1), TextSize = 21, FontFace = Ui.title }
	if profile.equipped[item.slot] == item.id then
		props.Text = L("equipped")
		Ui.button(props, "quiet", function() end)
	elseif owns(item) then
		props.Text = L("equip")
		Ui.button(props, "primary", function()
			Net.Equip:FireServer(item.slot, item.id)
		end)
	elseif item.needWins then
		props.Text = L("needWins", math.min(profile.wins, item.needWins), item.needWins)
		Ui.button(props, "quiet", function() end)
	else
		props.Text = item.passId == 0 and L("soon") or L("buy", priceText(item))
		Ui.button(props, item.passId == 0 and "quiet" or "primary", function()
			Net.Buy:FireServer(item.slot, item.id)
		end)
	end
end

local SOURCES = { table = Catalog.tables, tileSet = Catalog.tileSets, celebration = Catalog.celebrations }

render = function()
	note.Text = L(slot == "celebration" and "seenByAll" or "seenByYou")
	for _, c in tabs:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, t in { { "table", "tables" }, { "tileSet", "tileSets" }, { "celebration", "celebrations" } } do
		Ui.button(
			{
				Parent = tabs,
				LayoutOrder = i,
				Size = UO(150, 44),
				Text = L(t[2]),
				TextSize = 19,
				FontFace = Ui.title,
			},
			slot == t[1] and "primary" or "quiet",
			function()
				slot = t[1]
				chosen = Catalog.get(slot, profile.equipped[slot])
				render()
			end
		)
	end
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, item in SOURCES[slot] do
		local on = profile.equipped[slot] == item.id
		local b = Ui.button(
			{ Parent = list, LayoutOrder = i, Size = UO(408, 72), Text = "" },
			"quiet",
			function()
				chosen = item
				render()
			end
		)
		if chosen == item then
			Ui.stroke(C.gold, 2).Parent = b
		end
		local a1 = item.felt or item.body or C.red
		local a2 = item.trim or item.back or C.gold
		local swatch = new(
			"Frame",
			{ Parent = b, Position = UO(12, 12), Size = UO(48, 48), BackgroundColor3 = a2 },
			{ Ui.corner(8) }
		)
		new("Frame", {
			Parent = swatch,
			AnchorPoint = V2(0.5, 0.5),
			Position = US(0.5, 0.5),
			Size = UO(36, 36),
			BackgroundColor3 = a1,
		}, { Ui.corner(5) })
		new("TextLabel", {
			Parent = b,
			Position = UO(74, 0),
			Size = U2(0, 190, 1, 0),
			BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			FontFace = Ui.bold,
			TextSize = 20,
			Text = item.name,
		})
		local state = on and L("equipped")
			or owns(item) and ""
			or item.needWins and L("needWins", math.min(profile.wins, item.needWins), item.needWins)
			or item.passId == 0 and L("soon")
			or "R$ " .. priceText(item)
		new("TextLabel", {
			Parent = b,
			AnchorPoint = V2(1, 0),
			Position = U2(1, -16, 0, 0),
			Size = U2(0, 130, 1, 0),
			BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = Ui.bold,
			TextSize = 16,
			TextColor3 = on and C.green or C.gold,
			Text = state,
		})
	end
	show(chosen or Catalog.get(slot, profile.equipped[slot]))
end

Ui.button(
	{
		Parent = box,
		AnchorPoint = V2(1, 0),
		Position = U2(1, -24, 0, 20),
		Size = UO(44, 44),
		Text = "X",
		TextSize = 20,
	},
	"quiet",
	function()
		Shop.close()
	end
)
note = new("TextLabel", {
	Parent = box,
	AnchorPoint = V2(1, 0),
	Position = U2(1, -84, 0, 20),
	Size = UO(330, 44),
	BackgroundTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 15,
	TextColor3 = C.muted,
})

function Shop.open()
	root.Visible = true
	Hud.cover(true)
	chosen = Catalog.get(slot, profile.equipped[slot])
	Hud.rescale()
	render()
end

function Shop.close()
	root.Visible = false
	Hud.cover(false)
	clearPreview()
end

function Shop.isOpen()
	return root.Visible
end

-- The table and tiles to draw for this player: what they chose, as long as it is theirs.
function Shop.wearing()
	local out = {}
	for _, kind in { "table", "tileSet" } do
		local item = Catalog.get(kind, profile.equipped[kind])
		out[kind] = item and owns(item) and item.id or Catalog.defaults[kind]
	end
	return out
end

function Shop.profile(p)
	profile = p
	if root.Visible then
		render()
	end
end

RunService.PreRender:Connect(function()
	if root.Visible and animate then
		animate(os.clock())
	end
end)

-- Real prices come from Roblox, so regional pricing and sales show correctly.
task.spawn(function()
	for _, items in Catalog.all do
		for _, item in items do
			if item.passId and item.passId > 0 then
				local ok, info = pcall(
					MarketplaceService.GetProductInfoAsync,
					MarketplaceService,
					item.passId,
					Enum.InfoType.GamePass
				)
				if ok and info then
					prices[item.passId] = info.PriceInRobux
				end
			end
		end
	end
end)

return Shop
