local SoundService = game:GetService("SoundService")
local Assets = require("./Assets")

local Audio = {}

local folder = Instance.new("Folder")
folder.Name = "GameAudio"
folder.Parent = SoundService

local output = Instance.new("AudioDeviceOutput")
output.Parent = folder

local function bus(volume)
	local fader = Instance.new("AudioFader")
	fader.Volume = volume
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = fader, output
	wire.Parent = fader
	fader.Parent = folder
	return fader
end

local effects = bus(0.9)
local musicBus = bus(0.16)

-- The beast's own bus: more chest, less hiss, and the hall answering back.
local beast = Instance.new("AudioFader")
beast.Volume = 1
beast.Parent = folder
local tone = Instance.new("AudioEqualizer")
tone.LowGain, tone.MidGain, tone.HighGain = 2, 0, -12
tone.Parent = folder
local echo = Instance.new("AudioReverb")
echo.DryLevel, echo.WetLevel, echo.DecayTime = -80, -7, 3.2
echo.Parent = folder
for _, link in { { beast, tone }, { tone, effects }, { tone, echo }, { echo, effects } } do
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = link[1], link[2]
	wire.Parent = link[1]
end
local BEAST = { roar = true, roarDeep = true, roarThunder = true, snarl = true, growl = true }
local muted = false
local pools = {}

local function player(id, target)
	local p = Instance.new("AudioPlayer")
	p.Asset = "rbxassetid://" .. id
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = p, target
	wire.Parent = p
	p.Parent = folder
	return p
end

for name, ids in Assets.sounds do
	pools[name] = {}
	for _, id in ids do
		table.insert(pools[name], player(id, BEAST[name] and beast or effects))
	end
end

-- Pitch varies a little on every play so repeated tiles never sound mechanical.
function Audio.play(name, volume, speed, exact)
	local pool = pools[name]
	if not pool or muted then
		return
	end
	local p = pool[math.random(#pool)]
	if p.IsPlaying then
		for _, other in pool do
			if not other.IsPlaying then
				p = other
				break
			end
		end
	end
	p.Volume = volume or 1
	p.PlaybackSpeed = (speed or 1) * (exact and 1 or 0.94 + math.random() * 0.12)
	p.TimePosition = 0
	p:Play()
end

local track, order = nil, 0
local function nextTrack()
	order = order % #Assets.music + 1
	if track then
		track:Destroy()
	end
	track = player(Assets.music[order], musicBus)
	track.Ended:Once(nextTrack)
	track:Play()
end

function Audio.startMusic()
	order = math.random(#Assets.music)
	nextTrack()
end

-- Lowers the music while something big happens.
function Audio.duck(seconds)
	musicBus.Volume = 0.05
	task.delay(seconds, function()
		musicBus.Volume = muted and 0 or 0.16
	end)
end

function Audio.toggle()
	muted = not muted
	effects.Volume = muted and 0 or 0.9
	musicBus.Volume = muted and 0 or 0.16
	return not muted
end

return Audio
