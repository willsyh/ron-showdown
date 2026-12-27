-- Emotes at the table: the avatar acts it out in its chair, with the face of it in a bubble overhead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Performer = require("./Performer")
local Audio = require("./Audio")
local Fx = require("./Fx")
local Ui = require("./Ui")

local U = Config.UNIT
local Emotes = {}
local rad, sin, pi = math.rad, math.sin, math.pi

local function ease(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function hand(x, y, z, pitch, yaw, roll)
	return CFrame.new(x * U, y * U, z * U) * CFrame.Angles(rad(pitch), rad(yaw or 0), rad(roll or 0))
end

-- Each act gives, at time t: right hand, left hand (nil keeps it at rest), lean back, head pitch (up), head
-- turn, head tilt, all in degrees. `f` is where the face is, in tile widths in front of the seat.
-- hits: when a hand lands, for the sound.
local ACTS = {
	wave = {
		seconds = 2.3,
		hits = {},
		at = function(t, f)
			local s = sin(t * 13)
			return hand(3.4 + s * 0.9, f.Y + 1.3, f.Z - 1.4, 78, 0, -s * 24), nil, 3, 6, -5, 6 + s * 3
		end,
	},
	clap = {
		seconds = 2.4,
		hits = { 0.35, 0.65, 0.95, 1.25, 1.55, 1.85 },
		at = function(t, f)
			local gap = 0.32 + 1.5 * math.abs(sin((t - 0.35) / 0.3 * pi))
			local y, z = f.Y - 1.9, f.Z - 3.4
			return hand(gap, y, z, 52, 12), hand(-gap, y, z, 52, -12), 2, 5, 0, sin(t * 10) * 3
		end,
	},
	laugh = {
		seconds = 2.6,
		hits = { 0.6, 1.0, 1.4, 1.8 },
		at = function(t, f)
			local shake = sin(t * 26)
			local slap = math.abs(sin((t - 0.6) / 0.4 * pi))
			return hand(3.6, 0.55 + slap * 1.9, 12.9, -10 + slap * 25, 8),
				hand(-0.9, f.Y - 3.1, f.Z - 1.9, 10, -60),
				-4 + shake * 1.6 - slap * 5,
				10 + shake * 5,
				sin(t * 5) * 8,
				sin(t * 7) * 6
		end,
	},
	shock = {
		seconds = 2.3,
		hits = {},
		at = function(t, f)
			local shiver = sin(t * 40) * 0.05
			return hand(1.75 + shiver, f.Y - 0.1, f.Z - 0.8, 84, 0, 10),
				hand(-1.75 + shiver, f.Y - 0.1, f.Z - 0.8, 84, 0, -10),
				9,
				4,
				sin(t * 9) * 9,
				0
		end,
	},
	think = {
		seconds = 2.8,
		hits = {},
		at = function(t, f)
			local tap = sin(t * 8) * 0.1
			return hand(0.45, f.Y - 1.6 + tap, f.Z - 1.5, 62, 14),
				hand(1.3, f.Y - 3.4, f.Z - 2.6, 0, -70),
				4,
				9 + sin(t * 2) * 3,
				14,
				11
		end,
	},
	taunt = {
		seconds = 2.4,
		hits = {},
		at = function(t, f)
			-- "Come on, then": the hand reaches out palm up and beckons.
			local beckon = math.max(0, sin(t * 9))
			return hand(1.9, f.Y - 1.6 + beckon * 0.5, f.Z - 4.6 + beckon * 0.7, 8 + beckon * 66, 0, 180),
				hand(-4.0, 1.0, 13.2, -15, -20),
				-7,
				4 + beckon * 8,
				0,
				-9
		end,
	},
}
local ICONS = { wave = "👋", clap = "👏", laugh = "😂", shock = "😱", think = "🤔", taunt = "😏" }

function Emotes.icon(index)
	return ICONS[Config.EMOTES[index]]
end

function Emotes.seconds(index)
	return ACTS[Config.EMOTES[index]].seconds
end

-- The bubble over a head: pops in, sways, goes.
local function bubble(head, icon, seconds)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Emote"
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(84, 84)
	gui.StudsOffsetWorldSpace = Vector3.new(0, head.Size.Y / 2 + 0.9, 0)
	gui.StudsOffset = Vector3.new(0, 0, 1.2) -- towards the camera, clear of the hair
	gui.LightInfluence = 0
	gui.Adornee = head
	local back = Ui.new("Frame", {
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.fromOffset(66, 62),
		BackgroundColor3 = Ui.color.panel,
	}, { Ui.corner(20), Ui.stroke(Ui.color.gold, 2) })
	Ui.new("Frame", {
		Parent = back,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.fromOffset(14, 14),
		Rotation = 45,
		BackgroundColor3 = Ui.color.panel,
		BorderSizePixel = 0,
	})
	Ui.new("TextLabel", {
		Parent = back,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Ui.bold,
		TextSize = 42,
		Text = icon,
		ZIndex = 2,
	})
	local scale = Ui.new("UIScale", { Parent = back, Scale = 0 })
	gui.Parent = Players.LocalPlayer.PlayerGui
	Ui.tween(scale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(seconds - 0.2, function()
		Ui.tween(scale, 0.2, { Scale = 0 })
		task.delay(0.25, gui.Destroy, gui)
	end)
end

local running = {} -- [table id * 10 + seat] = token

-- Ends every act at a table, before a win takes over its avatars.
function Emotes.stop(view)
	for s = 1, 4 do
		running[view.id * 10 + s] = nil
	end
end

-- turn: how far the target sits to the side, in degrees. still: only the bubble, no acting.
function Emotes.play(view, seat, character, index, turn, still)
	local act = ACTS[Config.EMOTES[index]]
	local head = character and character:FindFirstChild("Head")
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not act or not head or not rootPart then
		return
	end
	local key, token = view.id * 10 + seat, {}
	if running[key] then
		return
	end
	local performer = not still and Performer.new(character, Fx.folder) or nil
	bubble(performer and performer.model.Head or head, Emotes.icon(index), act.seconds)
	if not performer then
		return
	end
	running[key] = token
	local seatCF = view:seatCF(seat)
	local root = rootPart.CFrame
	local face = seatCF:PointToObjectSpace(head.Position) / U
	-- Hands on the edge of the table, where they come from and go back to
	local restR, restL = hand(3.6, 0.9, 13.6, -20, 8), hand(-3.6, 0.9, 13.6, -20, -8)
	local t, hit = 0, 1
	while t < act.seconds and running[key] == token and character.Parent do
		t += RunService.PreRender:Wait()
		local w = ease(t / 0.28) * ease((act.seconds - t) / 0.35)
		local right, left, lean, up, side, tilt = act.at(t, face)
		performer:pose(
			root * CFrame.Angles(rad(lean * w), 0, 0),
			CFrame.Angles(0, rad(turn * 0.3 * w), 0),
			CFrame.Angles(0, rad((turn * 0.6 + side) * w), 0)
				* CFrame.Angles(rad(up * w), 0, 0)
				* CFrame.Angles(0, 0, rad(tilt * w)),
			seatCF * restR:Lerp(right, w),
			seatCF * (left and restL:Lerp(left, w) or restL),
			true
		)
		while act.hits[hit] and t >= act.hits[hit] do
			Audio.play("smack", 0.4, Config.EMOTES[index] == "clap" and 0.7 or 0.55, true)
			hit += 1
		end
	end
	performer:destroy()
	if running[key] == token then
		running[key] = nil
	end
end

return Emotes
