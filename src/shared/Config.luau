-- Numbers worth tuning live here.
return {
	-- What each area of the parlour plays for. Nothing is ever staked: Roblox forbids playable betting,
	-- with virtual chips too, so the Sultan room is played for a crown that costs nothing to try for.
	MODES = {
		classic = { turn = 18, claim = 9 },
		ranked = { turn = 15, claim = 8, rated = true },
		sultan = { turn = 10, claim = 6, crown = true },
	},
	-- One entry per table: its area and where it stands on the floor, in studs.
	TABLES = {
		{ mode = "classic", x = -30, y = 0, z = 24 },
		{ mode = "classic", x = -62, y = 0, z = 24 },
		{ mode = "classic", x = -30, y = 0, z = -10 },
		{ mode = "classic", x = -62, y = 0, z = -10 },
		{ mode = "ranked", x = 30, y = 0, z = 24 },
		{ mode = "ranked", x = 62, y = 0, z = 24 },
		{ mode = "ranked", x = 30, y = 0, z = -10 },
		{ mode = "ranked", x = 62, y = 0, z = -10 },
		{ mode = "sultan", x = -20, y = 2.4, z = -49 },
		{ mode = "sultan", x = 20, y = 2.4, z = -49 },
	},
	-- After this many timeouts in a row the seat plays itself until the player acts again.
	AFK_AFTER = 2,
	LOBBY_COUNTDOWN = 12,
	COACH_MATCHES = 3, -- the coach helps in these first matches, until the player chooses
	SPECTATE_DISTANCE = 75,

	START_RATING = 1000,
	BOT_RATING = 900,
	RATING_K = 36,
	RATING_K_TOP = 24, -- from Diamond up
	RATING_K_TOP_FROM = 1600,
	PLACEMENT = 5, -- ranked matches before a rank is shown and the ladder counts you
	LADDER_SIZE = 50,

	-- Lets you try every skin inside Roblox Studio. Never applies to a live server.
	STUDIO_UNLOCKS_EVERYTHING = true,

	-- Tile width in studs. Every table measurement below is in tile widths.
	UNIT = 0.45,
	TABLE_HALF = 13.4,
	TABLE_HEIGHT = 3.1,
	SEAT_DISTANCE = 7.9,

	-- Seconds the server waits for each celebration before the score panel: the baked clip plus its slow motion.
	CALLOUT_SECONDS = 1.1,
	CELEBRATION_SECONDS = {
		domino = 7.8,
		slam = 6,
		zigzag = 7.6,
		showman = 9.6,
		wild = 8,
		ace = 7.3,
		queen = 8.7,
	},
	YAKUMAN_SECONDS = 10.6, -- the dragon
	DEAL_SECONDS = 5.4, -- the table gathers, builds the wall and deals
	SCORE_SECONDS = 9,

	-- What players can act out at the table, in the order of the buttons
	EMOTES = { "wave", "clap", "laugh", "shock", "think", "taunt" },
	EMOTE_COOLDOWN = 2.5,
}
