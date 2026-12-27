-- What the guide teaches. Text is { id, en }; tiles are written like "234m EEE" (see Tiles.parse).
-- tests/rules checks every example hand and every answer against the real rules.

local Lessons = {}

-- groups: tiles with a caption. names: each tile gets its own name underneath.
-- quiz: `pick` are the choices, as tiles or text; `answer` is the place of the right one.
Lessons.list = {
	{
		id = "goal",
		title = { "Tujuan main", "The goal" },
		body = {
			"Susun 14 ubin menjadi 4 set dan 1 pasang. Yang pertama selesai memenangkan ronde dan mengambil poin dari lawan.",
			"Build 14 tiles into 4 sets and 1 pair. The first to finish wins the hand and takes points from the others.",
		},
		rows = {
			{
				groups = {
					{ "234m", { "Set", "Set" } },
					{ "567p", { "Set", "Set" } },
					{ "345s", { "Set", "Set" } },
					{ "FFF", { "Set", "Set" } },
					{ "99p", { "Pasang", "Pair" } },
				},
			},
		},
		quiz = {
			ask = {
				"Tangan ini kurang satu ubin. Mana yang melengkapinya?",
				"This hand is one tile short. Which one completes it?",
			},
			hand = "234m567p345sFFF9p",
			pick = { "1m", "9p", "N" },
			answer = 2,
			why = {
				"Empat setnya sudah jadi. Yang kurang hanya pasangan untuk 9 Pin.",
				"All four sets are done. Only the partner for the 9 Pin is missing.",
			},
		},
	},
	{
		id = "tiles",
		title = { "Kenali ubin", "Know the tiles" },
		body = {
			"Ada tiga jenis angka 1 sampai 9, ditambah angin dan naga. Setiap ubin ada 4 buah.",
			"There are three suits numbered 1 to 9, plus winds and dragons. There are 4 copies of every tile.",
		},
		rows = {
			{ names = true, label = { "Man", "Man" }, groups = { { "123456789m" } } },
			{ names = true, label = { "Pin", "Pin" }, groups = { { "123456789p" } } },
			{ names = true, label = { "Sou", "Sou" }, groups = { { "123456789s" } } },
			{ names = true, label = { "Angin, naga", "Honors" }, groups = { { "ESWN" }, { "PFC" } } },
		},
		quiz = {
			ask = { "Mana yang 5 Man?", "Which one is the 5 Man?" },
			pick = { "3m", "6m", "5m" },
			answer = 3,
			why = {
				"Man memakai angka Tiongkok. Pin tinggal dihitung lingkarannya, Sou batang bambunya, kecuali 1 Sou yang bergambar burung.",
				"Man uses Chinese numerals. On Pin count the circles, on Sou the bamboo sticks, except the 1 Sou, which is a bird.",
			},
		},
	},
	{
		id = "sets",
		title = { "Bentuk set", "Sets" },
		body = {
			"Urutan harus dari jenis yang sama. Angin dan naga tidak punya urutan, hanya bisa jadi kembar.",
			"A run must stay in one suit. Winds and dragons have no order, so they only form triplets.",
		},
		rows = {
			{
				groups = {
					{ "345s", { "Urutan", "Run" } },
					{ "777p", { "Kembar tiga", "Triplet" } },
					{ "1111m", { "Kan, kembar empat", "Kan, four alike" } },
					{ "22s", { "Pasang", "Pair" } },
				},
			},
		},
		quiz = {
			ask = { "Mana yang bukan set?", "Which one is not a set?" },
			pick = { "456p", "ESW", "CCC" },
			answer = 2,
			why = {
				"Timur, Selatan, Barat terlihat berurutan, tapi angin tidak bisa jadi urutan.",
				"East, South, West looks like a run, but winds cannot form one.",
			},
		},
	},
	{
		id = "turn",
		title = { "Giliranmu", "Your turn" },
		body = {
			"Setiap giliran kamu otomatis mengambil 1 ubin, lalu membuang 1. Klik ubin untuk membuangnya. Di layar sentuh, ketuk sekali untuk mengangkat dan sekali lagi untuk membuang.",
			"Each turn you draw 1 tile automatically, then discard 1. Click a tile to discard it. On a touch screen, tap once to lift it and again to discard it.",
		},
		rows = {
			{
				groups = {
					{ "34s", { "Hampir jadi urutan", "Almost a run" } },
					{ "88p", { "Pasang", "Pair" } },
					{ "N", { "Sendirian", "On its own" } },
				},
			},
		},
		quiz = {
			ask = { "Klik ubin yang paling baik dibuang.", "Click the best tile to discard." },
			hand = "234m567p34678s88pN",
			pick = "hand",
			answer = "N",
			why = {
				"Utara sendirian dan tidak bisa jadi urutan. Setelah dibuang, tanganmu tinggal kurang satu ubin.",
				"The North stands alone and cannot join a run. Without it, the hand is one tile from winning.",
			},
		},
	},
	{
		id = "calls",
		title = { "Ambil buangan lawan", "Taking discards" },
		body = {
			"Chi melengkapi urutan, hanya dari pemain di kirimu. Pon melengkapi kembar tiga, dari siapa saja. Kan untuk kembar empat. Tanganmu jadi terbuka, dan kamu tidak bisa Riichi lagi.",
			"Chi completes a run, only from the player on your left. Pon completes a triplet, from anyone. Kan is for four alike. Your hand is then open, and you can no longer call Riichi.",
		},
		rows = {
			{
				groups = {
					{ "35s", { "Punyamu", "Yours" } },
					{ "4s", { "Buangan kiri: Chi", "From the left: Chi" } },
					{ "CC", { "Punyamu", "Yours" } },
					{ "C", { "Buangan siapa saja: Pon", "From anyone: Pon" } },
				},
			},
		},
		quiz = {
			ask = {
				"Kamu pegang 3 dan 5 Sou. Pemain di seberang membuang 4 Sou. Bisa Chi?",
				"You hold 3 and 5 Sou. The player across discards 4 Sou. Can you call Chi?",
			},
			pick = {
				{ "Bisa", "Yes" },
				{ "Tidak bisa", "No" },
			},
			answer = 2,
			why = {
				"Chi hanya untuk buangan pemain di kirimu. Tombolnya hanya muncul saat memang boleh.",
				"Chi only works on discards from your left. The button only appears when the move is allowed.",
			},
		},
	},
	{
		id = "yaku",
		title = { "Wajib punya yaku", "You need a yaku" },
		body = {
			"Tangan lengkap belum tentu boleh menang. Kamu butuh minimal satu yaku, yaitu pola khusus. Tiga yang paling mudah:",
			"A complete hand is not enough to win. You need at least one yaku, a special pattern. The three easiest:",
		},
		rows = {
			{
				label = { "Riichi", "Riichi" },
				text = {
					"Jangan ambil buangan. Saat kurang satu ubin, tekan tombol Riichi.",
					"Never take a discard. When one tile short, press the Riichi button.",
				},
			},
			{
				label = { "Tanyao", "Tanyao" },
				groups = { { "234m567p345s666s88p" } },
				text = { "Hanya angka 2 sampai 8.", "Only numbers 2 to 8." },
			},
			{
				label = { "Yakuhai", "Yakuhai" },
				groups = { { "PPP" }, { "FFF" }, { "CCC" } },
				text = {
					"Kembar tiga naga, atau angin Timur dan angin kursimu.",
					"A triplet of dragons, of East, or of your own seat wind.",
				},
			},
		},
		quiz = {
			ask = { "Mana tangan yang Tanyao?", "Which hand is Tanyao?" },
			pick = { "123m567p345s666s88p", "234m678p345s666s88p" },
			answer = 2,
			yaku = "tanyao",
			why = {
				"Tangan pertama memakai 1 Man. Tanyao tidak boleh memakai 1, 9, angin, atau naga.",
				"The first hand uses a 1 Man. Tanyao allows no 1, 9, wind or dragon.",
			},
		},
	},
	{
		id = "win",
		title = { "Riichi, Ron, Tsumo", "Riichi, Ron, Tsumo" },
		body = {
			"Tsumo: ubin kemenangan kamu ambil sendiri. Ron: ubin itu dibuang lawan. Riichi mengumumkan bahwa kamu kurang satu ubin: kamu menyetor 1.000 poin dan tidak bisa mengubah tangan lagi.",
			"Tsumo: you draw the winning tile yourself. Ron: an opponent discards it. Riichi declares that you are one tile short: you put down 1,000 points and can no longer change your hand.",
		},
		rows = {
			{
				label = { "Furiten", "Furiten" },
				text = {
					"Kalau ubin yang kamu tunggu pernah kamu buang, kamu tidak bisa Ron, hanya Tsumo.",
					"If you have discarded a tile you are waiting for, you cannot Ron, only Tsumo.",
				},
			},
		},
		quiz = {
			ask = { "Ubin mana yang memenangkan tangan ini?", "Which tile wins this hand?" },
			hand = "234m567p45678s88p",
			pick = { "1s", "8p", "3s" },
			answer = 3,
			why = {
				"3 Sou membuat 345 dan 678. Tangan ini juga menang dengan 6 dan 9 Sou.",
				"3 Sou makes 345 and 678. This hand also wins on 6 and 9 Sou.",
			},
		},
	},
	{
		id = "score",
		title = { "Poin dan dora", "Points and dora" },
		body = {
			"Semua mulai dengan 25.000 poin dan main minimal 4 ronde. Ron dibayar pembuangnya saja, Tsumo dibayar bertiga. Setiap dora menambah nilai, tapi dora bukan yaku.",
			"Everyone starts with 25,000 points and plays at least 4 hands. Ron is paid by the discarder alone, Tsumo by all three. Each dora adds value, but dora is not a yaku.",
		},
		rows = {
			{
				groups = {
					{ "4p", { "Penunjuk dora", "Dora indicator" } },
					{ "5p", { "Doranya: ubin berikutnya", "The dora: the next tile" } },
				},
			},
		},
		quiz = {
			ask = { "Penunjuknya 9 Sou. Mana doranya?", "The indicator is 9 Sou. Which tile is the dora?" },
			pick = { "8s", "1s", "9s" },
			answer = 2,
			why = {
				"Setelah 9 kembali ke 1 di jenis yang sama.",
				"After 9 it goes back to 1 in the same suit.",
			},
		},
	},
}

