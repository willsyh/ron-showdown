-- Builds the hall. Table tops are drawn by each client, because every player sees their own skin.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Config = require(ReplicatedStorage.Shared.Config)

local World = {}

local rgb = Color3.fromRGB
local WALNUT, DARK, GOLD, PLASTER, LACQUER =
	rgb(58, 36, 26), rgb(26, 20, 20), rgb(214, 168, 88), rgb(62, 40, 38), rgb(112, 26, 28)

local BRUSH = Font.new("rbxasset://fonts/families/PermanentMarker.json")
local PLAIN = Font.fromEnum(Enum.Font.GothamMedium)
local CYLINDER, UPRIGHT = Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.pi / 2)

local function part(parent, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- How clients texture a part (see client/Room): finish, optional gold line work, optional list of faces.
local function dress(p, finish, trim, faces, trimColor)
	p:SetAttribute("Finish", finish)
	p:SetAttribute("Trim", trim)
	p:SetAttribute("Faces", faces)
	p:SetAttribute("TrimColor", trimColor)
	return p
end

local function light(parent, brightness, range, color)
	local l = Instance.new("PointLight")
	l.Brightness, l.Range, l.Color, l.Shadows = brightness, range, color, false
	l.Parent = parent
	return l
end

local function chair(parent, cf, seat)
	local model = Instance.new("Model")
	model.Name = "Chair" .. seat
	part(model, Vector3.new(2.4, 0.35, 2.2), cf * CFrame.new(0, 1.75, 0), LACQUER, Enum.Material.Leather)
	part(model, Vector3.new(2.6, 0.2, 2.4), cf * CFrame.new(0, 1.5, 0), WALNUT, Enum.Material.Wood)
	part(
		model,
		Vector3.new(2.4, 2.8, 0.3),
		cf * CFrame.new(0, 3.2, 1.15) * CFrame.Angles(0.1, 0, 0),
		LACQUER,
		Enum.Material.Leather
	)
	part(
		model,
		Vector3.new(2.7, 0.22, 0.42),
		cf * CFrame.new(0, 4.65, 1.3),
		GOLD,
		Enum.Material.Metal,
		{ Reflectance = 0.15 }
	)
	for _, x in { -1.05, 1.05 } do
		for _, z in { -0.95, 0.95 } do
			part(
				model,
				Vector3.new(0.22, 1.45, 0.22),
				cf * CFrame.new(x, 0.72, z),
				WALNUT,
				Enum.Material.Wood
			)
		end
	end
	model.Parent = parent
end

local function lantern(parent, position)
	local cord = part(parent, Vector3.new(0.08, 5, 0.08), CFrame.new(position + Vector3.new(0, 3.6, 0)), DARK)
	cord.CanCollide = false
	local body = part(
		parent,
		Vector3.new(2.6, 2.2, 2.2),
		CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2),
		rgb(176, 88, 46),
		Enum.Material.Neon,
		{
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Transparency = 0.12,
		}
	)
	for _, y in { -1.35, 1.35 } do
		part(
			parent,
			Vector3.new(0.25, 1.7, 1.7),
			CFrame.new(position + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			GOLD,
			Enum.Material.Metal,
			{
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
			}
		)
	end
	light(body, 0.5, 40, rgb(255, 222, 190))
end

-- Lettering on the +Z face of a board. PixelsPerStud stays low; the boards are read from afar.
local function sign(parent, cf, size, text, sub, color, back)
	local board = part(parent, size, cf, back or DARK, Enum.Material.Wood)
	board:SetAttribute("Finish", "none")
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
	local function line(y, h, words, font, tint)
		local t = Instance.new("TextLabel")
		t.AnchorPoint, t.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, y)
		t.Size = UDim2.fromScale(0.92, h)
		t.BackgroundTransparency = 1
		t.Text, t.TextColor3, t.FontFace, t.TextScaled = words, tint, font, true
		t.Parent = gui
	end
	if text ~= "" then
		line(sub and 0.08 or 0.1, sub and 0.56 or 0.8, text, BRUSH, color or rgb(255, 214, 132))
	end
	if sub then
		line(0.68, 0.2, sub, PLAIN, rgb(236, 220, 204))
	end
	return board
end

