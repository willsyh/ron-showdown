-- Runs every table: seating, bots, timers and what each player is allowed to see.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Rating = require(Shared.Rating)
local Catalog = require(Shared.Catalog)
local Net = require(Shared.Net)
local Round = require(Shared.Mahjong.Round)
local Match = require(Shared.Mahjong.Match)
local Bot = require(Shared.Mahjong.Bot)
local DataService = require("./DataService")
local ShopService = require("./ShopService")
local Crown = require("./Crown")

local TableService = {}

local BOT_NAMES = {
	"Bot Kenanga",
	"Bot Rajawali",
	"Bot Melati",
	"Bot Komodo",
	"Bot Cendana",
	"Bot Garuda",
	"Bot Pandan",
	"Bot Merak",
}

local botFolder = Instance.new("Folder")
botFolder.Name = "Bots"
botFolder.Parent = workspace

-- Free Roblox-made clothing, so every bot looks like a regular at the hall.
local SKIN = {
	Color3.fromRGB(234, 192, 150),
	Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(160, 104, 74),
	Color3.fromRGB(116, 74, 54),
}
local HAIR = { 63690008, 62234425, 62724852, 451220849, 376524487, 376548738, 451221329 }
local SHIRTS = { 398633584, 144076358, 607785314, 382537085, 855777286 }
local PANTS = { 382537569, 144076760, 398635338, 398633812, 382538503 }