-- closed and open: han with a closed and with an open hand; no open means the hand must stay closed.
-- hand, win: an example that scores it. how: extra facts the rules need.
Lessons.yaku = {
	{
		id = "riichi",
		closed = 1,
		text = {
			"Kurang satu ubin dan belum pernah mengambil buangan, lalu tekan Riichi.",
			"One tile short with no discards taken, then press Riichi.",
		},
		hand = "234m567p345s66688p",
		win = "8p",
		how = { riichi = true },
	},
	{
		id = "menzenTsumo",
		closed = 1,
		text = {
			"Mengambil sendiri ubin kemenangan, tanpa pernah mengambil buangan.",
			"Draw the winning tile yourself with no discards taken.",
		},
		hand = "123m567p345s99s888p",
		win = "8p",
		how = { tsumo = true },
	},
	{
		id = "tanyao",
		closed = 1,
		open = 1,
		text = { "Hanya angka 2 sampai 8.", "Only numbers 2 to 8." },
		hand = "234m567p345s66688p",
		win = "8p",
	},
	{
		id = "chun",
		name = { "Yakuhai", "Yakuhai" },
		closed = 1,
		open = 1,
		text = {
			"Kembar tiga naga, angin Timur, atau angin kursimu.",
			"A triplet of dragons, East, or your seat wind.",
		},
		hand = "123m567p345s99sCCC",
		win = "9s",
	},
	{
		id = "pinfu",
		closed = 1,
		text = {
			"Empat urutan dan pasangan biasa, menunggu di dua ujung urutan.",
			"Four runs and a plain pair, waiting on both ends of a run.",
		},
		hand = "123m456m234p678s99s",
		win = "8s",
	},
	{
		id = "iipeikou",
		closed = 1,
		text = { "Dua urutan yang persis sama.", "Two identical runs." },
		hand = "112233m567p345s99s",
		win = "9s",
	},
	{
		id = "chiitoitsu",
		closed = 2,
		text = { "Tujuh pasang yang berbeda.", "Seven different pairs." },
		hand = "1133m5577p2299sEE",
		win = "E",
	},
	{
		id = "toitoi",
		closed = 2,
		open = 2,
		text = { "Empat kembar tiga dan satu pasang.", "Four triplets and a pair." },
		hand = "222m555p888sNNN11p",
		win = "8s",
	},
	{
		id = "sanshokuDoujun",
		closed = 2,
		open = 1,
		text = { "Urutan angka yang sama di ketiga jenis.", "The same run in all three suits." },
		hand = "345m345p345s111m99p",
		win = "9p",
	},
	{
		id = "ittsuu",
		closed = 2,
		open = 1,
		text = { "123, 456, dan 789 dari satu jenis.", "123, 456 and 789 in one suit." },
		hand = "123456789p222m99s",
		win = "9s",
	},
	{
		id = "honitsu",
		closed = 3,
		open = 2,
		text = { "Satu jenis angka, ditambah angin atau naga.", "One suit plus winds or dragons." },
		hand = "123m345m789mNNN55m",
		win = "5m",
	},
	{
		id = "chinitsu",
		closed = 6,
		open = 5,
		text = { "Semua ubin dari satu jenis.", "Every tile from one suit." },
		hand = "22234555678999s",
		win = "5s",
	},
	{
		id = "kokushi",
		closed = 13,
		text = {
			"Satu dari setiap 1, 9, angin, dan naga, plus satu kembarannya. Nilai tertinggi.",
			"One of every 1, 9, wind and dragon, plus one double. The top score.",
		},
		hand = "19m19p19sESWNPFCC",
		win = "C",
	},
}

return Lessons