local function box(parent, size, x, y, z, color, material, props)
	return part(parent, size, CFrame.new(x, y, z), color, material, props)
end

-- Paper screen with a wooden lattice.
local function screen(parent, cf, w, h)
	dress(
		part(parent, Vector3.new(w, h, 0.12), cf, rgb(238, 220, 190), nil, { Transparency = 0.05 }),
		"paper"
	)
	for i = 0, 4 do
		part(
			parent,
			Vector3.new(0.16, h, 0.3),
			cf * CFrame.new((i / 4 - 0.5) * w, 0, 0),
			WALNUT,
			Enum.Material.Wood
		)
	end
	for i = 0, 3 do
		part(
			parent,
			Vector3.new(w, 0.16, 0.28),
			cf * CFrame.new(0, (i / 3 - 0.5) * h, 0),
			WALNUT,
			Enum.Material.Wood
		)
	end
end

local function bamboo(parent, x, y, z)
	local floor = CFrame.new(x, y, z)
	part(
		parent,
		Vector3.new(1.8, 2, 2),
		floor * CFrame.new(0, 0.9, 0) * UPRIGHT,
		rgb(38, 44, 58),
		nil,
		{ Shape = CYLINDER }
	)
	part(
		parent,
		Vector3.new(0.2, 2.2, 2.2),
		floor * CFrame.new(0, 1.8, 0) * UPRIGHT,
		GOLD,
		Enum.Material.Metal,
		{ Shape = CYLINDER }
	)
	for i = 1, 5 do
		local a = i * 1.256
		local h = 5 + (i * 7 % 4)
		local stem = floor
			* CFrame.new(math.cos(a) * 0.5, 1.6, math.sin(a) * 0.5)
			* CFrame.Angles(math.sin(a) * 0.09, 0, -math.cos(a) * 0.09)
		part(
			parent,
			Vector3.new(h, 0.2, 0.2),
			stem * CFrame.new(0, h / 2, 0) * UPRIGHT,
			rgb(86, 112, 58),
			nil,
			{ Shape = CYLINDER, CanCollide = false }
		)
		for k = 1, 3 do
			local leaf = stem * CFrame.new(0, h * (0.45 + k * 0.17), 0) * CFrame.Angles(0, a + k * 2.1, 0.5)
			part(
				parent,
				Vector3.new(1.7, 0.05, 0.42),
				leaf * CFrame.new(0.8, 0, 0),
				rgb(58, 88 + k * 8, 46),
				nil,
				{ CanCollide = false }
			)
		end
	end
end

local function sofa(parent, cf, color)
	part(parent, Vector3.new(9, 1.1, 3.2), cf * CFrame.new(0, 1.1, 0), color, Enum.Material.Leather)
	part(
		parent,
		Vector3.new(9, 2.2, 0.9),
		cf * CFrame.new(0, 2.5, 1.4) * CFrame.Angles(0.12, 0, 0),
		color,
		Enum.Material.Leather
	)
	for _, x in { -4.7, 4.7 } do
		part(parent, Vector3.new(0.9, 2, 3.4), cf * CFrame.new(x, 1.5, 0), color, Enum.Material.Leather)
	end
	part(parent, Vector3.new(9.6, 0.5, 2.8), cf * CFrame.new(0, 0.3, 0), WALNUT, Enum.Material.Wood)
	part(parent, Vector3.new(5, 0.25, 2.4), cf * CFrame.new(0, 1.5, -4.4), WALNUT, Enum.Material.Wood)
	part(parent, Vector3.new(4, 1.3, 1.6), cf * CFrame.new(0, 0.7, -4.4), DARK, Enum.Material.Wood)
end

-- A mahjong tile the height of a person, standing on a plinth.
local function statue(parent, cf, glyph, color)
	part(parent, Vector3.new(5.6, 1.2, 4.4), cf * CFrame.new(0, 0.6, 0), DARK, Enum.Material.Marble)
	part(parent, Vector3.new(5.8, 0.2, 4.6), cf * CFrame.new(0, 1.25, 0), GOLD, Enum.Material.Metal)
	part(parent, Vector3.new(4.4, 6, 1), cf * CFrame.new(0, 4.35, -0.95), rgb(28, 120, 76))
	local face = part(parent, Vector3.new(4.4, 6, 1.7), cf * CFrame.new(0, 4.35, 0.4), rgb(248, 242, 226))
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud =
		Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	gui.Parent = face
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(1, 1), 1, true
	t.Text, t.TextColor3, t.FontFace = glyph, color, PLAIN
	t.Parent = gui