local function makeBot()
	local skin = SKIN[math.random(#SKIN)]
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = skin, skin, skin
	d.Torso, d.LeftArm, d.RightArm, d.LeftLeg, d.RightLeg =
		376532000, 376530220, 376531012, 376531300, 376531703
	d.HairAccessory = tostring(HAIR[math.random(#HAIR)])
	d.Shirt, d.Pants = SHIRTS[math.random(#SHIRTS)], PANTS[math.random(#PANTS)]
	return Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
end

-- Avatars are downloaded once, when the server starts, and copied for every seat: a bot has to be in its
-- chair before the first tile is dealt.
local CAST = 8
local cast = {}
local function recruit()
	for i = 1, CAST do
		task.spawn(function()
			for try = 1, 6 do
				local ok, model = pcall(makeBot)
				if ok then
					model.Archivable = true
					table.insert(cast, model)
					return
				end
				warn("[Bot] no avatar: " .. tostring(model))
				task.wait(2 ^ try)
			end
		end)
		task.wait(0.1 * i)
	end
end

-- A seated avatar, so bots can celebrate like everyone else.
local dealt = 0
local function spawnBot(id, seat, cf)
	local deadline = os.clock() + 60
	while #cast == 0 do
		if os.clock() > deadline then
			return nil
		end
		task.wait(0.2)
	end
	-- In turn, so the three at one table look different
	dealt += 1
	local model = cast[dealt % #cast + 1]:Clone()
	model.Name = `Bot_{id}_{seat}`
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	model.HumanoidRootPart.Anchored = true
	model:PivotTo(cf)
	model.Parent = botFolder
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local sit = Instance.new("Animation")
	sit.AnimationId = "rbxassetid://2506281703"
	pcall(function()
		local track = animator:LoadAnimation(sit)
		track.Looped = true
		track:Play()
	end)
	return model
end

local tables = {}
local seatOf = {} -- [player] = { table, seat }
local rng = Random.new()

local Table = {}
Table.__index = Table

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

function Table:_newBot()
	local used = {}
	for s = 1, 4 do
		if self.seats[s] then
			used[self.seats[s].name] = true
		end
	end
	local name
	repeat
		name = pick(BOT_NAMES)
	until not used[name]
	local look = table.clone(Catalog.defaults)
	look.celebration = pick(Catalog.celebrations).id
	return { bot = true, name = name, userId = 0, rating = Config.BOT_RATING, look = look }
end

function Table:_embody(s)
	local o = self.seats[s]
	task.spawn(function()
		local model = spawnBot(self.id, s, self.chairs[s])
		if model and self.seats[s] ~= o then
			model:Destroy()
		else
			o.model = model
		end
	end)
end

function Table:humans()
	local n = 0
	for s = 1, 4 do
		if self.seats[s] and self.seats[s].player then
			n += 1
		end
	end
	return n
end

function Table:summary()
	local seats = {}
	for s = 1, 4 do
		local o = self.seats[s]
		seats[s] = o
				and {
					name = o.name,
					userId = o.userId,
					bot = o.bot or false,
					rating = o.rating,
				}
			or false
	end
	return { state = self.state, mode = self.mode, seats = seats, startsAt = self.startsAt }
end

function Table:announce()
	Net.TableState:FireAllClients(self.id, self:summary())
end

-- Hidden tiles never leave the server: other hands are sent as a count.
function Table:view(seat)
	local r, m = self.round, self.match
	if not r then
		return nil
	end
	local over = r.phase == "over"
	local seats = {}
	for s = 1, 4 do
		local o = self.seats[s]
		seats[s] = {
			name = o.name,
			userId = o.userId,
			bot = o.bot or false,
			rating = o.rating,
			-- The win animation is for everyone. Table and tiles are not: each player sees only their own.
			look = { celebration = o.look.celebration },
			auto = o.auto or false,
			hand = s == seat and r.hands[s] or nil,
			count = #r.hands[s],
			melds = r.melds[s],
			discards = r.discards[s],
			riichi = r.riichi[s] or false,
			score = r.scores[s],
			wind = r:seatWind(s),
		}
	end
	local v = {
		n = self.version,
		mode = self.mode,
		seats = seats,
		you = seat,
		phase = r.phase,
		turn = r.turn,
		dealer = r.dealer,
		hand = m.hand,
		honba = m.honba,
		sticks = r.sticks,
		wallLeft = r:wallLeft(),
		cursor = r.cursor,
		kans = r.kans,
		dora = r:doraIndicators(),
		hasDrawn = r.drawn ~= nil,
		deadline = self.deadline,
		claimTile = r.phase == "claim" and r.claim.tile or nil,
	}
	if seat and not over then
		v.legal = r:legal(seat)
		v.drawn = r.phase == "turn" and r.turn == seat and r.drawn or nil
		v.waits = r.waits[seat]
		v.furiten = #r.waits[seat] > 0 and r:isFuriten(seat)
	end
	return v
end

local function filterEvents(events, seat)
	local out = {}
	for _, e in events do
		if e.type == "draw" and e.seat ~= seat then
			e = { type = "draw", seat = e.seat, rinshan = e.rinshan }
		end
		table.insert(out, e)
	end
	return out
end

function Table:_near(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - self.center.Position).Magnitude < Config.SPECTATE_DISTANCE
end

function Table:broadcast()
	self.version += 1
	local events = self.round:drain()
	for _, player in Players:GetPlayers() do
		local at = seatOf[player]
		local seat = at and at.table == self and at.seat or nil
		if seat or (not at and self:_near(player)) then
			Net.TableUpdate:FireClient(player, self.id, self:view(seat), filterEvents(events, seat))
		end
	end
	return events
end

function Table:resend(player)
	if self.round then
		local at = seatOf[player]
		local seat = at and at.table == self and at.seat or nil
		Net.TableUpdate:FireClient(player, self.id, self:view(seat), {})
	end
end

-- Seats a human. Returns the seat number.
function Table:sit(player, seat)
	if seatOf[player] or self.state == "playing" then
		return nil
	end
	if not seat then
		for s = 1, 4 do
			if not self.seats[s] then
				seat = s
				break
			end
		end
	end
	if not seat or self.seats[seat] then
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local profile = DataService.get(player)
	if not root or not humanoid or humanoid.Health <= 0 or not profile then
		return nil
	end
	self.seats[seat] = {
		player = player,
		name = player.DisplayName,
		userId = player.UserId,
		rating = profile.rating,
		look = ShopService.equipped(player),
		misses = 0,
	}
	seatOf[player] = { table = self, seat = seat }
	humanoid.Sit = true
	root.Anchored = true
	root.CFrame = self.chairs[seat]
	player:SetAttribute("TableId", self.id)
	player:SetAttribute("Seat", seat)
	if self.state == "idle" then
		self.state = "waiting"
		self.startsAt = workspace:GetServerTimeNow() + Config.LOBBY_COUNTDOWN
		task.spawn(self.countdown, self)
	end
	if self:humans() == 4 then
		self.startsAt = math.min(self.startsAt, workspace:GetServerTimeNow() + 3)
	end
	self:announce()
	return seat
end

function Table:_release(player)
	local at = seatOf[player]
	seatOf[player] = nil
	player:SetAttribute("TableId", nil)
	player:SetAttribute("Seat", nil)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and at then
		root.Anchored = false
		humanoid.Sit = false
		root.CFrame = self.chairs[at.seat] * CFrame.new(0, 1.5, 4)
	end
end

function Table:leave(player)
	local at = seatOf[player]
	if not at or at.table ~= self then
		return
	end
	if self.state == "playing" then
		-- Walking out counts as last place; a bot finishes the hand.
		local o = self.seats[at.seat]
		self:_settleQuitter(player, at.seat)
		o.player = nil
		o.bot = true
		o.auto = false
		o.name = "Bot (" .. o.name .. ")"
		o.userId = 0
		self:_embody(at.seat)
		self.wake += 1
	else
		self.seats[at.seat] = nil
	end
	self:_release(player)
	if self:humans() == 0 and self.state == "playing" then
		self.abandoned = true
		self.wake += 1
	end
	self:announce()
end

function Table:_ratings()
	local out = {}
	for s = 1, 4 do
		out[s] = self.seats[s].rating
	end
	return out
end

-- Rating change by seat for a final order.
function Table:_changes(order)
	local ratings, ks = self:_ratings(), {}
	for s = 1, 4 do
		local o = self.seats[s]
		local p = o.player and DataService.get(o.player)
		ks[s] = Rating.k(Config, ratings[s], p and p.ranked or Config.PLACEMENT)
	end
	return Rating.changes(order, ratings, ks)
end

function Table:_settleQuitter(player, seat)
	local p = DataService.get(player)
	if not p or self.settled then
		return
	end
	local order = {}
	for _, s in self.match:ranking() do
		if s ~= seat then
			table.insert(order, s)
		end
	end
	table.insert(order, seat)
	if self.rules.rated then
		local before = p.rating
		DataService.rate(player, self:_changes(order)[seat], 4)
		Net.Toast:FireClient(player, "ratingLost", { before - p.rating, p.rating })
	end
	p.matches += 1
	p.streak = 0
	DataService.markDirty(player)
	ShopService.push(player)
end

function Table:countdown()
	while self.state == "waiting" do
		if self:humans() == 0 then
			self.state = "idle"
			self.startsAt = nil
			self:announce()
			return
		end
		local staged = RunService:IsStudio() and workspace:GetAttribute("Rig")
		if staged or workspace:GetServerTimeNow() >= self.startsAt then
			break
		end
		task.wait(0.25)
	end
	self.state = "playing"
	self.startsAt = nil
	for s = 1, 4 do
		if not self.seats[s] then
			self.seats[s] = self:_newBot()
			self:_embody(s)
		end
	end
	self:announce()
	local ok, err = xpcall(self.play, debug.traceback, self)
	if not ok then
		warn("[Table " .. self.id .. "] " .. tostring(err))
	end
	self:reset()
end

function Table:reset()
	for s = 1, 4 do
		local o = self.seats[s]
		if o and o.player then
			self:_release(o.player)
		elseif o and o.model then
			o.model:Destroy()
		end
	end
	self.seats = {}
	self.round, self.match = nil, nil
	self.state = "idle"
	self.abandoned = false
	self.settled = false
	Net.TableUpdate:FireAllClients(self.id, nil, { { type = "clear" } })
	self:announce()
end

-- Waits, but returns early once every human has pressed continue or left.
function Table:pause(seconds, skippable)
	self.ready = {}
	local t = os.clock()
	while os.clock() - t < seconds and not self.abandoned do
		if skippable then
			local waiting = false
			for s = 1, 4 do
				local o = self.seats[s]
				if o.player and not self.ready[s] then
					waiting = true
				end
			end
			if not waiting then
				break
			end
		end
		task.wait(0.1)
	end
end

local EVENT_PAUSE = { deal = Config.DEAL_SECONDS, call = 0.9, riichi = 1.5, dora = 0.4 }

function Table:_defaultMove(seat)
	local r = self.round
	if r.phase == "claim" then
		return { type = "pass" }
	end
	local o = r:legal(seat)
	return {
		type = "discard",
		tile = r.drawn and table.find(o.discards, r.drawn) and r.drawn or o.discards[#o.discards],
	}
end

function Table:move(player, move)
	local at = seatOf[player]
	if not at or at.table ~= self or not self.round or not self.open then
		return
	end
	local o = self.seats[at.seat]
	if o.auto then
		o.auto = false
	end
	if self.round:apply(at.seat, move) then
		o.misses = 0
		self.wake += 1
	end
end

function Table:_awaiting()
	local out = {}
	for s = 1, 4 do
		if self.round:legal(s) then
			table.insert(out, s)
		end
	end
	return out
end

-- Studio only: set the workspace attribute "Rig" to a JSON { dealer, wall, looks } to stage one round.
local function takeRig()
	local raw = RunService:IsStudio() and workspace:GetAttribute("Rig")
	if not raw then
		return {}
	end
	workspace:SetAttribute("Rig", nil)
	return HttpService:JSONDecode(raw)
end

function Table:playRound()
	local rig = takeRig()
	for s, look in rig.looks or {} do
		self.seats[tonumber(s)].look = look
	end
	local r = Round.new({
		dealer = rig.dealer or self.match:dealer(),
		wall = rig.wall,
		honba = self.match.honba,
		sticks = self.match.sticks,
		scores = self.match.scores,
		random = function(n)
			return rng:NextInteger(1, n)
		end,
	})
	self.round = r
	while r.phase ~= "over" and not self.abandoned do
		-- Let clients finish the animation before anyone's clock starts.
		local hold = 0
		for _, e in r.events do
			hold = math.max(hold, EVENT_PAUSE[e.type] or 0)
		end
		local seconds = r.phase == "claim" and self.rules.claim or self.rules.turn
		self.deadline = workspace:GetServerTimeNow() + hold + seconds
		self.open = true
		self:broadcast()

		local version = self.version
		local wake = self.wake
		local started = os.clock()
		local phase = r.phase
		local plan = {}
		for _, s in self:_awaiting() do
			local o = self.seats[s]
			if o.bot then
				plan[s] = hold + rng:NextNumber(0.55, 1.35)
			elseif o.auto then
				plan[s] = hold + 0.5
			end
		end
		while self.version == version and r.phase == phase and not self.abandoned do
			local now = os.clock() - started
			for _, s in self:_awaiting() do
				local o = self.seats[s]
				if o.bot and not plan[s] then
					plan[s] = now + 0.8
				end
				if plan[s] and now >= plan[s] and self.wake == wake then
					local move = o.bot and Bot.choose(r, s) or self:_defaultMove(s)
					if not r:apply(s, move) then
						r:apply(s, self:_defaultMove(s))
					end
					self.wake += 1
					break
				elseif now >= hold + seconds and not o.bot then
					o.misses = (o.misses or 0) + 1
					if o.misses >= Config.AFK_AFTER then
						o.auto = true
					end
					r:apply(s, self:_defaultMove(s))
					self.wake += 1
				end
			end
			if self.wake ~= wake then
				if #r.events > 0 then
					break
				end
				-- Somebody answered a claim but others still think: keep the same clock running.
				wake = self.wake
			end
			task.wait(0.05)
		end
		self.open = false
	end
	self.open = false
	if self.abandoned then
		return nil
	end
	self.deadline = nil
	return r.result
end

function Table:_resultSeconds(result)
	if result.type ~= "win" then
		return 7
	end
	local total = Config.CALLOUT_SECONDS
	for _, w in result.wins do
		local look = self.seats[w.seat].look
		total += Config.CELEBRATION_SECONDS[look.celebration] + Config.SCORE_SECONDS
		if w.result.limit == "yakuman" then
			total += Config.YAKUMAN_SECONDS
		end
	end
	return total
end

function Table:play()
	for s = 1, 4 do
		self.seats[s].misses = 0
	end
	self.match = Match.new(rng:NextInteger(1, 4))
	self.settled = false
	repeat
		local result = self:playRound()
		if not result then
			return
		end
		for _, w in result.wins or {} do
			local player = self.seats[w.seat].player
			local p = player and DataService.get(player)
			if p then
				p.hands += 1
				p.bestHand = math.max(p.bestHand, w.points)
				if w.result.limit == "yakuman" then
					p.yakuman += 1
				end
				DataService.markDirty(player)
			end
		end
		self:broadcast()
		self:pause(self:_resultSeconds(result), true)
		if self.abandoned then
			return
		end
	until self.match:advance(result)

	local ranking = self.match:ranking()
	local changes = self.rules.rated and self:_changes(ranking) or {}
	self.settled = true
	local standings = {}
	for place, s in ranking do
		local o = self.seats[s]
		local p = o.player and DataService.get(o.player)
		local before
		if p then
			before = p.rating
			if changes[s] then
				DataService.rate(o.player, changes[s], place)
			end
			p.matches += 1
			if place == 1 then
				p.wins += 1
				p.streak += 1
			else
				p.streak = 0
			end
			DataService.markDirty(o.player)
			ShopService.push(o.player)
		end
		table.insert(standings, {
			seat = s,
			name = o.name,
			userId = o.userId,
			bot = o.bot or false,
			score = self.match.scores[s],
			before = before,
			change = p and changes[s] and p.rating - before or nil,
			ranked = p and p.ranked or nil,
			rating = p and p.rating or nil,
		})
	end
	if self.rules.crown then
		local present = {}
		for s = 1, 4 do
			if self.seats[s].player then
				table.insert(present, self.seats[s].player)
			end
		end
		Crown.settle(self.seats[ranking[1]].player, present)
	end
	local event = { { type = "matchOver", standings = standings, mode = self.mode } }
	for _, player in Players:GetPlayers() do
		local at = seatOf[player]
		if (at and at.table == self) or (not at and self:_near(player)) then
			Net.TableUpdate:FireClient(player, self.id, self:view(at and at.seat), event)
		end
	end
	self:pause(16, true)
end

function TableService.add(id, center, chairs, mode)
	tables[id] = setmetatable({
		id = id,
		center = center,
		chairs = chairs,
		mode = mode,
		rules = Config.MODES[mode],
		seats = {},
		state = "idle",
		version = 0,
		wake = 0,
		ready = {},
	}, Table)
	return tables[id]
end

function TableService.sit(player, id, seat)
	return tables[id] and tables[id]:sit(player, seat)
end

-- Finds a seat in one area of the parlour, or anywhere when no area is named.
function TableService.quickPlay(player, mode)
	if seatOf[player] or (mode ~= nil and (type(mode) ~= "string" or not Config.MODES[mode])) then
		return
	end
	-- Someone who presses the button while still joining gets a seat as soon as they can have one.
	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart", 10)
	if not DataService.waitFor(player) or seatOf[player] then
		return
	end
	-- Prefer the fullest table that is still waiting.
	local best, bestCount = nil, -1
	for _, t in tables do
		if t.state ~= "playing" and (not mode or t.mode == mode) then
			local n = t:humans()
			if n < 4 and n > bestCount then
				best, bestCount = t, n
			end
		end
	end
	if not best or not best:sit(player) then
		Net.Toast:FireClient(player, "tablesFull")
	end
end

function TableService.leave(player)
	local at = seatOf[player]
	if at then
		at.table:leave(player)
	end
end

-- Everyone sees it; bots at the table often answer.
local ANSWERS =
	{ wave = "wave", clap = "clap", laugh = "laugh", shock = "laugh", think = "taunt", taunt = "shock" }
local lastEmote = {}
function TableService.emote(player, index, target)
	local at = seatOf[player]
	local now = os.clock()
	if
		not at
		or type(index) ~= "number"
		or not Config.EMOTES[index]
		or now - (lastEmote[player] or 0) < Config.EMOTE_COOLDOWN
	then
		return
	end
	if type(target) ~= "number" or not at.table.seats[target] or target == at.seat then
		target = nil
	end
	lastEmote[player] = now
	Net.Emote:FireAllClients(at.table.id, at.seat, index, target)
	local answer = table.find(Config.EMOTES, ANSWERS[Config.EMOTES[index]])
	for s, o in at.table.seats do
		if o and o.bot and rng:NextNumber() < (target == nil and 0.45 or target == s and 0.9 or 0.15) then
			task.delay(rng:NextNumber(0.9, 2.2), function()
				if at.table.seats[s] == o then
					Net.Emote:FireAllClients(at.table.id, s, answer, at.seat)
				end
			end)
		end
	end
end

function TableService.forget(player)
	lastEmote[player] = nil
end

function TableService.start()
	task.spawn(recruit)
	Net.Emote.OnServerEvent:Connect(TableService.emote)
	Net.Move.OnServerEvent:Connect(function(player, move)
		local at = seatOf[player]
		if at and type(move) == "table" then
			at.table:move(player, move)
		end
	end)
	Net.Leave.OnServerEvent:Connect(TableService.leave)
	Net.QuickPlay.OnServerEvent:Connect(TableService.quickPlay)
	Net.Continue.OnServerEvent:Connect(function(player)
		local at = seatOf[player]
		if at then
			at.table.ready[at.seat] = true
		end
	end)
	ShopService.onEquip(function(player)
		local at = seatOf[player]
		if at then
			at.table.seats[at.seat].look = ShopService.equipped(player)
			at.table:announce()
			if at.table.round then
				for _, viewer in Players:GetPlayers() do
					if seatOf[viewer] and seatOf[viewer].table == at.table then
						at.table:resend(viewer)
					end
				end
			end
		end
	end)
end

function TableService.sync(player)
	for id, t in tables do
		Net.TableState:FireClient(player, id, t:summary())
		if t.round and t:_near(player) then
			t:resend(player)
		end
	end
end

return TableService
