local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Layout = require(Shared.Layout)
local Tiles = require(Shared.Mahjong.Tiles)
local Coach = require(Shared.Coach)
local Shanten = require(Shared.Mahjong.Shanten)

local MeshLibrary = require("./MeshLibrary")
MeshLibrary.load()
require("./Materials").prepare()
task.spawn(function()
	require("./Room").dress(workspace:WaitForChild("Hall"))
end)
task.spawn(require("./Dragon").load)
local TableView = require("./TableView")
local Celebration = require("./Celebration")
local Emotes = require("./Emotes")
local Hud = require("./Hud")
local Shop = require("./Shop")
local Ladder = require("./Ladder")
local Guide = require("./Guide")
local Audio = require("./Audio")
local Fx = require("./Fx")
local Ui = require("./Ui")
local Locale = require("./Locale")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local U = Config.UNIT
local L = Locale.t

pcall(function()
	StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)
player.PlayerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local views, states = {}, {}
local hallFolder = workspace:WaitForChild("Hall")
for id in Config.TABLES do
	local model = hallFolder:WaitForChild("Table" .. id)
	local v = TableView.new(id, model:GetAttribute("Center"))
	v.chairs = {}
	for s = 1, 4 do
		v.chairs[s] = model:WaitForChild("Chair" .. s)
	end
	v.model = model
	v.token = 0
	v.label = Hud.tableLabel(model:WaitForChild("Blocker"))
	views[id] = v
end

local mine -- the TableView we sit at
local seat
local legal, riichiMode, hovered, cursor = nil, false, nil, nil
local dealtAt = 0 -- until then the table is still dealing

---------------------------------------------------------------- camera

local FOV = 50
local seatCamera
local cinematic -- { cframe, fov } while a celebration runs

local function fitCamera()
	if not mine then
		return
	end
	local base = Layout.seat(mine.center, seat)
	seatCamera = CFrame.lookAt(
		(base * CFrame.new(0, 14.2 * U, 18.6 * U)).Position,
		(base * CFrame.new(0, -1.5 * U, 1.9 * U)).Position
	)
	local size = camera.ViewportSize
	local tan = math.tan(math.rad(FOV / 2))
	local distance = math.max(5.2, 15.5 * 1.03 * U / 0.86 / (2 * tan * size.X / size.Y))
	mine.rack = mine.rack or { slots = 14 }
	mine.rack.camera = seatCamera
	mine.rack.distance = distance
	mine.rack.y = -tan * distance + 0.52
	mine:refit()
end

-- Looking up from the tiles at the faces around the table. `at` is 1 for everyone, or the place of one player:
-- 2 to the right, 3 across, 4 to the left.
local look: any = { on = false, at = 1, k = 0, turn = 0, near = 0 }
local TURN = { 0, -45, 0, 45 }
local characterOf -- below, with the server updates

local function setLook(on, at)
	on = on and mine ~= nil and not cinematic
	look.on, look.at = on, at or 1
	Hud.emotes(on)
end

local function lookCamera(dt)
	local blend = 1 - math.exp(-dt * 9)
	local size = camera.ViewportSize
	local aspect = size.X / size.Y
	local base = Layout.seat(mine.center, seat)
	-- Everyone: from behind your own chair, turning a little with the pointer.
	local pointer = 0
	if look.at == 1 and UserInputService.MouseEnabled then
		pointer = math.clamp(UserInputService:GetMouseLocation().X / size.X * 2 - 1, -1, 1)
	end
	look.turn += (-pointer * 3 - look.turn) * blend
	local wide = math.clamp(2 * math.deg(math.atan(1.12 / aspect)), 48, 82)
	local all = base
		* CFrame.new(0, 4.7, 10.6)
		* CFrame.Angles(0, math.rad(look.turn), 0)
		* CFrame.Angles(-0.2, 0, 0)
	-- One: leaning in towards that face.
	look.near += ((look.at > 1 and 1 or 0) - look.near) * blend
	if look.at > 1 then
		look.last = look.at
	end
	local cf, fov = all, wide
	if look.last and look.near > 0.004 then
		local s = (seat + look.last - 2) % 4 + 1
		local there = Layout.seat(mine.center, s) * CFrame.new(0, 2.1, Config.SEAT_DISTANCE)
		local character = mine.view and characterOf(mine, mine.view, s)
		local head = character and character:FindFirstChild("Head")
		local face = head and head.Position or there.Position
		face = look.face and look.face:Lerp(face, blend) or face
		look.face = face
		local eye = (base * CFrame.new(0, 3.5, 7.4)).Position:Lerp(face, 0.3) + Vector3.new(0, 0.5, 0)
		local one = CFrame.lookAt(eye, face + Vector3.new(0, 0.05, 0))
		cf, fov = all:Lerp(one, look.near), wide + (40 - wide) * look.near
	end
	return cf, fov, aspect