end

local W, L, H = 180, 138, 24
local STAGE = 2.4 -- height of the Sultan room above the hall

local AREAS = {
	classic = { rug = rgb(26, 58, 48), edge = GOLD },
	ranked = { rug = rgb(28, 36, 66), edge = rgb(150, 180, 226) },
	sultan = { rug = rgb(104, 18, 30), edge = rgb(255, 206, 104) },
}

local function shell(root)
	dress(
		box(root, Vector3.new(W, 1, L), 0, -0.5, 0, rgb(92, 58, 40), Enum.Material.WoodPlanks),
		"parquet",
		nil,
		"Top"
	)
	local ceiling = box(root, Vector3.new(W, 1, L), 0, H + 0.5, 0, rgb(84, 54, 40), Enum.Material.Wood)
	ceiling.CastShadow = false
	dress(ceiling, "coffer", nil, "Bottom")
	for _, side in { -1, 1 } do
		local x, z = side * W / 2, side * L / 2
		local inX, inZ = side < 0 and "Right" or "Left", side < 0 and "Back" or "Front"
		local thread = rgb(112, 74, 50)
		dress(
			box(root, Vector3.new(1, H, L), x, H / 2, 0, PLASTER, Enum.Material.Plaster),
			"silk",
			"waves 13",
			inX,
			thread
		)
		dress(
			box(root, Vector3.new(W, H, 1), 0, H / 2, z, PLASTER, Enum.Material.Plaster),
			"silk",
			"waves 13",
			inZ,
			thread
		)
		dress(
			box(root, Vector3.new(0.6, 5, L), x - side * 0.6, 2.5, 0, WALNUT, Enum.Material.Wood),
			"panel",
			nil,
			inX
		)
		dress(
			box(root, Vector3.new(W, 5, 0.6), 0, 2.5, z - side * 0.6, WALNUT, Enum.Material.Wood),
			"panel",
			nil,
			inZ
		)
		box(root, Vector3.new(0.7, 0.25, L), x - side * 0.65, 5.1, 0, GOLD, Enum.Material.Metal)
		box(root, Vector3.new(W, 0.25, 0.7), 0, 5.1, z - side * 0.65, GOLD, Enum.Material.Metal)
		-- Lit paper windows down both long walls
		for _, wz in { -34, 42 } do
			screen(root, CFrame.new(x - side * 0.8, 11, wz) * CFrame.Angles(0, math.pi / 2, 0), 16, 9)
			local glow = box(
				root,
				Vector3.one,
				x - side * 4,
				11,
				wz,
				GOLD,
				nil,
				{ Transparency = 1, CanCollide = false }
			)
			light(glow, 0.5, 24, rgb(255, 226, 190))
		end
	end
	local ends: { number } = { -L / 2 + 2.4, L / 2 - 2.4 }
	for x = -78, 78, 26 do
		for _, z in ends do
			if x ~= 0 then -- the middle stays open
				box(root, Vector3.new(2, H, 2), x, H / 2, z, LACQUER, Enum.Material.Wood)
				box(root, Vector3.new(2.6, 0.8, 2.6), x, 0.4, z, GOLD, Enum.Material.Metal)
				box(root, Vector3.new(2.6, 0.8, 2.6), x, H - 0.4, z, GOLD, Enum.Material.Metal)
			end
		end
		box(root, Vector3.new(1.2, 1.4, L), x, H - 0.7, 0, WALNUT, Enum.Material.Wood, { CastShadow = false })
	end
	for z = -52, 52, 26 do
		box(root, Vector3.new(W, 1, 0.9), 0, H - 0.5, z, WALNUT, Enum.Material.Wood, { CastShadow = false })
	end
	-- Runner from the entrance to the Sultan room
	dress(box(root, Vector3.new(13, 0.08, 88), 0, 0.04, 20, rgb(112, 22, 30)), "carpet", "runner 13", "Top")
	for _, x in { -6.2, 6.2 } do
		box(root, Vector3.new(0.35, 0.1, 88), x, 0.05, 20, GOLD, Enum.Material.Metal)
	end
