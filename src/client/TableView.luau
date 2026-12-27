-- Draws one table from the views the server sends. It never decides anything about the rules:
-- each update says where every tile should be, and tiles travel there from wherever they were.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)
local Tiles = require(Shared.Mahjong.Tiles)
local MeshLibrary = require("./MeshLibrary")
local TileFace = require("./TileFace")
local Materials = require("./Materials")
local Audio = require("./Audio")
local Fx = require("./Fx")
local Ui = require("./Ui")
local Locale = require("./Locale")

local U = Config.UNIT
local TableView = {}
TableView.__index = TableView

---------------------------------------------------------------- tiles

local moving = {}
local moveParts, moveFrames = {}, {}

local Tile = {}
Tile.__index = Tile

-- How far shadows lean for each stud of height; aimLamp points it away from the lamp.
local lean = Vector3.new(0.3, 0, 0.3)
local AWAY = CFrame.new(0, -60, 0)
local layer = 0

local function solid(name, size, offset)
	-- Plain-part stand-in when runtime meshes are not allowed.
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Size = size
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p, CFrame.new(offset)
end

local function newTile(parent, setId, id)
	local set = Catalog.get("tileSet", setId) or Catalog.tileSets[1]
	local T = Layout.TILE
	local body, bodyOffset = MeshLibrary.get("tile_body", U)
	local back, backOffset = MeshLibrary.get("tile_back", U)
	if not body or not back then
		body, bodyOffset =
			solid("tile_body", Vector3.new(T.X, T.Y, T.Z * 0.66), Vector3.new(0, 0, T.Z * 0.17))
		back, backOffset =
			solid("tile_back", Vector3.new(T.X, T.Y, T.Z * 0.34), Vector3.new(0, 0, -T.Z * 0.33))
	end
	body.Color, back.Color = set.body, set.back
	body.Material, back.Material =
		Enum.Material[set.material], set.backGlow and Enum.Material.Neon or Enum.Material[set.material]
	body.Reflectance, back.Reflectance = set.reflectance, set.reflectance
	if set.backGlow then
		back.Material = Enum.Material.SmoothPlastic
		back.Reflectance = 0.2
	end
	Materials.tile(body, back, set)
	local self = setmetatable({
		body = body,
		back = back,
		bo = bodyOffset,
		ko = backOffset,
		set = setId,
		cf = CFrame.new(0, -50, 0),
	}, Tile)
	local felt = parent:GetAttribute("Felt")
	local soft = felt and Materials.shadow()
	if soft then
		local pad = solid("Shadow", Vector3.new(1, 0.02, 1), Vector3.zero)
		pad.Transparency, pad.CastShadow = 1, false
		soft.Parent = pad
		pad.Parent = parent
		layer = (layer + 1) % 40 -- neighbours sit at slightly different heights so they never flicker
		self.shadow, self.soft, self.felt = pad, soft, felt + 0.004 + layer * 0.0003
	end
	if id then
		self:reveal(id)
	end
	body.Parent, back.Parent = parent, parent
	return self
end

function Tile:reveal(id)
	if self.id ~= id then
		self.id = id
		if self.gui then
			self.gui:Destroy()
		end
		self.gui = TileFace.surface(id, self.set)
		self.gui.Parent = self.body
	end
end

function Tile:place(cf)
	self.cf = cf
	self.body.CFrame = cf * self.bo
	self.back.CFrame = cf * self.ko
	if self.shadow then
		self.shadow.CFrame = self:_shade(cf)
	end
end

-- Lays the shadow under the tile: footprint from the side it rests on, longer the higher it is held.
function Tile:_shade(cf)
	local y, z = cf.YVector, cf.ZVector
	local T = Layout.TILE
	local along, w, d, tall
	if math.abs(z.Y) > 0.6 then
		along, w, d, tall = y, T.X, T.Y, T.Z
	elseif math.abs(y.Y) > 0.6 then
		along, w, d, tall = z, T.X, T.Z, T.Y
	else
		along, w, d, tall = y, T.Y, T.Z, T.X
	end
	local lift = cf.Y - self.felt - tall / 2
	if lift < -0.12 or lift > 2.2 then
		return AWAY
	end
	along = Vector3.new(along.X, 0, along.Z)
	if along.Magnitude < 1e-3 then
		along = Vector3.zAxis
	end
	local spread = 1 + math.max(lift, 0) * 0.35
	-- The pad's solid middle is half its width.
	local size = Vector3.new((w + 0.13) * 1.5 * spread, 0.02, (d + 0.13) * 1.5 * spread)
	if (size - self.shadow.Size).Magnitude > 0.01 then
		self.shadow.Size = size
	end
	local fade = 0.34 + math.clamp(lift, 0, 2) * 0.28
	if math.abs(self.soft.Transparency - fade) > 0.02 then
		self.soft.Transparency = fade
	end
	local at = Vector3.new(cf.X, self.felt - 0.01, cf.Z) + lean * (math.max(lift, 0) + tall * 0.42)
	return CFrame.lookAt(at, at + along)
end