end

local ownParts = {}
local function hideOwnCharacter(value)
	for _, p in ownParts do
		p.LocalTransparencyModifier = value
	end
end

RunService:BindToRenderStep("TableCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if not mine then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	if cinematic then
		camera.CFrame = cinematic.cframe * Fx.offset
		camera.FieldOfView = math.max(cinematic.fov - Fx.zoom, 12)
	else
		local cf, fov = seatCamera, FOV
		if look.on and legal and Hud.timeLeft() < 5 then
			setLook(false)
		end
		local before = look.k
		look.k = math.clamp(look.k + (look.on and dt or -dt) / 0.6, 0, 1)
		if look.k > 0 then
			local k = look.k * look.k * (3 - 2 * look.k)
			local there, wide, aspect = lookCamera(dt)
			cf, fov = cf:Lerp(there, k), fov + (wide - fov) * k
			local tan = math.tan(math.rad(fov / 2))
			local distance =
				math.max(5.2 * math.tan(math.rad(FOV / 2)) / tan, 15.5 * 1.03 * U / 0.86 / (2 * tan * aspect))
			-- Leaning in, the tiles sink out of the picture.
			mine:carryRack(cf, distance, -tan * distance + 0.52 - look.near * 1.6)
		elseif before > 0 then
			look.last, look.face, look.near = nil, nil, 0
			fitCamera()
		end
		camera.CFrame = cf * Fx.offset
		camera.FieldOfView = fov
	end
	hideOwnCharacter(1)
end)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitCamera)

---------------------------------------------------------------- choosing a move

local function send(move)
	legal = nil
	riichiMode = false
	Hud.coach(nil)
	Hud.actions({})
	Hud.hint(nil)
	Hud.waits(nil)
	Hud.timer(nil)
	if mine then
		mine:raise(nil)
		mine:highlight(nil)
	end
	hovered, cursor = nil, nil
	Net.Move:FireServer(move)
end

local function allowed()
	if not legal or not legal.discards then
		return {}
	end
	return riichiMode and legal.riichi or legal.discards
end

local function paint()
	if not mine then
		return
	end
	local ok = allowed()
	for id, t in mine.known do
		if t.own then
			t:shade(riichiMode and not table.find(ok, id))
		end
	end
end

local function visibleLeft(v, kinds)
	local seen = {}
	local function add(id)
		local k = Tiles.kind(id)
		seen[k] = (seen[k] or 0) + 1
	end
	for _, id in v.seats[v.you].hand do
		add(id)
	end
	for s = 1, 4 do
		for _, d in v.seats[s].discards do
			if not d.calledBy then
				add(d.tile)
			end
		end
		for _, m in v.seats[s].melds do
			for _, id in m.tiles do
				add(id)
			end
		end
	end
	for _, id in v.dora do
		add(id)
	end
	local left = {}
	for _, k in kinds do
		left[k] = math.max(0, 4 - (seen[k] or 0))
	end
	return left
end