end

-- Low screens split the hall into rooms without hiding one from the other.
local function dividers(root)
	for _, side in { -1, 1 } do
		for _, z in { 35, 23, -4, -16 } do
			screen(root, CFrame.new(side * 12, 2.6, z) * CFrame.Angles(0, math.pi / 2, 0), 10, 4.8)
			box(root, Vector3.new(0.7, 0.3, 10.6), side * 12, 5.1, z, GOLD, Enum.Material.Metal)
		end
		bamboo(root, side * 12, 0, 41.5)
		bamboo(root, side * 12, 0, 9.5)
		bamboo(root, side * 12, 0, -22.5)
	end
	-- Banners you walk towards from the entrance
	for _, b in
		{
			{ -46, "KLASIK", "Santai, tanpa rating", rgb(126, 226, 170), rgb(14, 40, 32) },
			{ 46, "RANK", "Menang naik, kalah turun", rgb(166, 196, 255), rgb(16, 24, 52) },
		}
	do
		sign(root, CFrame.new(b[1], 15.5, 41), Vector3.new(26, 6, 0.5), b[2], b[3], b[4], b[5])
		for _, x in { -11, 11 } do
			box(
				root,
				Vector3.new(0.1, 5.6, 0.1),
				b[1] + x,
				21.2,
				41,
				GOLD,
				Enum.Material.Metal,
				{ CanCollide = false }
			)
		end
	end
end

local function lounge(root)
	-- Reception, right of the entrance
	box(root, Vector3.new(24, 3.6, 3), 46, 1.8, 57, WALNUT, Enum.Material.Wood)
	box(root, Vector3.new(25, 0.35, 4), 46, 3.75, 57, DARK, Enum.Material.Marble)
	box(root, Vector3.new(24.2, 0.25, 3.2), 46, 0.5, 57, GOLD, Enum.Material.Metal)
	for shelf = 0, 2 do
		box(root, Vector3.new(24, 0.3, 1.6), 46, 6.4 + shelf * 2.6, 67.2, WALNUT, Enum.Material.Wood)
		for i = 0, 10 do
			-- Tile sets in their cases
			local tint = ({ rgb(28, 120, 76), rgb(150, 30, 40), rgb(40, 70, 130), rgb(196, 150, 70) })[(i + shelf) % 4 + 1]
			box(
				root,
				Vector3.new(1.6, 1.2, 1),
				35 + i * 2.2,
				7.15 + shelf * 2.6,
				67.1,
				tint,
				Enum.Material.Leather
			)
		end
	end
	-- Tea bar, left of the entrance
	box(root, Vector3.new(24, 3.6, 3), -46, 1.8, 57, LACQUER, Enum.Material.Wood)
	box(root, Vector3.new(25, 0.35, 4), -46, 3.75, 57, WALNUT, Enum.Material.Wood)
	for i = 0, 3 do
		local x = -55 + i * 6
		part(
			root,
			Vector3.new(1, 1.2, 1.2),
			CFrame.new(x, 4.45, 57) * UPRIGHT,
			rgb(52, 60, 74),
			nil,
			{ Shape = CYLINDER }
		)
		box(root, Vector3.one * 0.4, x, 5.05, 57, GOLD, Enum.Material.Metal, { Shape = Enum.PartType.Ball })
		for k = -1, 1, 2 do
			part(
				root,
				Vector3.new(0.45, 0.6, 0.6),
				CFrame.new(x + k * 1.3, 4.15, 57.5) * UPRIGHT,
				rgb(236, 232, 220),
				nil,
				{ Shape = CYLINDER }
			)
		end
		part(
			root,
			Vector3.new(2.2, 1.8, 1.8),
			CFrame.new(x, 1.1, 53) * UPRIGHT,
			WALNUT,
			Enum.Material.Wood,
			{ Shape = CYLINDER }
		)
		part(
			root,
			Vector3.new(0.35, 2, 2),
			CFrame.new(x, 2.3, 53) * UPRIGHT,
			LACQUER,
			Enum.Material.Leather,
			{ Shape = CYLINDER }
		)
	end
	for _, x in { -46, -16, 16, 46 } do
		lantern(root, Vector3.new(x, 16.5, 53))
	end
	-- Sofas to rest and watch from
	for _, side in { -1, 1 } do
		local tint = side < 0 and rgb(38, 84, 66) or rgb(40, 54, 98)
		for _, z in { 7, -26 } do
			sofa(root, CFrame.new(side * 85, 0, z) * CFrame.Angles(0, side * math.pi / 2, 0), tint)
		end
		bamboo(root, side * 85, 0, 15)
		bamboo(root, side * 85, 0, -34)
	end