local function smooth(a, b, x)
	x = math.clamp((x - a) / (b - a), 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

-- Down through the opening in the middle of the table: how far along the ground, and how far down.
local function sinking(t)
	return smooth(0, 0.7, t), smooth(0.52, 1, t)
end

-- opts: delay, or at (a clock time); arc (studs), spin (turns), ease, sink, done;
-- path = function(seconds) -> CFrame; queue = true starts after the move under way
function Tile:move(cf, seconds, opts)
	opts = opts or {}
	if self.goal == cf and not opts.force then
		return
	end
	self.goal = cf
	local last = opts.queue and moving[self]
	if not seconds or seconds <= 0 then
		moving[self] = nil
		self:place(cf)
		return
	end
	local m = {
		from = last and last.to or self.cf,
		to = cf,
		start = opts.at or os.clock() + (opts.delay or 0),
		seconds = seconds,
		arc = opts.arc or 0,
		spin = opts.spin or 0,
		ease = opts.ease,
		sink = opts.sink,
		path = opts.path,
		done = opts.done,
	}
	if last then
		last.next = m
	else
		moving[self] = m
	end
end

function Tile:destroy()
	moving[self] = nil
	self.body:Destroy()
	self.back:Destroy()
	if self.shadow then
		self.shadow:Destroy()
	end
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	local n = 0
	for tile, m in moving do
		local t = (now - m.start) / m.seconds
		if t >= 0 then
			t = math.min(t, 1)
			local k = m.ease == "slam" and t * t * t
				or m.ease == "glide" and smooth(0, 1, t)
				or 1 - (1 - t) ^ 3
			local cf = m.from:Lerp(m.to, k)
			if m.spin ~= 0 then
				cf *= CFrame.Angles(0, 0, (1 - k) * m.spin * math.pi * 2)
			end
			if m.path then
				cf = m.path(math.min(now - m.start, m.seconds))
			elseif m.sink then
				local along, up = sinking(t)
				local a, b = m.from.Position, m.to.Position
				cf = m.from.Rotation:Lerp(m.to.Rotation, along)
					+ Vector3.new(
						a.X + (b.X - a.X) * along,
						a.Y + (b.Y - a.Y) * up,
						a.Z + (b.Z - a.Z) * along
					)
			end
			cf += Vector3.new(0, math.sin(t * math.pi) * m.arc, 0)
			tile.cf = cf
			moveParts[n + 1], moveFrames[n + 1] = tile.body, cf * tile.bo
			moveParts[n + 2], moveFrames[n + 2] = tile.back, cf * tile.ko
			n += 2
			if tile.shadow then
				moveParts[n + 1], moveFrames[n + 1] = tile.shadow, tile:_shade(cf)
				n += 1
			end
			if t >= 1 then
				moving[tile] = m.next
				if m.done then
					task.spawn(m.done)
				end
			end
		end
	end
	if n > 0 then
		for i = #moveParts, n + 1, -1 do
			moveParts[i], moveFrames[i] = nil, nil
		end
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

TableView.newTile = newTile

---------------------------------------------------------------- table body

local function light(parent, color, brightness, range)
	return Ui.new(
		"PointLight",
		{ Color = color, Brightness = brightness, Range = range, Shadows = false, Parent = parent }
	)
end

local function auraEmbers(self, folder, skin)
	local p = solid("Embers", Vector3.new(12, 0.2, 12), Vector3.zero)
	p.Transparency = 1
	p.CFrame = self.center * CFrame.new(0, -1.2, 0)
	p.Parent = folder
	Fx.emitter(p, {
		Color = ColorSequence.new(skin.trim, skin.glow),
		Size = Fx.seq(0, 0, 0.2, 0.09, 1, 0),
		Lifetime = NumberRange.new(2, 4),
		Speed = NumberRange.new(0.6, 1.6),
		SpreadAngle = Vector2.new(20, 20),
		Rate = 14,
		LightEmission = 1,
		Brightness = 3,
	}).Enabled =
		true
end

local function auraMist(self, folder)
	local p = solid("Mist", Vector3.new(13, 0.2, 13), Vector3.zero)
	p.Transparency = 1
	p.CFrame = self.center * CFrame.new(0, -Config.TABLE_HEIGHT + 0.4, 0)
	p.Parent = folder
	Fx.emitter(p, {
		tex = "smoke",
		Color = ColorSequence.new(Color3.fromRGB(190, 255, 224)),
		Size = Fx.seq(0, 2, 1, 5),
		Transparency = Fx.seq(0, 1, 0.3, 0.86, 1, 1),
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(0.2, 0.7),
		SpreadAngle = Vector2.new(180, 10),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-12, 12),
		Rate = 7,
	}).Enabled =
		true
end

local function auraNeon(self, folder, skin)
	-- Two lights chase each other around the rim.
	local half = (Config.TABLE_HALF + 0.9) * U
	local dots = {}
	for i = 1, 16 do
		local p = solid("Chaser", Vector3.new(0.5, 0.05, 0.09), Vector3.zero)
		p.Material = Enum.Material.Neon
		p.Color = i <= 8 and skin.trim or skin.trim2
		p.Parent = folder
		dots[i] = p
	end
	self.auraStep = function(t)
		for i, p in dots do
			local s = (t * 0.10 + (i <= 8 and 0 or 0.5) - (i % 8) * 0.012) % 1 * 4
			local side, along = math.floor(s), (s % 1) * 2 - 1
			p.CFrame = self.center
				* CFrame.Angles(0, -side * math.pi / 2, 0)
				* CFrame.new(along * half, 0.26, half)
			p.Transparency = (i % 8) / 9
		end
	end
end

local function auraDragon(self, folder)
	local Dragon, Blaze = require("./Dragon"), require("./Blaze")
	local d, blaze
	local last = 0
	self.auraStep = function(t)
		d = d or Dragon.guardian(folder) -- nil until its mesh has loaded
		if d then
			-- A low fire, so the tiles stay easy to read
			blaze = blaze or Blaze.new(d, { every = 4, rate = 9, glow = 0.9, light = 3.5 })
			blaze:step(math.clamp(t - last, 0, 0.1))
			d:pose(function(back)
				return self.center * Dragon.rim(t, back)
			end, math.clamp(t - last, 0, 0.1))
		end
		last = t
	end