local waitCache = {}
local function showWaits(id)
	local v = mine and mine.view
	if not v or not v.you then
		Hud.waits(nil)
		return
	end
	local me = v.seats[v.you]
	local kinds, furiten
	if id and legal and legal.discards then
		local key = Tiles.kind(id)
		if waitCache[key] == nil then
			local counts = Tiles.counts(me.hand)
			counts[key] -= 1
			waitCache[key] = Shanten.waits(counts, #me.melds)
		end
		kinds = waitCache[key]
		for _, d in me.discards do
			if table.find(kinds, Tiles.kind(d.tile)) then
				furiten = true
			end
		end
		furiten = furiten or table.find(kinds, key) ~= nil
	else
		kinds, furiten = v.waits or {}, v.furiten
	end
	if #kinds == 0 then
		Hud.waits(nil)
		return
	end
	Hud.waits({ kinds = kinds, left = visibleLeft(v, kinds), furiten = furiten, set = Hud.tileSet })
end

local function hover(id)
	if hovered == id then
		return
	end
	hovered = id
	if mine then
		mine:raise(id)
		mine:highlight(id and Tiles.kind(id) or nil)
		showWaits(id)
		if id then
			Audio.play("tap", 0.12, 1.5)
		end
	end
end

local function discard(id)
	if table.find(allowed(), id) then
		send({ type = "discard", tile = id, riichi = riichiMode or nil })
	end
end

local present
local function setRiichi(on)
	riichiMode = on
	paint()
	present()
end

-- The coach only helps where nothing is at stake.
local coaching = false
local newcomer = false -- has not finished a match yet
local advice, advisedFor
local function advise(v)
	if not coaching or v.mode ~= "classic" or not legal or v.seats[v.you].auto then
		return nil
	end
	if advisedFor ~= v then
		local ok, tip = pcall(Coach.advise, v)
		if not ok then
			warn("[Coach] " .. tostring(tip))
		end
		advice, advisedFor = ok and tip or nil, v
	end
	return advice
end
local function showAdvice(tip, set, buttons)
	if not tip then
		Hud.coach(nil)
		return
	end
	local what = tip.riichi and not riichiMode and "do_riichi" or "do_" .. tip.type
	local why = L("why_" .. tip.why)
	if tip.steps and tip.steps > 0 and tip.why ~= "locked" then
		why ..= " " .. L("steps", tip.steps)
	end
	Hud.coach({
		title = tip.tile and L(what, Locale.tile(Tiles.kind(tip.tile))) or L(what),
		why = why,
		tile = tip.tile,
		set = set,
	}, buttons > 2)
end

-- Offers exactly the moves the server said are legal.
present = function()
	local v = mine and mine.view
	if not v or not legal then
		Hud.coach(nil)
		Hud.actions({})
		return
	end
	local set = Hud.tileSet
	local out = {}
	local function add(id, text, kind, run, tiles)
		table.insert(out, { id = id, label = text, kind = kind, run = run, tiles = tiles, set = set })
	end
	local tip = advise(v)
	-- Rings the button the coach means.
	local function finish()
		for _, a in out do
			a.tip = tip ~= nil
				and a.id == (tip.riichi and "riichi" or tip.type)
				and (not tip.tiles or a.tiles == tip.tiles)
		end
		showAdvice(tip, set, #out)
		Hud.actions(out)
	end
	if riichiMode then
		Hud.hint(not tip and L("riichiPick") or nil, Ui.color.gold)
		add("cancel", L("cancel"), "quiet", function()
			setRiichi(false)
		end)
		finish()
		return
	end
	Hud.hint(nil)
	if legal.discards then
		if legal.kyuushu then
			add("kyuushu", L("kyuushu"), "quiet", function()
				send({ type = "kyuushu" })
			end)
		end
		for _, k in legal.ankan do
			add("ankan", L("kan"), "quiet", function()
				send({ type = "ankan", kind = k })
			end, { k * 4 })
		end
		for _, id in legal.kakan do
			add("kakan", L("kan"), "quiet", function()
				send({ type = "kakan", tile = id })
			end, { id })
		end
		if #legal.riichi > 0 then
			add("riichi", L("riichi"), "primary", function()
				setRiichi(true)
			end)
		end
		if legal.tsumo then
			add("tsumo", L("tsumo"), "danger", function()
				send({ type = "tsumo" })
			end)
		end
	else
		add("pass", L("pass"), "quiet", function()
			send({ type = "pass" })
		end)
		for _, pair in legal.chi do
			add("chi", L("chi"), "quiet", function()
				send({ type = "chi", tiles = pair })
			end, pair)
		end
		for _, pair in legal.pon do
			add("pon", L("pon"), "primary", function()
				send({ type = "pon", tiles = pair })
			end, pair)
		end
		if legal.minkan then
			add("minkan", L("kan"), "primary", function()
				send({ type = "minkan" })
			end)
		end
		if legal.ron then
			add("ron", L("ron"), "danger", function()
				send({ type = "ron" })
			end)
		end
	end
	finish()
end

-- Hangs the marker over the tile to discard and names the one that is raised.
local function drawPointer()
	local v = mine and mine.view
	if not v or not v.you or not coaching or v.mode ~= "classic" or cinematic or look.k > 0 then
		Hud.pointAt(nil)
		return
	end
	local function top(id)
		local t = id and mine.known[id]
		-- A tile that was just drawn is still on its way from the wall.
		if not t or not t.own or t.goal and (t.goal.Position - t.cf.Position).Magnitude > 0.4 then
			return nil
		end
		return (camera:WorldToScreenPoint(t.cf * Vector3.new(0, 0.7 * U, 0)))
	end
	local tip = legal and advisedFor == v and advice
	Hud.pointAt(
		tip and top(tip.tile) or nil,
		os.clock() > dealtAt and top(hovered) or nil,
		hovered and Locale.tile(Tiles.kind(hovered))
	)
end

local function setCoaching(on, save)
	coaching, advisedFor = on, nil
	Guide.setCoach(on)
	present()
	if save then
		Net.Coach:FireServer(on)
		if on and mine and mine.view and mine.view.mode ~= "classic" then
			Hud.toast(L("coachClassic"))
		end
	end
end

---------------------------------------------------------------- pointer, keyboard, gamepad

local function covered()
	return Shop.isOpen() or Guide.isOpen()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function tileAt(position)
	if not mine or not mine.rack or mine.locked then
		return nil
	end
	local parts, owner = {}, {}
	for id, t in mine.known do
		if t.own then
			table.insert(parts, t.body)
			owner[t.body] = id
		end
	end
	rayParams.FilterDescendantsInstances = parts
	local ray = camera:ViewportPointToRay(position.X, position.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 40, rayParams)
	return hit and owner[hit.Instance] or nil
end

UserInputService.InputChanged:Connect(function(input, processed)
	if
		input.UserInputType == Enum.UserInputType.MouseMovement
		and mine
		and not covered()
		and os.clock() > dealtAt
	then
		cursor = nil
		hover(not processed and tileAt(input.Position + Vector3.new(0, GuiService:GetGuiInset().Y, 0)) or nil)
	end
end)

-- The place (2 right, 3 across, 4 left) of the opponent whose head or chest is under a point on the screen.
local function personAt(point)
	local best, nearest = nil, 0.15 * camera.ViewportSize.Y
	for place = 2, 4 do
		local s = (seat + place - 2) % 4 + 1
		local character = mine.view and characterOf(mine, mine.view, s)
		local head = character and character:FindFirstChild("Head")
		if head then
			for down = 0, 1.4, 0.7 do
				local at, seen = camera:WorldToViewportPoint(head.Position - Vector3.new(0, down, 0))
				local off = (Vector2.new(at.X, at.Y) - Vector2.new(point.X, point.Y)).Magnitude
				if seen and off < nearest then
					best, nearest = place, off
				end
			end
		end
	end
	return best
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not mine or covered() then
		return
	end
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		local id = tileAt(input.Position + Vector3.new(0, GuiService:GetGuiInset().Y, 0))
		if not id then
			if touch then
				hover(nil)
			end
			-- Looking around: press someone to lean in to them, press beside them to lean back.
			if look.on then
				setLook(true, personAt(input.Position + Vector3.new(0, GuiService:GetGuiInset().Y, 0)) or 1)
			end
			return
		end
		-- On touch the first tap picks the tile up and the second plays it.
		if touch and hovered ~= id then
			hover(id)
		else
			discard(id)
		end
	end
end)

local function step(by)
	if look.on and UserInputService:GetLastInputType().Name:find("Gamepad") then
		return -- the pad is choosing an emote
	end
	local v = mine and mine.view
	local hand = v and v.you and v.seats[v.you].hand
	if not hand or #hand == 0 then
		return
	end
	cursor = ((cursor or (by > 0 and 0 or 1)) + by - 1) % #hand + 1
	hover(hand[cursor])
end

local context = Instance.new("InputContext")
context.Name = "TableControls"
context.Enabled = false
local function bind(name, keys, run)
	local a = Instance.new("InputAction")
	a.Name = name
	a.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode = key
		b.Parent = a
	end
	a.Parent = context
	a.Pressed:Connect(run)
end
bind("Previous", { Enum.KeyCode.Left, Enum.KeyCode.A, Enum.KeyCode.DPadLeft }, function()
	step(-1)
end)
bind("Next", { Enum.KeyCode.Right, Enum.KeyCode.D, Enum.KeyCode.DPadRight }, function()
	step(1)
end)
bind("Discard", { Enum.KeyCode.Return, Enum.KeyCode.Space, Enum.KeyCode.ButtonX }, function()
	if hovered and not covered() then
		discard(hovered)
	end
end)
bind("Pass", { Enum.KeyCode.Q, Enum.KeyCode.ButtonB }, function()
	if riichiMode then
		setRiichi(false)
	elseif legal and not legal.discards then
		send({ type = "pass" })
	end
end)
bind("Win", { Enum.KeyCode.E, Enum.KeyCode.ButtonY }, function()
	if not legal then
		return
	elseif legal.tsumo then
		send({ type = "tsumo" })
	elseif legal.ron then
		send({ type = "ron" })
	elseif legal.riichi and #legal.riichi > 0 then
		setRiichi(not riichiMode)
	end
end)
context.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------- sitting down and leaving

-- Your table and tiles, where you sit, for your eyes only. The other tables keep the plain look of the house.
local function dress()
	local own = Shop.wearing()
	Hud.tileSet = own.tileSet
	if mine then
		mine:dress(own)
	end
end

local function onSeat()
	local id = player:GetAttribute("TableId")
	seat = player:GetAttribute("Seat")
	local before = mine
	mine = id and views[id] or nil
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, mine == nil)
	end
	context.Enabled = mine ~= nil
	Hud.setHall(mine == nil)
	Guide.offer(newcomer and mine == nil)
	if mine and Ladder.isOpen() then
		Ladder.close()
	end
	Hud.seated(mine ~= nil)
	dress()
	if before and before ~= mine then
		before:dress(require(Shared.Catalog).defaults)
	end
	if mine then
		ownParts = {}
		for _, d in character and character:GetDescendants() or {} do
			if d:IsA("BasePart") then
				table.insert(ownParts, d)
			end
		end
		fitCamera()
		Audio.play("chips", 0.4)
		Net.Ready:FireServer() -- a match that has already begun is sent again, now with our hand
	elseif before then
		setLook(false)
		look.k = 0
		before.rack = nil
		before:aimLamp()
		cinematic = nil
		legal = nil
		Hud.cinema(false)
		Hud.closePanel()
		Hud.waitingUntil(nil)
		hideOwnCharacter(0)
		-- The walking camera goes on from where it is told to look; a scene cut short may have left it under the table.
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local at = root.Position + Vector3.new(0, 1.5, 0)
			camera.CFrame = CFrame.lookAt(at - root.CFrame.LookVector * 11 + Vector3.new(0, 4.5, 0), at)
		end
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
		camera.CameraSubject = humanoid
	end