end

-- Raised room at the far end, behind marble steps.
local function sultanRoom(root)
	box(root, Vector3.new(96, STAGE, 38), 0, STAGE / 2, -50, rgb(46, 34, 40), Enum.Material.Marble)
	box(root, Vector3.new(96.4, 0.25, 38.4), 0, STAGE - 0.14, -50, GOLD, Enum.Material.Metal)
	for i = 0, 2 do
		local h = STAGE * (3 - i) / 4
		box(root, Vector3.new(22, h, 1.6), 0, h / 2, -30.2 + i * 1.6, rgb(70, 52, 58), Enum.Material.Marble)
		dress(
			box(root, Vector3.new(12, 0.06, 1.62), 0, h + 0.03, -30.2 + i * 1.6, rgb(150, 26, 38)),
			"carpet"
		)
	end
	for _, side in { -1, 1 } do
		statue(
			root,
			CFrame.new(side * 21, 0, -27),
			side < 0 and "中" or "發",
			side < 0 and rgb(196, 28, 38) or rgb(24, 128, 72)
		)
		-- Railing
		for x = 13, 45, 8 do
			box(root, Vector3.new(0.7, 3, 0.7), side * x, STAGE + 1.5, -31.8, GOLD, Enum.Material.Metal)
		end
		box(root, Vector3.new(34, 0.4, 0.5), side * 30, STAGE + 2.9, -31.8, LACQUER, Enum.Material.Wood)
		box(root, Vector3.new(34, 0.2, 0.3), side * 30, STAGE + 1.5, -31.8, GOLD, Enum.Material.Metal)
		box(root, Vector3.new(0.6, 3, 37), side * 47.4, STAGE + 1.5, -50, LACQUER, Enum.Material.Wood)
		bamboo(root, side * 43, STAGE, -65)
	end
	-- Gold tray ceiling and the name of the house
	dress(
		box(root, Vector3.new(80, 0.4, 28), 0, H - 1.6, -50, rgb(92, 24, 30), nil, { CastShadow = false }),
		"silk",
		"waves 13",
		"Bottom"
	)
	box(root, Vector3.new(82, 0.3, 30), 0, H - 1.3, -50, GOLD, Enum.Material.Metal, { CastShadow = false })
	sign(
		root,
		CFrame.new(0, 12.6, -L / 2 + 1.4),
		Vector3.new(40, 9, 0.6),
		"RUANG SULTAN",
		"Waktu cepat, rebut mahkotanya",
		nil,
		rgb(60, 12, 20)
	)
	sign(root, CFrame.new(0, 19, -28), Vector3.new(34, 6, 0.6), "RON SHOWDOWN", nil)
end

