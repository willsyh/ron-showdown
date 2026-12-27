local Players = game:GetService("Players")

local lang = "en"
do
	local id = Players.LocalPlayer.LocaleId or ""
	if string.sub(id, 1, 2) == "id" then
		lang = "id"
	end
end

local text = {
	classic = { "Klasik", "Classic" },
	classicAbout = { "Santai, tanpa rating", "Casual, no rating" },
	ranked = { "Rank", "Ranked" },
	rankedAbout = { "Naik atau turun rating", "Play for rating" },
	sultan = { "Sultan", "Sultan" },
	sultanAbout = { "Cepat, rebut mahkota", "Fast, take the crown" },
	sit = { "Duduk", "Sit" },
	tableLabel = { "Meja %d", "Table %d" },
	playing = { "Sedang main", "In play" },
	open = { "Kursi terisi %d/4", "%d/4 seated" },
	crownTaken = { "%s merebut mahkota Sultan!", "%s takes the Sultan crown!" },
	crownKept = { "%s mempertahankan mahkota Sultan!", "%s keeps the Sultan crown!" },
	leaveAskFree = { "Keluar sekarang dihitung kalah.", "Leaving now counts as last place." },
	shop = { "Koleksi", "Collection" },
	leave = { "Keluar", "Leave" },
	emote = { "Emot", "Emote" },
	emote_wave = { "Salam", "Wave" },
	emote_clap = { "Tepuk", "Clap" },
	emote_laugh = { "Ngakak", "Laugh" },
	emote_shock = { "Kaget", "Shock" },
	emote_think = { "Mikir", "Think" },
	emote_taunt = { "Tantang", "Taunt" },
	leaveAsk = {
		"Keluar sekarang dihitung kalah dan rating turun.",
		"Leaving now counts as last place and costs rating.",
	},
	stay = { "Lanjut main", "Keep playing" },
	continue = { "Lanjut", "Continue" },
	waiting = { "Menunggu pemain, mulai dalam %d dtk", "Waiting for players, starting in %ds" },
	botsFill = { "Kursi kosong diisi bot", "Empty seats are filled by bots" },
	east = { "Timur", "East" },
	south = { "Selatan", "South" },
	west = { "Barat", "West" },
	north = { "Utara", "North" },
	honba = { "%d honba", "%d honba" },
	wall = { "Sisa %d", "%d left" },
	yourTurn = { "Giliranmu", "Your turn" },
	auto = { "Otomatis: klik ubin untuk ambil alih", "Autoplay: click a tile to take over" },
	furiten = { "Furiten: hanya bisa menang tsumo", "Furiten: you can only win by tsumo" },
	waits = { "Menunggu", "Waiting on" },
	left = { "sisa %d", "%d left" },
	riichiPick = { "Pilih ubin untuk riichi", "Pick a tile for riichi" },
	cancel = { "Batal", "Cancel" },
	pass = { "Lewat", "Pass" },
	chi = { "Chi", "Chi" },
	pon = { "Pon", "Pon" },
	kan = { "Kan", "Kan" },
	riichi = { "Riichi", "Riichi" },
	ron = { "Ron", "Ron" },
	tsumo = { "Tsumo", "Tsumo" },
	kyuushu = { "Ulang ronde", "Redeal" },
	exhaustive = { "Ubin habis", "Wall empty" },
	aborted = { "Ronde diulang", "Hand redealt" },
	tenpai = { "Tenpai", "Tenpai" },
	noten = { "Belum siap", "Noten" },
	han = { "%d han  %d fu", "%d han  %d fu" },
	points = { "%s poin", "%s points" },
	mangan = { "MANGAN", "MANGAN" },
	haneman = { "HANEMAN", "HANEMAN" },
	baiman = { "BAIMAN", "BAIMAN" },
	sanbaiman = { "SANBAIMAN", "SANBAIMAN" },
	yakumanL = { "YAKUMAN", "YAKUMAN" },
	champion = { "JUARA MEJA", "TABLE CHAMPION" },
	place = { "Peringkat %d", "Place %d" },
	backToHall = { "Kembali ke aula", "Back to the hall" },
	tables = { "Meja", "Tables" },
	tileSets = { "Ubin", "Tiles" },
	celebrations = { "Selebrasi", "Celebrations" },
	equip = { "Pakai", "Equip" },
	equipped = { "Dipakai", "Equipped" },
	buy = { "Beli  R$ %s", "Buy  R$ %s" },
	soon = { "Segera hadir", "Coming soon" },
	needWins = { "%d / %d menang", "%d / %d wins" },
	preview = { "Lihat gerakan", "Watch" },
	seenByYou = { "Hanya kamu yang melihat meja dan ubinmu.", "Only you see your table and tiles." },
	seenByAll = { "Semua orang di meja melihat selebrasimu.", "Everyone at the table sees your win." },
	comingSoon = { "Item ini belum dijual.", "This item is not on sale yet." },
	bought = { "%s sudah jadi milikmu dan langsung dipakai.", "%s is yours and already equipped." },
	tablesFull = { "Semua meja penuh. Coba sebentar lagi.", "Every table is full. Try again soon." },
	spectating = { "Menonton", "Watching" },
	matches = { "%d match, %d menang, %d mahkota", "Matches %d, wins %d, crowns %d" },
	ladder = { "Papan peringkat", "Leaderboard" },
	ladderWorld = { "Peringkat dunia", "World ranking" },
	ladderServer = { "Peringkat server ini", "Ranking on this server" },
	ladderEmpty = {
		"Belum ada yang masuk papan. Selesaikan %d match Rank untuk jadi yang pertama.",
		"Nobody is on the board yet. Finish %d ranked matches to be the first.",
	},
	close = { "Tutup", "Close" },
	placement = { "Penempatan %d/%d", "Placement %d/%d" },
	placementLeft = { "%d match Rank lagi untuk dapat rank", "%d more ranked matches to get a rank" },
	ratingOnly = { "Rating %d", "Rating %d" },
	ratingPlace = { "Rating %d, posisi %d", "Rating %d, place %d" },
	toNext = { "%d poin lagi ke %s", "%d points to %s" },
	topRank = { "Rank tertinggi", "Highest rank" },
	rankedStats = { "%d match Rank, juara 1: %d%%", "%d ranked matches, %d%% first" },
	averagePlace = { "Rata-rata posisi: %s", "Average place: %s" },
	peak = { "Rating tertinggi: %s", "Best rating: %s" },
	rankUp = { "NAIK KE %s!", "PROMOTED TO %s!" },
	rankDown = { "Turun ke %s", "Down to %s" },
	rankGiven = { "RANK PERTAMAMU: %s!", "YOUR FIRST RANK: %s!" },
	ratingLost = {
		"Keluar dari match Rank: -%d rating, sekarang %d",
		"Left a ranked match: -%d rating, now %d",
	},
	sound = { "Suara", "Sound" },
	guide = { "Panduan", "Guide" },
	yakuList = { "Daftar yaku", "Yaku list" },
	yakuAbout = {
		"Yaku yang paling sering muncul. Han adalah nilainya: makin banyak han, makin besar poinnya. Nilai yaku dijumlahkan.",
		"The most common yaku. Han is their value: more han, more points. The values of several yaku add up.",
	},
	hanClosed = { "%d han, hanya tangan tertutup", "%d han, closed hand only" },
	hanBoth = { "%d han", "%d han" },
	hanOpen = { "%d han, terbuka %d han", "%d han, open %d han" },
	right = { "Benar!", "Right!" },
	wrong = { "Belum tepat.", "Not quite." },
	tryAgain = { "Coba pilihan lain.", "Try another one." },
	back = { "Kembali", "Back" },
	next = { "Berikutnya", "Next" },
	practice = { "Latihan di meja Klasik", "Practise at a Classic table" },
	backToTable = { "Kembali ke meja", "Back to the table" },
	newHere = { "Baru main mahjong?", "New to mahjong?" },
	newHereAbout = {
		"Delapan pelajaran singkat, lalu latihan dengan pelatih.",
		"Eight short lessons, then practice with a coach.",
	},
	learn = { "Belajar", "Learn" },
	iKnow = { "Sudah bisa", "I know how" },
	coachOn = { "Pelatih: menyala", "Coach: on" },
	coachOff = { "Pelatih: mati", "Coach: off" },
	coachHidden = {
		"Pelatih dimatikan. Nyalakan lagi lewat Panduan.",
		"Coach is off. Turn it back on in the Guide.",
	},
	coachClassic = { "Pelatih hanya ada di meja Klasik.", "The coach only sits at Classic tables." },
	do_discard = { "Buang %s", "Discard %s" },
	do_riichi = { "Tekan Riichi, lalu buang %s", "Press Riichi, then discard %s" },
	do_tsumo = { "Tekan Tsumo, kamu menang!", "Press Tsumo, you win!" },
	do_ron = { "Tekan Ron, kamu menang!", "Press Ron, you win!" },
	do_pon = { "Ambil dengan Pon", "Take it with Pon" },
	do_chi = { "Ambil dengan Chi", "Take it with Chi" },
	do_ankan = { "Tekan Kan", "Press Kan" },
	do_pass = { "Tekan Lewat", "Press Pass" },
	do_kyuushu = { "Tekan Ulang ronde", "Press Redeal" },
	why_locked = {
		"Setelah Riichi, ubin yang baru diambil selalu dibuang.",
		"After Riichi you always discard the tile you just drew.",
	},
	why_riichi = {
		"Tanganmu kurang satu ubin. Riichi memberi yaku.",
		"You are one tile from winning. Riichi gives you a yaku.",
	},
	why_noYaku = {
		"Ubinmu lengkap, tapi belum ada yaku, jadi belum boleh menang.",
		"Your tiles are complete but have no yaku, so you cannot win yet.",
	},
	why_ready = { "Setelah ini tanganmu kurang satu ubin.", "After this you are one tile from winning." },
	why_danger = {
		"Ada lawan yang Riichi. Ubin ini paling aman dibuang.",
		"Someone has called Riichi. This is the safest tile to throw.",
	},
	why_honor = {
		"Sendirian, dan angin atau naga tidak bisa jadi urutan.",
		"It stands alone, and winds and dragons cannot form runs.",
	},
	why_lonely = { "Tidak ada ubin lain yang dekat dengannya.", "No other tile of yours is close to it." },
	why_best = {
		"Ini menyisakan paling banyak ubin yang bisa menolongmu.",
		"This leaves the most tiles that can help you.",
	},
	why_ponYaku = { "Kembar tiga ini langsung memberi yaku.", "This triplet gives you a yaku right away." },
	why_call = {
		"Melengkapi satu set, dan yaku-mu tetap bisa jadi.",
		"It completes a set, and you can still make a yaku.",
	},
	why_passClosed = {
		"Tanganmu tetap tertutup, jadi nanti bisa Riichi.",
		"Your hand stays closed, so you can call Riichi later.",
	},
	why_pass = { "Ubin ini tidak menolong tanganmu.", "This tile does not help your hand." },
	why_tsumo = { "Kamu mengambil sendiri ubin kemenanganmu.", "You drew the winning tile yourself." },
	why_ron = { "Lawan membuang ubin kemenanganmu.", "An opponent threw your winning tile." },
	why_ankan = {
		"Empat ubin sama. Kamu dapat satu ubin tambahan.",
		"Four of a kind. You draw one more tile.",
	},
	why_kyuushu = {
		"Tangan awalmu terlalu sulit. Ronde bisa diulang gratis.",
		"This starting hand is too hard. You may redeal for free.",
	},
	steps = { "%d ubin lagi sampai siap menang.", "%d more tiles until you are ready to win." },
	dragon32 = { "Putih", "White" },
	dragon33 = { "Hijau", "Green" },
	dragon34 = { "Merah", "Red" },
	dragonName = { "Naga %s", "%s Dragon" },
}