end

local function refreshPrompts(id)
	local state = states[id]
	local seated = 0
	for s = 1, 4 do
		seated += state and state.seats[s] and 1 or 0
	end
	Hud.setTableLabel(views[id].label, id, Config.TABLES[id].mode, state and state.state == "playing", seated)
	views[id].label.Enabled = mine == nil
	for _, d in views[id].model:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.ActionText = L("sit")
			d.ObjectText = L(Config.TABLES[id].mode) .. ", " .. L("tableLabel", id)
			d.Enabled = mine == nil
				and state ~= nil
				and state.state ~= "playing"
				and not state.seats[d:GetAttribute("Seat")]
		end
	end
end
local function refreshAllPrompts()
	for id in views do
		refreshPrompts(id)
	end
end
local pendingSeat = false
local function seatChanged()
	-- TableId and Seat arrive separately; act once both are in.
	if pendingSeat then
		return
	end
	pendingSeat = true
	task.defer(function()
		pendingSeat = false
		if (player:GetAttribute("TableId") == nil) == (player:GetAttribute("Seat") == nil) then
			onSeat()
			refreshAllPrompts()
		end
	end)
end
player:GetAttributeChangedSignal("TableId"):Connect(seatChanged)
player:GetAttributeChangedSignal("Seat"):Connect(seatChanged)