end

local AURAS = { embers = auraEmbers, mist = auraMist, neon = auraNeon, dragon = auraDragon }

-- From a seat, the light comes from beyond the far left corner so shadows fall towards the player,
-- with a soft fill by the camera for the faces of the player's own tiles.
function TableView:aimLamp()
	local lamp = self.lamp
	if not lamp then
		return
	end
	local rack = self.rack
	if rack and rack.camera then
		local look = rack.camera.LookVector * Vector3.new(1, 0, 1)
		local seat = CFrame.lookAt(self.center.Position, self.center.Position + look)
		local from = (seat * CFrame.new(-4.6, 8.4, -5)).Position
		-- The lamp shines from its underside, so its down axis is what points at the table.
		lean = (self.center.Position - from) * Vector3.new(1, 0, 1) / (from.Y - self.center.Y) * 0.7
		lamp.CFrame = CFrame.lookAt(from, self.center.Position) * CFrame.Angles(math.pi / 2, 0, 0)
	else
		lamp.CFrame = self.center * CFrame.new(0, 10.2, 0)
	end
	if not self.fill then
		self.fill = solid("Fill", Vector3.one * 0.1, Vector3.zero)
		self.fill.Transparency = 1
		self.fill.Parent = self.folder
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows = 9, 0.55, Color3.fromRGB(255, 240, 222), false
		l.Parent = self.fill
	end
	self.fill.CFrame = rack and rack.camera and rack.camera * CFrame.new(0, 1, -1)
		or self.center * CFrame.new(0, -40, 0)
end

function TableView:setSkin(id)
	if self.skin == id then
		return
	end
	local first = self.skin == nil
	self.skin = id
	local skin = Catalog.get("table", id)
	self.auraStep = nil
	self.skinFolder:ClearAllChildren()
	local folder = self.skinFolder
	local half = Config.TABLE_HALF * U

	local function add(name, color, material, reflectance, neon)
		local p, offset = MeshLibrary.get(name, U)
		if not p then
			return nil
		end
		p.Color = color
		p.Material = neon and Enum.Material.Neon or Enum.Material[material]
		p.Reflectance = reflectance
		p.CFrame = self.center * offset
		p.Parent = folder
		return p
	end
	local rim = add("table_rim", skin.frame, skin.frameMaterial, 0.05)
	if rim then
		Materials.frame(rim, skin)
	end
	if not rim then
		for s = 0, 3 do
			local p = solid("Rim", Vector3.new(half * 2 + 1.5, 0.75, 0.75), Vector3.zero)
			p.Color, p.Material = skin.frame, Enum.Material[skin.frameMaterial]
			p.CFrame = self.center * CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.new(0, -0.15, half + 0.37)
			p.Parent = folder
		end
	end
	local trim = add("table_trim", skin.trim, "Metal", 0.2, false)
	if trim then
		Materials.apply(trim, "metal", skin.trim)
	end
	local leg = add("table_leg", skin.frame, skin.frameMaterial, 0.05)
	if leg then
		Materials.frame(leg, skin)
	end
	if skin.trimGlow then
		for s = 0, 3 do
			local p = solid("Strip", Vector3.new(half * 2 - 1, 0.04, 0.05), Vector3.zero)
			p.Material, p.Color = Enum.Material.Neon, s % 2 == 0 and skin.trim or skin.trim2 or skin.trim
			p.CFrame = self.center * CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.new(0, 0.05, half - 0.14)
			p.Parent = folder
		end
	end
	local felt = solid("Felt", Vector3.new(half * 2 + 0.05, 0.2, half * 2 + 0.05), Vector3.zero)
	felt.Color, felt.Material = skin.felt, Enum.Material.SmoothPlastic
	felt.CFrame = self.center * CFrame.new(0, -0.1, 0)
	felt.Parent = folder
	local cloth = MeshLibrary.get("sheet", 1)
	if cloth then
		cloth.Size = Vector3.new(half * 2 + 0.05, 0.02, half * 2 + 0.05)
		cloth.CFrame = self.center * CFrame.new(0, 0.002, 0)
		cloth.Color, cloth.Material = skin.felt, Enum.Material.Fabric
		cloth.Parent = folder
		Materials.apply(cloth, "felt", skin.felt, skin.feltEdge, skin.trim)
	else
		local inner = solid("Inlay", Vector3.new(half * 1.36, 0.02, half * 1.36), Vector3.zero)
		inner.Color, inner.Material = skin.feltEdge, Enum.Material.SmoothPlastic
		inner.CFrame = self.center * CFrame.new(0, 0.001, 0)
		inner.Parent = folder
	end
	-- The pendant above the table: a warm pool of light that casts the tiles' shadows.
	local lamp = solid("Lamp", Vector3.new(3, 0.1, 3), Vector3.zero)
	lamp.Transparency, lamp.CastShadow = 1, false
	self.lamp = lamp
	self:aimLamp()
	lamp.Parent = folder
	local spot = Instance.new("SpotLight")
	spot.Face, spot.Angle, spot.Range = Enum.NormalId.Bottom, 84, 26
	spot.Color, spot.Brightness, spot.Shadows = Color3.fromRGB(255, 236, 210), 4.4, true
	spot.Parent = lamp
	light(lamp, skin.glow, 0.2, 18)
	if skin.aura then
		AURAS[skin.aura](self, folder, skin)
	end
	self.console.Color = skin.frame
	self.consoleGlow.Color = skin.trim
	self.column.Color = skin.trim
	for _, g in self.gates do
		g.edges[1].Color, g.edges[2].Color = skin.trim, skin.trim
	end
	if not first then
		Fx.ring(self.center * CFrame.new(0, 0.1, 0), skin.trim, 16, 0.9, 20)
	end
