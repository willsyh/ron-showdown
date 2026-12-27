-- Everything the shop sells. All of it is cosmetic.
--
-- To sell an item: create a Pass in Creator Hub (Monetization > Passes), set its price there,
-- and paste its id into `passId`. Items with passId 0 show as "coming soon" on live servers.
-- `price` is only shown until Roblox returns the real price of the pass.

local rgb = Color3.fromRGB

local Catalog = {}

Catalog.tables = {
	{
		id = "classic",
		name = "Meja Klub",
		blurb = { id = "Kain hijau dan kayu kenari.", en = "Green felt and walnut." },
		felt = rgb(24, 92, 70),
		feltEdge = rgb(17, 66, 52),
		frame = rgb(84, 52, 33),
		trim = rgb(176, 138, 78),
		frameMaterial = "Wood",
		glow = rgb(255, 214, 150),
		order = 1,
	},
	{
		id = "rosewood",
		name = "Rosewood",
		blurb = { id = "Hadiah gratis setelah 5 kemenangan match.", en = "Free after 5 match wins." },
		needWins = 5,
		felt = rgb(108, 28, 38),
		feltEdge = rgb(74, 17, 27),
		frame = rgb(60, 24, 20),
		trim = rgb(198, 152, 92),
		frameMaterial = "Wood",
		glow = rgb(255, 176, 140),
		order = 2,
	},
	{
		id = "obsidian",
		name = "Obsidian Gold",
		blurb = { id = "Batu hitam dengan retakan emas.", en = "Black stone veined with gold." },
		passId = 0,
		price = 199,
		felt = rgb(24, 24, 30),
		feltEdge = rgb(13, 13, 17),
		frame = rgb(16, 15, 18),
		trim = rgb(238, 186, 74),
		frameMaterial = "Marble",
		trimGlow = true,
		glow = rgb(255, 196, 84),
		aura = "embers",
		order = 3,
	},
	{
		id = "shibuya",
		name = "Neon Shibuya",
		blurb = { id = "Lampu malam kota di tepi meja.", en = "City night lights around the rim." },
		passId = 0,
		price = 299,
		felt = rgb(22, 26, 58),
		feltEdge = rgb(12, 14, 36),
		frame = rgb(20, 20, 32),
		trim = rgb(255, 70, 150),
		trim2 = rgb(60, 220, 255),
		frameMaterial = "Metal",
		trimGlow = true,
		glow = rgb(255, 90, 170),
		aura = "neon",
		order = 4,
	},
	{
		id = "jade",
		name = "Jade Palace",
		blurb = { id = "Giok utuh dengan kabut lembut.", en = "Solid jade in drifting mist." },
		passId = 0,
		price = 449,
		felt = rgb(16, 74, 66),
		feltEdge = rgb(9, 48, 44),
		frame = rgb(70, 160, 122),
		trim = rgb(244, 226, 170),
		frameMaterial = "Marble",
		glow = rgb(150, 255, 206),
		aura = "mist",
		order = 5,
	},
	{
		id = "emperor",
		name = "Dragon Emperor",
		blurb = {
			id = "Merah istana, emas, dan naga penjaga.",
			en = "Palace red, gold and a guardian dragon.",
		},
		passId = 0,
		price = 799,
		felt = rgb(112, 14, 22),
		feltEdge = rgb(68, 6, 12),
		frame = rgb(44, 8, 10),
		trim = rgb(255, 200, 80),
		frameMaterial = "Marble",
		trimGlow = true,
		glow = rgb(255, 170, 60),
		aura = "dragon",
		order = 6,
	},
}