Net.TableState.OnClientEvent:Connect(function(id, state)
	states[id] = state
	refreshPrompts(id)
	if mine and mine.id == id then
		Hud.waitingUntil(state.state == "waiting" and state.startsAt or nil)
	end
end)

---------------------------------------------------------------- server updates

function characterOf(view, v, s)
	local userId = v.seats[s].userId
	if userId and userId ~= 0 then
		local p = Players:GetPlayerByUserId(userId)
		return p and p.Character
	end
	local bots = workspace:FindFirstChild("Bots")
	return bots and bots:FindFirstChild(`Bot_{view.id}_{s}`)
end

local function finishRound(view, v, result, token)
	local seated = view == mine
	Emotes.stop(view)
	if seated then
		setLook(false)
	end
	local function cancelled()
		return view.token ~= token
	end
	local function continue_()
		Hud.closePanel()
		Net.Continue:FireServer()
	end
	if seated then
		legal = nil
		Hud.coach(nil)
		Hud.actions({})
		Hud.waits(nil)
		Hud.timer(nil)
		Hud.hint(nil)
		view:raise(nil)
		view:highlight(nil)
	end
	if result.type ~= "win" then
		-- Tenpai hands are shown face up.
		for s = 1, 4 do
			local hand = result.hands and result.hands[s]
			if hand and #view.hidden[s] == #hand then
				for i, t in view.hidden[s] do
					t:reveal(hand[i])
					t:move(
						view:seatCF(s) * Layout.handOpen(i, #hand, #v.seats[s].melds),
						0.35,
						{ delay = i * 0.03, arc = 0.4 }
					)
				end
				Audio.play("slam", 0.5)
			end
		end
		task.wait(1.1)
		if seated and not cancelled() then
			Hud.drawn(result, v, continue_)
		end
		return
	end
	for i, win in result.wins do
		if cancelled() then
			return
		end
		local who = v.seats[win.seat]
		local set = require(Shared.Catalog).get("tileSet", view.look.tileSet)
		if seated then
			Hud.closePanel()
			if i == 1 then
				Audio.duck(Config.CALLOUT_SECONDS + 6)
			end
			Audio.play("gong", 1)
			Audio.play("whoosh", 0.7)
			Fx.flash(Ui.color.red, 0.3, 0.5)
			Fx.shake(0.6)
			Hud.callout(
				win.from and "RON!" or "TSUMO!",
				win.from and Ui.color.red or Color3.fromRGB(176, 118, 28),
				who,
				0.9,
				true
			)
			if win.from then
				local tile = view.known[win.tile]
				if tile then
					Fx.ring(CFrame.new(tile.cf.Position), Ui.color.red, 7, 0.8)
				end
			end
		else
			Fx.ring(view:seatCF(win.seat) * CFrame.new(0, 0.1, 10 * U), set.fx[1], 8, 0.8)
		end
		task.wait(Config.CALLOUT_SECONDS)
		if cancelled() then
			return
		end
		if seated then
			Hud.cinema(true, require(Shared.Catalog).get("celebration", who.look.celebration).name)
		end
		local ok, err = pcall(Celebration.play, view, win, who, {
			character = characterOf(view, v, win.seat),
			cancelled = cancelled,
			setCamera = seated and function(cf, fov)
				cinematic = { cframe = cf, fov = fov }
			end or nil,
		})
		if not ok then
			warn("[Celebration] " .. tostring(err))
		end
		if seated and not cancelled() then
			Fx.blur(14)
			Hud.score(win, v, i == #result.wins and continue_ or nil, cancelled)
			local t = os.clock()
			while i < #result.wins and os.clock() - t < 5 and not cancelled() do
				task.wait(0.1)
			end
		end
	end
end

Net.TableUpdate.OnClientEvent:Connect(function(id, v, events)
	local view = views[id]
	if not view then
		return
	end
	local over, standings, dealt
	for _, e in events do
		if e.type == "over" then
			over = e.result
		elseif e.type == "matchOver" then
			standings = e.standings
		elseif e.type == "deal" then
			dealt = true
		end
	end
	local seated = view == mine
	if dealt or not v or standings then
		view.token += 1 -- stops any celebration still running
		view.locked = false
		if seated or not mine then
			cinematic = nil
			Hud.cinema(false)
			Hud.closePanel()
			Fx.blur(0)
			Fx.mood(false)
		end
	end
	if not v then
		view:clear()
		return
	end
	if standings then
		if seated then
			Hud.standings(standings, function()
				Hud.closePanel()
				Net.Continue:FireServer()
			end)
			Audio.play("applause", 0.8)
			Audio.play("gongLong", 0.7)
			local C = Ui.color
			Fx.confetti(view.center * CFrame.new(0, 11, 0), { C.gold, C.red, C.paper }, 110)
		end
		return
	end
	view:apply(v, over and {} or events)
	waitCache = {}
	if seated then
		Hud.view(v)
		Hud.waitingUntil(nil)
	end
	for _, e in events do
		local who = e.seat and v.seats[e.seat]
		if e.type == "riichi" then
			if seated then
				Hud.callout("RIICHI!", Color3.fromRGB(150, 24, 34), who, 0.95)
				Audio.play("gong", 0.7, 1.2)
				Fx.flash(Ui.color.gold, 0.2, 0.4)
			end
		elseif e.type == "call" and seated then
			local name = e.call == "chi" and "CHI" or e.call == "pon" and "PON" or "KAN"
			Hud.callout(name, Color3.fromRGB(58, 40, 44), who, 0.5)
			Audio.play("whoosh", 0.5)
		end
	end
	if over then
		view.token += 1
		task.spawn(finishRound, view, v, over, view.token)
		return
	end
	if seated then
		local before = legal
		legal = v.legal
		if legal and not before then
			setLook(false) -- your turn: eyes on the table
		end
		riichiMode = false
		if hovered and not table.find(v.seats[v.you].hand, hovered) then
			hover(nil)
		end
		local function turn()
			paint()
			present()
			showWaits(hovered)
			Hud.timer(
				legal and v.deadline or nil,
				v.phase == "claim" and Config.MODES[v.mode].claim or Config.MODES[v.mode].turn
			)
			if v.seats[v.you].auto then
				Hud.hint(L("auto"), Ui.color.muted)
			elseif legal and not before and not legal.discards then
				Audio.play("sparkle", 0.4)
			end
		end
		if dealt then
			-- Nothing to press, and no hints about a hand that is still being dealt.
			dealtAt = os.clock() + Config.DEAL_SECONDS - 0.4
			legal = nil
			present()
			Hud.waits(nil)
			Hud.timer(nil)
			task.delay(Config.DEAL_SECONDS - 0.4, function()
				if mine == view and view.view == v then
					legal = v.legal
					turn()
				end
			end)
		else
			turn()
		end
	end
end)

Net.Profile.OnClientEvent:Connect(function(p)
	Hud.profile(p)
	Shop.profile(p)
	dress()
	Ladder.profile(p)
	local on = p.coach == "on" or p.coach == "auto" and p.matches < Config.COACH_MATCHES
	if on ~= coaching then
		setCoaching(on)
	end
	newcomer = p.coach == "auto" and p.matches == 0
	Guide.offer(newcomer and mine == nil)
end)
Net.Emote.OnClientEvent:Connect(function(id, s, index, target)
	local view = views[id]
	local v = view and view.view
	if not v or not v.seats[s] then
		return
	end
	local own = view == mine and s == seat
	if view == mine and not own and look.k < 0.5 and not cinematic then
		Hud.plateEmote((s - seat) % 4 + 1, Emotes.icon(index), Emotes.seconds(index))
	end
	local turn = target and target ~= s and TURN[(target - s) % 4 + 1] or 0
	if own then
		-- Your own body would stand between you and the table, so you only see the emoji on your plate.
		Hud.plateEmote(1, Emotes.icon(index), Emotes.seconds(index))
	else
		task.spawn(Emotes.play, view, s, characterOf(view, v, s), index, turn, view.locked)
	end
end)
Net.Toast.OnClientEvent:Connect(function(key, args)
	Hud.toast(L(key, table.unpack(args or {})))
end)

RunService.PreRender:Connect(function()
	local t = workspace:GetServerTimeNow() % 100000
	for _, view in views do
		view:step(t)
	end
	drawPointer()
end)

Hud.buildHall(function(mode)
	Net.QuickPlay:FireServer(mode)
end, Shop.open, Ladder.open, Guide.open)
Hud.buildCoach(function()
	setCoaching(false, true)
	Hud.toast(L("coachHidden"))
end)
Guide.setup({
	start = function()
		Net.QuickPlay:FireServer("classic")
	end,
	seated = function()
		return mine ~= nil
	end,
}, function(on)
	setCoaching(on, true)
end)
Hud.buildTable(
	function()
		Net.Leave:FireServer()
	end,
	Shop.open,
	function()
		Hud.toast(L("sound") .. ": " .. (Audio.toggle() and "on" or "off"))
	end,
	function()
		setLook(not look.on)
	end,
	Guide.open
)
local lastEmote = 0
local function emote(index)
	if not mine or not mine.view or os.clock() - lastEmote < Config.EMOTE_COOLDOWN then
		return
	end
	lastEmote = os.clock()
	Net.Emote:FireServer(index, look.on and look.at > 1 and (seat + look.at - 2) % 4 + 1 or nil)
	Hud.emotesReady(false)
	task.delay(Config.EMOTE_COOLDOWN, Hud.emotesReady, true)
end
do
	local items = {}
	for i, name in Config.EMOTES do
		items[i] = { icon = Emotes.icon(i), name = L("emote_" .. name) }
	end
	Hud.buildEmotes(items, emote)
	Hud.onPlate(function(place)
		setLook(not (look.on and look.at == place), place)
	end)
	local keys = { "One", "Two", "Three", "Four", "Five", "Six" }
	for i in Config.EMOTES do
		bind("Emote" .. i, { Enum.KeyCode[keys[i]] }, function()
			emote(i)
		end)
	end
	bind("Look", { Enum.KeyCode.T, Enum.KeyCode.DPadUp }, function()
		setLook(not look.on)
	end)
end
Hud.setHall(true)
Audio.startMusic()
Net.Ready:FireServer()
seatChanged()
