-- The dragon's aura: fire along its back, embers and smoke in its wake, and a body that glows and dims like coal.
local UserInputService = game:GetService("UserInputService")
local Fx = require("./Fx")

local Blaze = {}
Blaze.__index = Blaze

local EMBER, FLAME = Color3.fromRGB(255, 84, 20), Color3.fromRGB(255, 150, 58)
local FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 226, 140)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 142, 36)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(226, 52, 10)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 12, 6)),
})
local SPARK = ColorSequence.new(Color3.fromRGB(255, 206, 110), Color3.fromRGB(255, 62, 14))

-- Phones draw fewer and thinner flames.
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- opts: every (bones between flames), rate (flames per second each), glow (light of the skin), light (reach in studs,
-- nil for none), mane (thick fire on the neck), smoke, outline. Sizes follow the dragon's width.
function Blaze.new(dragon, opts)
	local w = dragon.width
	local self = setmetatable({
		heat = 1, -- 0 smoulders, 1 burns, 2 roars
		now = 1,
		time = 0,
		glow = opts.glow,
		skin = dragon.part:FindFirstChildOfClass("SurfaceAppearance"),
		fires = {}, -- { emitter, rate }
		lights = {},
	}, Blaze)

	local function burn(bone, rate, props)
		table.insert(self.fires, { Fx.emitter(bone, props), PHONE and rate * 0.6 or rate })
	end
	local every = PHONE and opts.every * 2 or opts.every
	local count = 0
	-- Closer together along the neck, where the bones lie far apart and the camera is near.
	local places = {}
	for i = 2, #dragon.bones, every do
		table.insert(places, i)
		if opts.mane and i <= 10 then
			for k = 1, 2 do
				table.insert(places, i + every * k / 3)
			end
		end
	end
	for _, place in places do
		count += 1
		local i = math.floor(place)
		local k = (i - 1) / (#dragon.bones - 1)
		local size = w * (1 - 0.45 * k)
		-- On the crest of the back, left and right in turn; from the spine the body itself would hide it. The neck,
		-- which faces the players when it rears up, burns widest.
		local neck = opts.mane and math.clamp((14 - i) / 4, 0, 1) or 0
		local crest = Instance.new("Attachment")
		crest.Position = Vector3.new((count % 2 * 2 - 1) * 0.034 * w, w * (i <= 4 and 0.075 or 0.03), 0)
		-- Between two bones: that much of the way to the next, which lies behind (+Z).
		crest.Position += Vector3.new(0, 0, (place - i) * dragon:gap(i))
		crest.Parent = dragon.bones[i]
		burn(crest, opts.rate * (1 - 0.25 * neck), {
			tex = "fire",
			Color = FIRE,
			Size = Fx.seq(
				0,
				0.035 * size,
				0.25,
				(0.105 + 0.03 * neck) * size,
				0.7,
				(0.07 + 0.03 * neck) * size,
				1,
				0.01 * size
			),
			Transparency = Fx.seq(0, 0.6, 0.15, 0.15, 0.6, 0.45, 1, 1),
			Lifetime = NumberRange.new(0.45 + 0.15 * neck, 0.9 + 0.3 * neck),
			Speed = NumberRange.new(0.05 * w, 0.13 * w),
			SpreadAngle = Vector2.new(24 + 36 * neck, 24 + 36 * neck),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, (0.16 + 0.2 * neck) * w, 0),
			Drag = 1,
			Rotation = NumberRange.new(-35, 35),
			RotSpeed = NumberRange.new(-60, 60),
			Brightness = 3,
			LightEmission = 0.9,
		})
		if count % 2 == 1 then
			burn(crest, opts.rate * 0.45, {
				Color = SPARK,
				Size = Fx.seq(0, 0.0045 * w, 0.5, 0.0035 * w, 1, 0),
				Lifetime = NumberRange.new(0.9, 2.2),
				Speed = NumberRange.new(0.03 * w, 0.16 * w),
				SpreadAngle = Vector2.new(80, 80),
				EmissionDirection = Enum.NormalId.Top,
				Acceleration = Vector3.new(0, 0.06 * w, 0),
				Drag = 0.8,
				Brightness = 6,
				LightEmission = 1,
			})
		end
		if opts.smoke and count % 4 == 2 then
			burn(crest, 5, {
				tex = "smoke",
				Color = ColorSequence.new(Color3.fromRGB(92, 44, 30), Color3.fromRGB(34, 26, 26)),
				Size = Fx.seq(0, 0.04 * size, 1, 0.17 * size),
				Transparency = Fx.seq(0, 1, 0.3, 0.8, 1, 1),
				Lifetime = NumberRange.new(1, 1.9),
				Speed = NumberRange.new(0.03 * w, 0.07 * w),
				SpreadAngle = Vector2.new(30, 30),
				EmissionDirection = Enum.NormalId.Top,
				Acceleration = Vector3.new(0, 0.07 * w, 0),
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-30, 30),
			})
		end
		if opts.light and count % 3 == 1 then
			local l = Instance.new("PointLight")
			l.Color, l.Range = k < 0.4 and FLAME or EMBER, opts.light
			l.Parent = crest
			table.insert(self.lights, { l, count })
		end
	end
	if opts.outline then
		local edge = Instance.new("Highlight")
		edge.FillColor, edge.OutlineColor = EMBER, FLAME
		edge.DepthMode = Enum.HighlightDepthMode.Occluded
		edge.Adornee = dragon.part
		edge.Parent = dragon.part
		self.edge = edge
	end
	self:step(0)
	for _, fire in self.fires do
		fire[1].Enabled = true
	end
	return self
end

-- Each frame. The glow breathes slowly and flickers a little, and follows `heat` with some weight.
function Blaze:step(dt)
	self.time += dt
	local t = self.time
	self.now += (self.heat - self.now) * (1 - math.exp(-dt * (self.heat > self.now and 9 or 3)))
	local heat = self.now
	local breath = 1 + 0.22 * math.sin(t * 2.4) + 0.12 * math.noise(t * 5, 0.5)
	if self.skin then
		self.skin.EmissiveStrength = self.glow * (0.35 + 0.65 * heat) * breath
	end
	for _, light in self.lights do
		light[1].Brightness = (0.4 + 1.5 * heat) * (breath + 0.35 * math.noise(t * 6, light[2]))
	end
	for _, fire in self.fires do
		local rate = fire[2] * (0.25 + 0.75 * heat)
		if math.abs(fire[1].Rate - rate) > fire[2] * 0.08 then
			fire[1].Rate = rate
		end
	end
	if self.edge then
		self.edge.OutlineTransparency = math.clamp(0.95 - 0.35 * heat * breath, 0.2, 1)
		self.edge.FillTransparency = math.clamp(1 - 0.05 * heat * breath, 0.85, 1)
	end
end

return Blaze