end

---------------------------------------------------------------- console

local function buildConsole(self)
	local size = 5.2 * U
	-- Four gates around the console, one per wall. Closed they are not there; open they are dark, gold-edged slots.
	self.gates = {}
	for s = 1, 4 do
		local slot = solid("Gate", Vector3.one, Vector3.zero)
		slot.Color, slot.Material, slot.CastShadow =
			Color3.fromRGB(8, 6, 8), Enum.Material.SmoothPlastic, false
		slot.Parent = self.folder
		local edges = {}
		for i = 1, 2 do
			edges[i] = solid("GateEdge", Vector3.one, Vector3.zero)
			edges[i].Material, edges[i].Reflectance = Enum.Material.Metal, 0.25
			edges[i].Parent = self.folder
		end
		self.gates[s] =
			{ slot = slot, edges = edges, light = light(slot, Color3.fromRGB(255, 206, 140), 0, 4) }
	end
	self.column = solid("Column", Vector3.new(1.3, 0.9, 0.9), Vector3.zero)
	self.column.Shape = Enum.PartType.Cylinder
	self.column.Material, self.column.Reflectance = Enum.Material.Metal, 0.15
	self.column.Parent = self.folder
	self.consoleGlow = solid("ConsoleGlow", Vector3.new(size + 0.14, 0.1, size + 0.14), Vector3.zero)
	self.consoleGlow.Material = Enum.Material.Neon
	self.consoleGlow.Parent = self.folder
	self.console = solid("Console", Vector3.new(size, 0.22, size), Vector3.zero)
	self.console.Material = Enum.Material.SmoothPlastic
	-- A top face canvas has its bottom edge towards +X; turn it to face seat 1.
	self.console.Parent = self.folder
	self.lid = Instance.new("NumberValue")
	self.lid.Changed:Connect(function(h)
		self:_setLid(h)
	end)
	self:_setLid(0)
	self.gate = Instance.new("NumberValue")
	self.gate.Changed:Connect(function(k)
		self:_setGates(k)
	end)
	self:_setGates(0)
	local gui = Ui.new("SurfaceGui", {
		Face = Enum.NormalId.Top,
		CanvasSize = Vector2.new(600, 600),
		LightInfluence = 0,
		Brightness = 1.4,
		Parent = self.console,
	})
	self.consoleGui = gui
	Ui.new(
		"Frame",
		{ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(12, 10, 14), Parent = gui }
	)
	self.roundLabel = Ui.new("TextLabel", {
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.5, 0.16),
		BackgroundTransparency = 1,
		TextScaled = true,
		FontFace = Ui.title,
		TextColor3 = Ui.color.gold,
		Text = "",
	})
	self.wallLabel = Ui.new("TextLabel", {
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.57),
		Size = UDim2.fromScale(0.4, 0.1),
		BackgroundTransparency = 1,
		TextScaled = true,
		FontFace = Ui.bold,
		TextColor3 = Ui.color.muted,
		Text = "",
	})
	self.panels = {}
	for s = 1, 4 do
		-- The canvas is seen from seat 1; every other seat reads its own edge upright.
		local holder = Ui.new("Frame", {
			Parent = gui,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Rotation = -(s - 1) * 90,
		})
		local bar = Ui.new("Frame", {
			Parent = holder,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 0.985),
			Size = UDim2.fromScale(0.62, 0.03),
			BackgroundColor3 = Ui.color.gold,
		}, { Ui.corner(UDim.new(0.5, 0)) })
		local wind = Ui.new("TextLabel", {
			Parent = holder,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.23, 0.95),
			Size = UDim2.fromScale(0.14, 0.14),
			BackgroundTransparency = 1,
			TextScaled = true,
			Text = "",
			FontFace = Ui.bold,
		})
		local score = Ui.new("TextLabel", {
			Parent = holder,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.54, 0.94),
			Size = UDim2.fromScale(0.44, 0.13),
			BackgroundTransparency = 1,
			TextScaled = true,
			Text = "",
			FontFace = Ui.title,
		})
		self.panels[s] = { bar = bar, wind = wind, score = score }
	end
end