local function tableSet(root, n, spec)
	local area = AREAS[spec.mode]
	local model = Instance.new("Model")
	model.Name = "Table" .. n
	local floor = CFrame.new(spec.x, spec.y, spec.z)
	local center = floor * CFrame.new(0, Config.TABLE_HEIGHT, 0)
	local half = Config.TABLE_HALF * Config.UNIT
	dress(
		part(model, Vector3.new(26, 0.12, 26), floor * CFrame.new(0, 0.1, 0), area.rug),
		"carpet",
		"rug 26",
		"Top",
		area.edge
	)
	part(model, Vector3.new(27, 0.1, 27), floor * CFrame.new(0, 0.08, 0), area.edge, Enum.Material.Metal)
	local block = part(
		model,
		Vector3.new(half * 2, Config.TABLE_HEIGHT, half * 2),
		floor * CFrame.new(0, Config.TABLE_HEIGHT / 2, 0),
		DARK,
		nil,
		{ Transparency = 1 }
	)
	block.Name = "Blocker"
	local chairs = {}
	for s = 1, 4 do
		local spot = floor
			* CFrame.Angles(0, (s - 1) * math.pi / 2, 0)
			* CFrame.new(0, 0, Config.SEAT_DISTANCE)
		chair(model, spot, s)
		-- Facing the table: characters look down -Z of their root.
		chairs[s] = spot * CFrame.new(0, 3.35, -0.2)
		local anchor = part(
			model,
			Vector3.one,
			spot * CFrame.new(0, 2.6, 0),
			GOLD,
			nil,
			{ Transparency = 1, CanCollide = false }
		)
		anchor.Name = "SeatPrompt" .. s
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Duduk"
		prompt.ObjectText = "Meja " .. n
		prompt.HoldDuration = 0.15
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("TableId", n)
		prompt:SetAttribute("Seat", s)
		prompt.Parent = anchor
	end
	model:SetAttribute("Center", center)
	model.Parent = root
	lantern(root, Vector3.new(spec.x - 9, 16.5, spec.z - 9))
	lantern(root, Vector3.new(spec.x + 9, 16.5, spec.z + 9))
	-- Pendant over the table; each client lights it to suit the table skin on show.
	local hang = center * CFrame.new(0, 10.6, 0)
	local up = H - 1.6 - hang.Y
	part(model, Vector3.new(0.12, up, 0.12), hang * CFrame.new(0, up / 2, 0), GOLD, Enum.Material.Metal)
	for i, r in { 5.2, 4.4, 3.2, 1.6 } do
		part(
			model,
			Vector3.new(0.32, r, r),
			hang * CFrame.new(0, (i - 1) * 0.32, 0) * UPRIGHT,
			i == 1 and GOLD or LACQUER,
			i == 1 and Enum.Material.Metal or nil,
			{ Shape = CYLINDER, CanCollide = false, CastShadow = false }
		)
	end
	part(
		model,
		Vector3.new(0.08, 4.6, 4.6),
		hang * CFrame.new(0, -0.18, 0) * UPRIGHT,
		rgb(255, 238, 208),
		Enum.Material.Neon,
		{ Shape = CYLINDER, CanCollide = false, CastShadow = false }
	)
	return { center = center, chairs = chairs, model = model, mode = spec.mode }
end

function World.build()
	local root = Instance.new("Folder")
	root.Name = "Hall"
	shell(root)
	dividers(root)
	lounge(root)
	sultanRoom(root)
	local board = sign(
		root,
		CFrame.new(W / 2 - 1.2, 12, 4) * CFrame.Angles(0, -math.pi / 2, 0),
		Vector3.new(26, 13, 0.6),
		""
	)
	board.Name = "Leaderboard"

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Anchored, spawnPad.CanCollide, spawnPad.Neutral = true, false, true
	spawnPad.Size = Vector3.new(10, 0.2, 10)
	spawnPad.CFrame = CFrame.new(0, 0.1, L / 2 - 17)
	spawnPad.Transparency, spawnPad.Duration = 1, 0
	spawnPad.Parent = root

	local places = {}
	for n, spec in Config.TABLES do
		places[n] = tableSet(root, n, spec)
	end
	root.Parent = workspace

	for _, c in Lighting:GetChildren() do
		if c:IsA("PostEffect") or c:IsA("Atmosphere") then
			c:Destroy() -- template leftovers fight with the grade below
		end
	end
	Lighting.Ambient, Lighting.OutdoorAmbient = rgb(92, 78, 74), rgb(84, 72, 70)
	-- No sun indoors: the lamps do the work, which is what gives the tiles their shadows.
	Lighting.Brightness, Lighting.ExposureCompensation = 0, 0.15
	-- Daylight is never seen indoors, but polished tiles and gold reflect the sky, so it is kept warm.
	Lighting.ClockTime = 17.7
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.08, 0.55
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density, atmosphere.Haze, atmosphere.Color = 0.12, 0.6, rgb(120, 92, 84)
	atmosphere.Parent = Lighting
	local tone = Instance.new("ColorGradingEffect")
	tone.TonemapperPreset = Enum.TonemapperPreset.Default
	tone.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity, bloom.Size, bloom.Threshold = 0.22, 24, 2.2
	bloom.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "Grade"
	grade.Contrast, grade.Saturation, grade.TintColor = 0.02, -0.04, rgb(255, 248, 240)
	grade.Parent = Lighting
	return places, board
end

return World