-- body: front of the tile, back: coloured back, ink: man/pin/sou main colours, fx: colours of its win effect
Catalog.tileSets = {
	{
		id = "ivory",
		name = "Ivory",
		blurb = { id = "Ubin gading klasik, punggung hijau.", en = "Classic ivory with a green back." },
		body = rgb(246, 240, 226),
		back = rgb(30, 122, 88),
		material = "SmoothPlastic",
		reflectance = 0.04,
		ink = rgb(32, 38, 48),
		red = rgb(196, 38, 40),
		green = rgb(20, 122, 74),
		blue = rgb(34, 74, 150),
		fx = { rgb(255, 224, 160), rgb(255, 255, 255) },
		order = 1,
	},
	{
		id = "bamboo",
		name = "Bamboo",
		blurb = { id = "Hadiah gratis setelah 10 kemenangan match.", en = "Free after 10 match wins." },
		needWins = 10,
		body = rgb(236, 218, 176),
		back = rgb(142, 100, 54),
		material = "Wood",
		reflectance = 0,
		ink = rgb(58, 38, 24),
		red = rgb(168, 48, 28),
		green = rgb(64, 104, 40),
		blue = rgb(48, 74, 96),
		fx = { rgb(196, 220, 120), rgb(255, 236, 180) },
		order = 2,
	},
	{
		id = "sakura",
		name = "Sakura",
		blurb = { id = "Kelopak gugur setiap kali kamu menang.", en = "Petals fall whenever you win." },
		passId = 0,
		price = 149,
		body = rgb(255, 242, 244),
		back = rgb(236, 128, 160),
		material = "SmoothPlastic",
		reflectance = 0.05,
		ink = rgb(88, 40, 62),
		red = rgb(214, 48, 92),
		green = rgb(74, 138, 104),
		blue = rgb(104, 88, 170),
		fx = { rgb(255, 150, 186), rgb(255, 226, 236) },
		reveal = "petals",
		order = 3,
	},
	{
		id = "onyx",
		name = "Onyx Gold",
		blurb = { id = "Hitam pekat, ukiran emas.", en = "Deep black with gold engraving." },
		passId = 0,
		price = 249,
		body = rgb(24, 24, 28),
		back = rgb(214, 164, 62),
		material = "Marble",
		reflectance = 0.1,
		ink = rgb(244, 204, 112),
		red = rgb(255, 98, 82),
		green = rgb(110, 214, 148),
		blue = rgb(130, 180, 255),
		fx = { rgb(255, 200, 80), rgb(255, 240, 190) },
		reveal = "coins",
		order = 4,
	},
	{
		id = "crystal",
		name = "Crystal",
		blurb = { id = "Es bening yang pecah saat kemenangan.", en = "Clear ice that shatters on a win." },
		passId = 0,
		price = 349,
		body = rgb(222, 242, 255),
		back = rgb(86, 170, 240),
		material = "Glass",
		reflectance = 0.18,
		ink = rgb(20, 50, 92),
		red = rgb(206, 40, 84),
		green = rgb(10, 118, 104),
		blue = rgb(24, 84, 190),
		fx = { rgb(130, 214, 255), rgb(255, 255, 255) },
		reveal = "shards",
		order = 5,
	},
	{
		id = "dragon",
		name = "Dragon Soul",
		blurb = { id = "Merah menyala, api naga saat menang.", en = "Burning red, dragon fire on a win." },
		passId = 0,
		price = 499,
		body = rgb(255, 246, 224),
		back = rgb(170, 18, 26),
		material = "SmoothPlastic",
		reflectance = 0.1,
		ink = rgb(70, 16, 18),
		red = rgb(206, 22, 22),
		green = rgb(24, 116, 72),
		blue = rgb(150, 92, 16),
		fx = { rgb(255, 110, 40), rgb(255, 214, 96) },
		reveal = "fire",
		backGlow = true,
		order = 6,
	},
}

-- How a player opens a winning hand. Add `passId` to an entry to sell it.
Catalog.celebrations = {
	{
		id = "domino",
		name = "Domino Lewat",
		blurb = {
			id = "Duduk di tepi meja, robohkan ubin sambil lewat, lalu lirik lawanmu.",
			en = "Slide along the table edge, topple the row, glance back.",
		},
		order = 1,
	},
	{
		id = "slam",
		name = "Banting Serentak",
		blurb = {
			id = "Intip ubinnya, rapatkan, lalu buka semuanya dalam satu hentakan.",
			en = "Peek, snap it in, then open the whole row in one hit.",
		},
		order = 2,
	},
	{
		id = "zigzag",
		name = "Zigzag Rapat",
		blurb = {
			id = "Tancapkan ubin di tengah, jepit dari dua sisi, gulung terbuka.",
			en = "Stab the middle, squeeze both ends, roll it open.",
		},
		order = 3,
	},
	{
		id = "showman",
		name = "Sang Showman",
		blurb = {
			id = "Tepuk tengahnya, semua berdiri. Oper antar tangan, rapatkan, lalu satu salto ke ujung.",
			en = "Tap the middle and the row stands up. Toss, squeeze, open, one last somersault.",
		},
		order = 4,
	},
	{
		id = "wild",
		name = "Wild Card",
		blurb = {
			id = "Belah barisan jadi dua sayap, tepuk dua kali, dan tangan emas datang membukanya.",
			en = "Split the row into wings, clap twice, and golden hands come to open it.",
		},
		order = 5,
	},
	{
		id = "ace",
		name = "Sang Ace",
		blurb = {
			id = "Sapu seluruh barisan dengan ubin kemenangan, lempar, lalu hantam ke meja.",
			en = "Drag the winning tile down the whole row, flip it up, slam it home.",
		},
		order = 6,
	},
	{
		id = "queen",
		name = "Queenpin",
		blurb = {
			id = "Satu sentuhan di ujung merambat ke seluruh baris. Penutupnya: mahkota.",
			en = "One touch at the end runs through the whole row. Then comes the crown.",
		},
		order = 7,
	},
}

Catalog.all = { Catalog.tables, Catalog.tileSets, Catalog.celebrations }

local index = { table = {}, tileSet = {}, celebration = {} }
for _, item in Catalog.tables do
	item.slot = "table"
	index.table[item.id] = item
end
for _, item in Catalog.tileSets do
	item.slot = "tileSet"
	index.tileSet[item.id] = item
end

for _, item in Catalog.celebrations do
	item.slot = "celebration"
	index.celebration[item.id] = item
end

Catalog.defaults = { table = "classic", tileSet = "ivory", celebration = "slam" }

function Catalog.get(slot, id)
	return index[slot] and index[slot][id]
end

function Catalog.isFree(item)
	return item.passId == nil and item.needWins == nil
end

return Catalog