-- Height of the lid above the felt, in studs.
function TableView:_setLid(h)
	-- A top face canvas has its bottom edge towards +X; turn it to face seat 1.
	self.console.CFrame = self.center * CFrame.new(0, 0.11 + h, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	self.consoleGlow.CFrame = self.center * CFrame.new(0, 0.05 + h, 0)
	self.column.CFrame = self.center * CFrame.new(0, h - 0.65, 0) * CFrame.Angles(0, 0, math.pi / 2)
end

---------------------------------------------------------------- the automatic table

-- Seconds from the start of a deal. Config.DEAL_SECONDS on the server covers all of it.
local DEAL = {
	collect = 0.65, -- last round's tiles go down first, when there are any
	open = 0.12, -- the gates open
	run = 0.35, -- the four rows start to move
	stop = 2.2, -- and have come out completely
	glide = 2.1, -- the rows part to their places in front of the players
	built = 2.95,
	hands = 3.0, -- the first four tiles are dealt
	round = 0.3, -- between one block of four and the next
	seat = 0.075,
	dora = 4.25,
}
local LID = 1.2

-- The way out, in tile widths along a wall's own row. A row comes up a ramp next to the console and runs on
-- to the table's edge, so the four of them make a pinwheel; then each slides in front of its player.
local RAMP_FOOT, RAMP_TOP, DEPTH = -4, 0.6, 2.1
local LANE, SHIFT, RUN = 5, 4.4, 17.9

function TableView:_setGates(k)
	local length, width = RAMP_TOP - RAMP_FOOT + 0.6, 1.62 * k
	for s, g in self.gates do
		local at = self:seatCF(s) * CFrame.new((RAMP_FOOT + RAMP_TOP) / 2 * U, 0.013, LANE * U)
		if k < 0.02 then
			at = AWAY
		end
		g.slot.Size = Vector3.new(length * U, 0.02, math.max(width, 0.05) * U)
		g.slot.CFrame = at
		g.light.Brightness = k * 1.6
		for i, e in g.edges do
			e.Size = Vector3.new(length * U, 0.05, 0.05)
			e.CFrame = at * CFrame.new(0, 0.01, (i * 2 - 3) * width / 2 * U)
		end
	end
end

-- Where a wall tile is `t` seconds into the deal. cf: its final place in seat space.
local function onTheWay(cf, t)
	local go = math.clamp((t - DEAL.run) / (DEAL.stop - DEAL.run), 0, 1)
	local ran = 0.5 - math.cos(go * math.pi) / 2
	local away = smooth(DEAL.glide, DEAL.built, t)
	local x = cf.X / U + SHIFT - RUN * (1 - ran)
	local z = cf.Z / U
	-- The ramp levels out under the last stacks as the row comes to rest.
	local depth = DEPTH * (1 - smooth(DEAL.stop - 0.45, DEAL.stop - 0.05, t))
	local k = math.clamp((x - RAMP_FOOT) / (RAMP_TOP - RAMP_FOOT), 0, 1)
	local up = k * k * (3 - 2 * k)
	local slope = depth * 6 * k * (1 - k) / (RAMP_TOP - RAMP_FOOT)
	local tilt = math.atan(slope)
	-- Upper tiles lean back with the ramp, so a stack stays one block.
	local base = 0.37
	local over = cf.Y / U - base
	return CFrame.new(
		(math.max(x, RAMP_FOOT) - SHIFT * away - math.sin(tilt) * over) * U,
		(base - depth * (1 - up) + math.cos(tilt) * over) * U,
		(LANE + (z - LANE) * away) * U
	) * CFrame.Angles(0, 0, tilt) * cf.Rotation
end

-- Wall place a hand tile is dealt from: blocks of four in turn from the dealer, then singles.
local function dealtFrom(i, order)
	if i <= 12 then
		return (i - 1) // 4 * 16 + order * 4 + (i - 1) % 4 + 1
	end
	return i == 13 and 49 + order or 53
end

local function dealtAt(i, order)
	return DEAL.hands + (i - 1) // 4 * DEAL.round + order * DEAL.seat + (i - 1) % 4 * 0.03
end

-- Brings a tile out of the table to wall place `i`.
function TableView:_bringOut(tile, i, dealer)
	local seat, cf = Layout.wall(i, dealer)
	local base = self:seatCF(seat)
	tile:place(base * onTheWay(cf, 0))
	tile:move(base * cf, DEAL.built, {
		at = self.dealStart,
		path = function(t)
			return base * onTheWay(cf, t)
		end,
	})
end

-- Last round's tiles slide to the middle and drop in under the raised console.
function TableView:_collect()
	local old = {}
	for _, group in { self.known, self.hidden[1], self.hidden[2], self.hidden[3], self.hidden[4], self.wall } do
		for _, t in group do
			table.insert(old, t)
		end
	end
	self.known, self.wall, self.hidden = {}, {}, { {}, {}, {}, {} }
	for _, t in old do
		t.body.CanQuery = false
		local at = self.center:PointToObjectSpace(t.cf.Position)
		local flat = Vector3.new(at.X, 0, at.Z)
		local spot = flat.Magnitude > 0.1 and flat.Unit * (0.9 + math.random() * 0.8) * U or Vector3.zero
		t:move(self.center * CFrame.new(spot.X, -1.2, spot.Z) * Layout.FACE_DOWN, 0.55, {
			delay = 0.1 + math.random() * 0.1,
			sink = true,
			done = function()
				t:destroy()
			end,
		})
	end
	return #old > 0
end

-- The console, the gates and the sounds of a deal.
function TableView:_runTable(collecting)
	local token = {}
	self.dealing = token
	local function at(seconds, fn)
		task.delay(self.dealStart + seconds - os.clock(), function()
			if self.dealing == token then
				fn()
			end
		end)
	end
	local inOut, sine = Enum.EasingDirection.InOut, Enum.EasingStyle.Sine
	if collecting then
		Ui.tween(self.lid, 0.28, { Value = LID }, sine, inOut)
		Audio.play("chips", 0.8, 0.85)
	else
		self.lid.Value = LID
	end
	at(0, function()
		Ui.tween(self.lid, 0.42, { Value = 0 }, sine, inOut)
		Audio.play("motor", 0.4)
	end)
	at(DEAL.open, function()
		Audio.play("latch", 0.45)
		Ui.tween(self.gate, 0.4, { Value = 1 }, sine, inOut)
	end)
	for i = 0, 4 do
		at(DEAL.run + 0.2 + i * 0.32, function()
			Audio.play("chips", 0.28 + i * 0.03, 1.1 + i * 0.04)
		end)
	end
	at(DEAL.stop - 0.05, function()
		Ui.tween(self.gate, 0.4, { Value = 0 }, sine, inOut)
	end)
	at(DEAL.built - 0.08, function()
		Audio.play("latch", 0.5, 0.8)
		Audio.play("smack", 0.55, 0.7)
		local skin = Catalog.get("table", self.skin)
		Fx.ring(self.center * CFrame.new(0, 0.06, 0), skin.trim, 15, 0.8, 14)
	end)
	at(DEAL.dora + 0.6, function()
		self.dealing = nil
	end)
	for i = 0, 3 do
		at(DEAL.hands + 0.42 + i * DEAL.round, function()
			Audio.play("smack", 0.5)
		end)
	end
end

---------------------------------------------------------------- view

function TableView.new(id, center)
	local self = setmetatable({}, TableView)
	self.id = id
	self.center = center
	self.folder = Instance.new("Folder")
	self.folder.Name = "TableView" .. id
	self.folder.Parent = workspace
	self.skinFolder = Instance.new("Folder")
	self.skinFolder.Name = "Skin"
	self.skinFolder.Parent = self.folder
	self.tileFolder = Instance.new("Folder")
	self.tileFolder.Name = "Tiles"
	self.tileFolder:SetAttribute("Felt", center.Y + 0.012)
	self.tileFolder.Parent = self.folder
	self.known = {} -- [tile id] = Tile
	self.hidden = { {}, {}, {}, {} }
	self.wall = {} -- [draw order] = Tile
	self.sticks = {}
	self.locked = false
	self.look = Catalog.defaults
	buildConsole(self)
	self:setSkin(self.look.table)
	return self
end

-- look: { table, tileSet }. Everybody sees tables and tiles in a look of their own; nobody else's is ever drawn.
-- The table changes at once, tiles already out change with the next update.
function TableView:dress(look)
	self.look = look
	self:setSkin(look.table)
end

-- The tile itself, or its double when it still wears another set.
function TableView:_dressed(t)
	if t.set == self.look.tileSet then
		return t
	end
	local fresh: any = newTile(self.tileFolder, self.look.tileSet, t.id)
	fresh:place(t.cf)
	t:destroy()
	return fresh
end

-- Lowers the wall through the felt so nothing stands between the camera and the winning hand.
-- The next deal raises a fresh one.
function TableView:sinkWall()
	for i, t in self.wall do
		t:move(t.cf - Vector3.new(0, 1.6, 0), 0.4, { delay = (i % 34) * 0.006 })
	end
end

function TableView:step(t)
	if self.auraStep then
		self.auraStep(t)
	end
end

function TableView:clear()
	for _, t in self.known do
		t:destroy()
	end
	for s = 1, 4 do
		for _, t in self.hidden[s] do
			t:destroy()
		end
		self.hidden[s] = {}
	end
	for _, t in self.wall do
		t:destroy()
	end
	for _, p in self.sticks do
		p:Destroy()
	end
	self.known, self.wall, self.sticks = {}, {}, {}
	self.view = nil
	self.dealing = nil
	Ui.tween(self.gate, 0.1, { Value = 0 })
	Ui.tween(self.lid, 0.1, { Value = 0 })
	self.roundLabel.Text, self.wallLabel.Text = "", ""
	for s = 1, 4 do
		self.panels[s].score.Text, self.panels[s].wind.Text = "", ""
	end
end

function TableView:seatCF(seat)
	return Layout.seat(self.center, seat)
end

local WIND_GLYPH = { [28] = "東", [29] = "南", [30] = "西", [31] = "北" }

function TableView:_console(v)
	self.roundLabel.Text = Locale.t("east") .. " " .. v.hand
	self.wallLabel.Text = (v.honba > 0 and Locale.t("honba", v.honba) .. "  " or "")
		.. Locale.t("wall", v.wallLeft)
	for s = 1, 4 do
		local p, seat = self.panels[s], v.seats[s]
		p.wind.Text = WIND_GLYPH[seat.wind]
		p.wind.TextColor3 = seat.wind == 28 and Ui.color.red or Ui.color.muted
		p.score.Text = Locale.number(seat.score)
		p.score.TextColor3 = s == v.you and Ui.color.gold or Ui.color.paper
		local active = v.phase == "turn" and v.turn == s
		p.bar.BackgroundTransparency = active and 0 or 0.86
	end
end

function TableView:_wall(v, dealing)
	local last = 136 - v.kans
	local flipped = {}
	for i, id in v.dora do
		flipped[121 + i * 2] = id
	end
	for i = 1, 136 do
		local want = i >= v.cursor and i <= last or flipped[i] ~= nil
		local t = self.wall[i]
		if want then
			local seat, cf = Layout.wall(i, v.dealer)
			if t then
				local fresh = self:_dressed(t)
				if fresh ~= t then -- one still on its way out of the table would stop where it was
					fresh:place(self:seatCF(seat) * cf * CFrame.Angles(t.id and math.pi or 0, 0, 0))
				end
				t = fresh
				self.wall[i] = t
			else
				t = newTile(self.tileFolder, self.look.tileSet)
				self.wall[i] = t
				local goal = self:seatCF(seat) * cf
				if dealing then
					self:_bringOut(t, i, v.dealer)
				else
					t:place(goal)
				end
			end
			if flipped[i] and not t.id then
				t:reveal(flipped[i])
				t:move(self:seatCF(seat) * cf * CFrame.Angles(math.pi, 0, 0), 0.4, {
					arc = 0.7,
					ease = "glide",
					at = dealing and self.dealStart + DEAL.dora or nil,
					delay = 0.1,
					queue = dealing,
				})
			end
		elseif t then
			t:destroy()
			self.wall[i] = nil
		end
	end
end

function TableView:_wallSpot(i, dealer)
	local seat, cf = Layout.wall(math.clamp(i, 1, 136), dealer)
	return self:seatCF(seat) * cf
end

-- Own tiles float in front of the camera so they stay large on every screen.
function TableView:rackCF(slot, raised)
	local r = self.rack
	return r.camera
		* CFrame.new((slot - (r.slots + 1) / 2) * 1.03 * U, r.y + (raised or 0) * U, -r.distance)
		* CFrame.Angles(-0.12, 0, 0)
end

function TableView:_rackLayout(seatView)
	local melds = 0
	for _, m in seatView.melds do
		melds += (m.type == "ankan" or m.type == "minkan") and 4 or 3
	end
	self.rack.slots = #seatView.hand + 0.5 + (melds > 0 and melds + 0.5 + #seatView.melds * 0.3 or 0)
end

function TableView:_known(id, spawnAt)
	local t = self.known[id]
	if t then
		t = self:_dressed(t)
	else
		t = newTile(self.tileFolder, self.look.tileSet, id)
		t:place(spawnAt)
	end
	self.known[id] = t
	return t
end

-- events decide how things travel; the view decides where they end up.
function TableView:apply(v, events)
	local dealing, drew, discarded, called = false, nil, nil, nil
	for _, e in events do
		if e.type == "deal" then
			dealing = true
		elseif e.type == "draw" then
			drew = e
		elseif e.type == "discard" then
			discarded = e
		elseif e.type == "call" then
			called = e
		end
	end
	if dealing then
		local collecting = self:_collect()
		self:clear()
		-- One clock for every tile; the head start covers the time it takes to make them all.
		self.dealStart = os.clock() + (collecting and DEAL.collect or 0.2)
		self:_runTable(collecting)
	end
	self.view = v
	self:_console(v)
	if self.locked then
		return
	end
	self:_wall(v, dealing)
	local own: any = v.you and self.rack and v.seats[v.you].hand
	if own then
		self:_rackLayout(v.seats[v.you])
	end

	local wanted = {}
	for s = 1, 4 do
		local seat = v.seats[s]
		local base = self:seatCF(s)
		local melds = #seat.melds
		local order = (s - v.dealer) % 4
		local handCenter = base * Layout.hand(math.max(1, seat.count // 2), math.max(1, seat.count), melds)

		-- Pond
		local riichiAt, index = nil, 0
		for _, d in seat.discards do
			if not d.calledBy then
				index += 1
				if d.riichi and not riichiAt then
					riichiAt = index
				end
			elseif d.riichi and not riichiAt then
				riichiAt = index + 1 -- the next tile takes over the sideways mark
			end
		end
		index = 0
		for _, d in seat.discards do
			if not d.calledBy then
				index += 1
				wanted[d.tile] = true
				local isNew = not self.known[d.tile]
				local from = handCenter
				if isNew and #self.hidden[s] > 0 then
					from = self.hidden[s][d.tsumogiri and #self.hidden[s] or math.random(#self.hidden[s])].cf
				end
				local t = self:_known(d.tile, from)
				local goal = base * Layout.pond(index, riichiAt)
				if discarded and discarded.tile == d.tile then
					local hard = discarded.riichi
					t:move(goal, hard and 0.42 or 0.26, {
						arc = hard and 2.2 or 0.7,
						spin = hard and 1 or 0,
						ease = "slam",
						done = function()
							self:_landed(goal, hard, Catalog.get("tileSet", self.look.tileSet))
						end,
					})
				else
					t:move(goal, 0.25)
				end
			end
		end

		-- Melds. In the rack for the local player, on the felt for everyone else.
		if own and s == v.you then
			local slot = #seat.hand + 1.5
			for _, m in seat.melds do
				for i, id in m.tiles do
					wanted[id] = true
					local t = self:_known(id, handCenter)
					local cf = self:rackCF(slot)
					if m.type == "kakan" and i == 4 then
						cf = self:rackCF(slot - 2, 0.62) * CFrame.new(0, 0, 0.1)
						slot -= 1
					elseif m.type == "ankan" and (i == 1 or i == 4) then
						cf *= CFrame.Angles(0, math.pi, 0)
					end
					t:move(cf, 0.3, { arc = 0.3 })
					slot += 1
				end
				slot += 0.3
			end
		else
			for _, p in Layout.melds(seat.melds, s) do
				wanted[p.id] = true
				local t = self:_known(p.id, handCenter)
				t:move(base * p.cf, 0.32, { arc = 0.5, ease = "slam" })
			end
		end

		-- Hand
		if own and s == v.you then
			for _, h in self.hidden[s] do
				h:destroy()
			end
			self.hidden[s] = {}
			local n = #seat.hand
			for i, id in seat.hand do
				wanted[id] = true
				local isNew = not self.known[id]
				local t: any = self:_known(id, self:_wallSpot(drew and v.cursor - 1 or i * 2, v.dealer))
				local gap = v.drawn and i == n
				t.slot = i + (gap and 0.5 or 0)
				t.own = true
				t.body.CanQuery = true
				local goal = self:rackCF(t.slot, self.raised == id and 0.3 or 0)
				if dealing then
					self:_bringOut(t, dealtFrom(i, order), v.dealer)
					t:move(
						goal,
						0.55,
						{ at = self.dealStart + dealtAt(i, order), arc = 0.9, ease = "glide", queue = true }
					)
				elseif isNew then
					t:move(goal, 0.3, { arc = 0.4 })
				else
					t:move(goal, 0.16)
				end
			end
		else
			local list = self.hidden[s]
			while #list > seat.count do
				-- Drop the drawn tile when it was thrown straight back, any other otherwise.
				local at = discarded and discarded.seat == s and discarded.tsumogiri and #list
					or math.random(#list)
				local gone: any = table.remove(list, at)
				gone:destroy()
			end
			while #list < seat.count do
				local t = newTile(self.tileFolder, self.look.tileSet)
				t:place(self:_wallSpot(drew and v.cursor - 1 or #list * 2 + s, v.dealer))
				table.insert(list, t)
			end
			local gapped = v.hasDrawn and v.turn == s
			for i, t in list do
				t = self:_dressed(t)
				list[i] = t
				local count = gapped and seat.count - 1 or seat.count
				local goal = base * Layout.hand(i, math.max(count, 1), melds, gapped and i == seat.count)
				if dealing then
					self:_bringOut(t, dealtFrom(i, order), v.dealer)
					t:move(
						goal,
						0.55,
						{ at = self.dealStart + dealtAt(i, order), arc = 1, ease = "glide", queue = true }
					)
				else
					t:move(goal, 0.2, { arc = drew and drew.seat == s and i == seat.count and 0.4 or 0 })
				end
			end
		end

		-- Riichi stick
		if seat.riichi and not self.sticks[s] then
			local p = solid("RiichiStick", Vector3.new(2.6, 0.12, 0.2) * U * 1.2, Vector3.zero)
			p.Color, p.Material = Color3.fromRGB(250, 246, 236), Enum.Material.SmoothPlastic
			local gui = Ui.new("SurfaceGui", {
				Face = Enum.NormalId.Top,
				Parent = p,
				CanvasSize = Vector2.new(260, 20),
				LightInfluence = 0.3,
			})
			Ui.new("Frame", {
				Parent = gui,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(13, 13),
				BackgroundColor3 = Ui.color.red,
			}, { Ui.corner(UDim.new(0.5, 0)) })
			p.CFrame = base * Layout.stick * CFrame.new(0, 2.2, 1.5) * CFrame.Angles(0.8, 0.6, 0)
			p.Parent = self.folder
			Ui.tween(p, 0.35, { CFrame = base * Layout.stick }, Enum.EasingStyle.Bounce)
			self.sticks[s] = p
		end
	end

	for id, t in self.known do
		if not wanted[id] then
			t:destroy()
			self.known[id] = nil
		elseif t.own and not (own and table.find(own, id)) then
			t.own = false
			t.body.CanQuery = false
			t:shade(false)
		end
	end
	if called then
		task.delay(0.22, Audio.play, "smack", 0.9)
	end
end

function TableView:_landed(goal, hard, set)
	Audio.play("smack", hard and 1 or 0.55)
	if hard then
		Audio.play("boom", 0.8)
		Fx.ring(CFrame.new(goal.Position), set.fx[1], 9, 0.7)
		Fx.sparks(CFrame.new(goal.Position), set.fx, 26, 1.1)
		Fx.shake(0.55)
	else
		Fx.dust(CFrame.new(goal.Position), 3, 0.5)
	end
end

function Tile:shade(dim)
	if self.dim == dim then
		return
	end
	self.dim = dim
	local set = Catalog.get("tileSet", self.set)
	Ui.tween(self.body, 0.15, { Color = dim and set.body:Lerp(Color3.new(0, 0, 0), 0.5) or set.body })
end

-- Stands your own hand on the felt while the camera is somewhere else; in the rack it would hang in the air.
function TableView:lowerRack()
	local v = self.view
	local mine = v and v.you and v.seats[v.you]
	if not mine then
		return
	end
	local base = self:seatCF(v.you)
	for _, t in self.known do
		if t.own and t.slot then
			t:move(base * Layout.hand(t.slot, #mine.hand, #mine.melds), 0.3)
		end
	end
end

-- Keeps the rack in front of a camera that is on the move.
function TableView:carryRack(cf, distance, y)
	local r = self.rack
	r.camera, r.distance, r.y = cf, distance, y
	local v = self.view
	if self.locked or not (v and v.you) then
		return
	end
	for id, t in self.known do
		if t.own and t.slot and not self.dealing then
			t:move(self:rackCF(t.slot, self.raised == id and 0.3 or 0), 0)
		end
	end
end

-- Refits the rack after the camera or window changed.
function TableView:refit()
	self:aimLamp()
	local v = self.view
	if not (v and v.you and self.rack and not self.locked) then
		return
	end
	for _, t in self.known do
		if t.own and t.slot then
			t:move(self:rackCF(t.slot, self.raised == t.id and 0.3 or 0), 0.12)
		end
	end
end

function TableView:raise(id)
	if self.raised == id then
		return
	end
	self.raised = id
	self:refit()
end

-- Tiles of a kind light up so you can see what is already gone.
function TableView:highlight(kind)
	for id, t in self.known do
		if not t.own then
			t:shade(kind ~= nil and Tiles.kind(id) ~= kind)
		end
	end
end

return TableView