local yaku = {
	riichi = { "Riichi", "Siap menang, tangan tertutup" },
	doubleRiichi = { "Double Riichi", "Riichi di giliran pertama" },
	ippatsu = { "Ippatsu", "Menang dalam satu putaran" },
	menzenTsumo = { "Menzen Tsumo", "Tsumo dengan tangan tertutup" },
	pinfu = { "Pinfu", "Empat urutan, tunggu dua sisi" },
	tanyao = { "Tanyao", "Hanya angka 2 sampai 8" },
	iipeikou = { "Iipeikou", "Dua urutan kembar" },
	ryanpeikou = { "Ryanpeikou", "Dua pasang urutan kembar" },
	haku = { "Haku", "Tiga naga putih" },
	hatsu = { "Hatsu", "Tiga naga hijau" },
	chun = { "Chun", "Tiga naga merah" },
	seatWind = { "Angin Kursi", "Tiga angin kursimu" },
	roundWind = { "Angin Ronde", "Tiga angin ronde" },
	haitei = { "Haitei", "Tsumo ubin terakhir" },
	houtei = { "Houtei", "Ron buangan terakhir" },
	rinshan = { "Rinshan", "Tsumo setelah kan" },
	chankan = { "Chankan", "Merampas kan" },
	chiitoitsu = { "Chiitoitsu", "Tujuh pasang" },
	toitoi = { "Toitoi", "Empat triplet" },
	sanankou = { "Sanankou", "Tiga triplet tertutup" },
	sankantsu = { "Sankantsu", "Tiga kan" },
	sanshokuDoujun = { "Sanshoku Doujun", "Urutan sama di tiga jenis" },
	sanshokuDoukou = { "Sanshoku Doukou", "Triplet sama di tiga jenis" },
	ittsuu = { "Ittsuu", "1 sampai 9 satu jenis" },
	chanta = { "Chanta", "Ujung atau honor di semua set" },
	junchan = { "Junchan", "Ujung di semua set" },
	shousangen = { "Shousangen", "Tiga naga kecil" },
	honroutou = { "Honroutou", "Hanya ujung dan honor" },
	honitsu = { "Honitsu", "Satu jenis dan honor" },
	chinitsu = { "Chinitsu", "Murni satu jenis" },
	dora = { "Dora", "Ubin bonus" },
	akadora = { "Akadora", "Lima merah" },
	uradora = { "Uradora", "Dora tersembunyi" },
	kokushi = { "Kokushi Musou", "Tiga belas yatim" },
	suuankou = { "Suuankou", "Empat triplet tertutup" },
	daisangen = { "Daisangen", "Tiga naga besar" },
	shousuushii = { "Shousuushii", "Empat angin kecil" },
	daisuushii = { "Daisuushii", "Empat angin besar" },
	tsuuiisou = { "Tsuuiisou", "Semua honor" },
	chinroutou = { "Chinroutou", "Semua ujung" },
	ryuuiisou = { "Ryuuiisou", "Semua hijau" },
	chuuren = { "Chuuren Poutou", "Sembilan gerbang" },
	suukantsu = { "Suukantsu", "Empat kan" },
	tenhou = { "Tenhou", "Berkah langit" },
	chiihou = { "Chiihou", "Berkah bumi" },
}

local Locale = { lang = lang }

function Locale.t(key, ...)
	local pair = text[key]
	local s = pair and (lang == "id" and pair[1] or pair[2]) or key
	if select("#", ...) > 0 then
		return string.format(s, ...)
	end
	return s
end

function Locale.yaku(id)
	local y = yaku[id] or { id, "" }
	return y[1], lang == "id" and y[2] or ""
end

function Locale.pick(tbl)
	return tbl[lang] or tbl.en
end

local WINDS = { "east", "south", "west", "north" }
function Locale.wind(kind)
	return Locale.t(WINDS[kind - 27])
end

-- A wind or dragon, short.
function Locale.honor(kind)
	return kind < 32 and Locale.wind(kind) or Locale.t("dragon" .. kind)
end

local SUITS = { "Man", "Pin", "Sou" }
function Locale.tile(kind)
	if kind >= 32 then
		return Locale.t("dragonName", Locale.honor(kind))
	elseif kind >= 28 then
		return Locale.wind(kind)
	end
	return `{(kind - 1) % 9 + 1} {SUITS[(kind - 1) // 9 + 1]}`
end

function Locale.number(n)
	local s = tostring(math.abs(n))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1.")))
	if string.sub(out, 1, 1) == "." then
		out = string.sub(out, 2)
	end
	return (n < 0 and "-" or "") .. out
end

return Locale
