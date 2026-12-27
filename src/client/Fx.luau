-- Particles, shockwaves, screen kicks. Everything is pooled by lifetime and cleans up after itself.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Assets = require("./Assets")
local MeshLibrary = require("./MeshLibrary")
local Ui = require("./Ui")

local Fx = {}

local folder = Instance.new("Folder")
folder.Name = "Fx"
folder.Parent = workspace

local FALLBACK = {
	glow = "rbxasset://textures/particles/sparkles_main.dds",
	burst = "rbxasset://textures/particles/sparkles_main.dds",
	petal = "rbxasset://textures/particles/sparkles_main.dds",
	streak = "rbxasset://textures/particles/sparkles_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	fire = "rbxasset://textures/particles/fire_main.dds",
}

local function texture(name)
	local id = Assets.textures[name]
	return id and id ~= "" and id or FALLBACK[name] or FALLBACK.glow
end

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "Moment"
grade.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Size = 0
blur.Parent = Lighting

local depth = Instance.new("DepthOfFieldEffect")
depth.Enabled, depth.NearIntensity, depth.FarIntensity, depth.InFocusRadius = false, 0.15, 0.5, 3
depth.Parent = Lighting

-- Sharp at `distance`, soft behind it. nil turns it off.
function Fx.focus(distance)
	depth.Enabled = distance ~= nil
	depth.FocusDistance = distance or 0
end

-- Shake follows trauma squared and always settles.
local trauma = 0
local kick = 0
Fx.zoom = 0 -- degrees to take off the field of view
Fx.offset = CFrame.new()
RunService:BindToRenderStep("FxShake", Enum.RenderPriority.Camera.Value - 1, function(dt)
	trauma = math.max(0, trauma - dt * 1.5)
	kick *= math.exp(-dt * 7)
	Fx.zoom = kick
	local k = GuiService.ReducedMotionEnabled and 0 or trauma * trauma
	local t = os.clock() * 24
	Fx.offset = CFrame.new(math.noise(t, 1) * k * 0.5, math.noise(t, 2) * k * 0.5, 0)
		* CFrame.Angles(0, 0, math.noise(t, 3) * k * 0.05)
end)

function Fx.shake(amount)
	trauma = math.min(1, trauma + amount)
end

-- The lens jumps in on a hit and eases back.
function Fx.punch(degrees)
	if not GuiService.ReducedMotionEnabled then
		kick = math.min(kick + degrees, 20)
	end
end

function Fx.flash(color, strength, seconds)
	if GuiService.ReducedMotionEnabled then
		strength *= 0.35
	end
	grade.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.5)
	grade.Brightness = strength
	Ui.tween(grade, seconds or 0.35, { Brightness = 0, TintColor = Color3.new(1, 1, 1) })
end

function Fx.mood(on, tint)
	Ui.tween(grade, 0.6, {
		Saturation = on and 0.12 or 0,
		Contrast = on and 0.12 or 0,
		TintColor = on and Color3.new(1, 1, 1):Lerp(tint or Color3.new(1, 1, 1), 0.18) or Color3.new(1, 1, 1),
	})
end

function Fx.blur(size, seconds)
	Ui.tween(blur, seconds or 0.3, { Size = size })
end

local function anchor(cf, seconds)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = cf
	p.Parent = folder
	task.delay(seconds, p.Destroy, p)
	return p
end

function Fx.emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.LightInfluence = 0
	e.Texture = texture(props.tex or "glow")
	for k, v in props do
		if k ~= "tex" then
			e[k] = v
		end
	end
	if props.tex == "smoke" and Assets.textures.smoke ~= "" then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = parent
	return e
end

local function seq(...)
	local points = {}
	local args = { ... }
	for i = 1, #args, 2 do
		table.insert(points, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(points)
end
Fx.seq = seq

function Fx.sparks(cf, colors, count, power)
	power = power or 1
	local p = anchor(cf, 2.5)
	Fx.emitter(p, {
		Color = ColorSequence.new(colors[1], colors[2] or colors[1]),
		Size = seq(0, 0.16 * power, 1, 0),
		Lifetime = NumberRange.new(0.3, 0.9),
		Speed = NumberRange.new(4 * power, 11 * power),
		SpreadAngle = Vector2.new(70, 70),
		Acceleration = Vector3.new(0, -16, 0),
		Drag = 2,
		Brightness = 3,
		LightEmission = 1,
		EmissionDirection = Enum.NormalId.Top,
	}):Emit(count)
end

-- Breath, burst or plume of fire. Returns the emitters so they can be aimed and switched.
function Fx.fire(parent, scale, spread, speed)
	local flame = Fx.emitter(parent, {
		tex = "fire",
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 190)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 176, 52)),
			ColorSequenceKeypoint.new(0.65, Color3.fromRGB(240, 74, 14)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 12, 6)),
		}),
		Size = seq(0, 0.7 * scale, 0.35, 2.1 * scale, 1, 3.6 * scale),
		Transparency = seq(0, 0.25, 0.1, 0.1, 0.6, 0.35, 1, 1),
		Lifetime = NumberRange.new(0.4, 0.75),
		Speed = NumberRange.new(speed * 0.75, speed),
		SpreadAngle = Vector2.new(spread, spread),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-220, 220),
		Drag = 1.2,
		Brightness = 4,
		LightEmission = 0.85,
		Rate = 130,
	})
	local smoke = Fx.emitter(parent, {
		tex = "smoke",
		Color = ColorSequence.new(Color3.fromRGB(52, 40, 38)),
		Size = seq(0, 1 * scale, 1, 5 * scale),
		Transparency = seq(0, 1, 0.3, 0.72, 1, 1),
		Lifetime = NumberRange.new(0.8, 1.5),
		Speed = NumberRange.new(speed * 0.4, speed * 0.7),
		SpreadAngle = Vector2.new(spread * 1.4, spread * 1.4),
		Acceleration = Vector3.new(0, 5, 0),
		Rotation = NumberRange.new(0, 360),
		Drag = 1.5,
		Rate = 26,
	})
	local ember = Fx.emitter(parent, {
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 70, 20)),
		Size = seq(0, 0.16 * scale, 1, 0),
		Lifetime = NumberRange.new(0.6, 1.5),
		Speed = NumberRange.new(speed * 0.5, speed * 1.2),
		SpreadAngle = Vector2.new(spread * 2, spread * 2),
		Acceleration = Vector3.new(0, 2, 0),
		Drag = 1.5,
		Brightness = 5,
		LightEmission = 1,
		Rate = 70,
	})
	return { flame, smoke, ember }
end

-- Turns the hall down so that fire is the light. `on` false brings it back.
local exposure
function Fx.dark(on, amount)
	exposure = exposure or Lighting.ExposureCompensation
	Ui.tween(Lighting, on and 0.7 or 0.5, { ExposureCompensation = exposure - (on and (amount or 1.1) or 0) })
end

-- A ribbon of light behind something that moves fast.
function Fx.trail(part, color, width, seconds)
	local ends = {}
	for i = 1, 2 do
		ends[i] = Instance.new("Attachment")
		ends[i].Position = Vector3.new(0, (i * 2 - 3) * width / 2, 0)
		ends[i].Parent = part
	end
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = ends[1], ends[2]
	t.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(color, 0.35), color)
	t.Transparency = seq(0, 0.25, 0.4, 0.6, 1, 1)
	t.WidthScale = seq(0, 1, 1, 0.1)
	t.Lifetime = seconds
	t.LightEmission, t.LightInfluence, t.Brightness = 1, 0, 2
	t.FaceCamera = true
	t.MinLength = 0.02
	t.Parent = part
	return function()
		t:Destroy()
		ends[1]:Destroy()
		ends[2]:Destroy()
	end
end

-- A spotlight from above. Returns the function that switches it off.
function Fx.spot(cf, color, brightness, angle)
	local p = anchor(cf, 40)
	local l = Instance.new("SpotLight")
	l.Face, l.Angle, l.Range, l.Color, l.Shadows = Enum.NormalId.Bottom, angle, 26, color, true
	l.Brightness = 0
	l.Parent = p
	Ui.tween(l, 0.5, { Brightness = brightness })
	return function()
		Ui.tween(l, 0.5, { Brightness = 0 })
		task.delay(0.6, p.Destroy, p)
	end
end

function Fx.anchor(cf, seconds)
	return anchor(cf, seconds)
end

function Fx.dust(cf, count, scale)
	local p = anchor(cf, 2)
	Fx.emitter(p, {
		tex = "smoke",
		Color = ColorSequence.new(Color3.fromRGB(226, 206, 184)),
		Size = seq(0, 0.25 * (scale or 1), 1, 1.3 * (scale or 1)),
		Transparency = seq(0, 0.72, 1, 1),
		Lifetime = NumberRange.new(0.35, 0.8),
		Speed = NumberRange.new(1.5, 4),
		SpreadAngle = Vector2.new(180, 8),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-60, 60),
		Drag = 4,
		LightInfluence = 1,
	}):Emit(count)
end

-- An expanding ring lying on the table, drawn with a stroke so it stays crisp at any size.
function Fx.ring(cf, color, studs, seconds, thickness)
	local p = anchor(cf, seconds + 0.1)
	p.Size = Vector3.new(studs, 0.05, studs)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 3
	gui.Parent = p
	local f = Ui.new("Frame", {
		Parent = gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.08, 0.08),
		BackgroundTransparency = 1,
	}, { Ui.corner(UDim.new(0.5, 0)) })
	local s = Ui.stroke(color, thickness or 26)
	s.Parent = f
	Ui.tween(f, seconds, { Size = UDim2.fromScale(0.94, 0.94) }, Enum.EasingStyle.Quint)
	Ui.tween(s, seconds, { Thickness = 0.5, Transparency = 0.6 }, Enum.EasingStyle.Quad)
end

function Fx.light(cf, color, brightness, range, seconds)
	local p = anchor(cf, seconds + 0.1)
	local l = Instance.new("PointLight")
	l.Color, l.Brightness, l.Range, l.Shadows = color, brightness, range, false
	l.Parent = p
	Ui.tween(l, seconds, { Brightness = 0 })
end

-- Column of light rising from the table.
function Fx.pillar(cf, color, height, seconds)
	local p = anchor(cf * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), seconds + 0.1)
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.35
	p.Size = Vector3.new(height, 0.05, 0.05)
	Ui.tween(p, seconds * 0.22, { Size = Vector3.new(height, 1.5, 1.5) }, Enum.EasingStyle.Back)
	task.delay(seconds * 0.3, function()
		Ui.tween(p, seconds * 0.65, { Size = Vector3.new(height, 0.02, 0.02), Transparency = 1 })
	end)
end

-- Tumbling meshes: petals, coins, ice. Simulated here because there are few of them and they must land well.
local flying = {}
local function throw(name, cf, color, count, opts)
	for _ = 1, count do
		local part, offset = MeshLibrary.get(name, opts.scale * (0.7 + math.random() * 0.6))
		if part then
			part.Color = color[math.random(#color)]
			part.Material = opts.material or Enum.Material.SmoothPlastic
			part.Reflectance = opts.reflectance or 0
			part.Transparency = opts.transparency or 0
			part.CastShadow = false
			part.Parent = folder
			local a = math.random() * math.pi * 2
			local r = opts.spread * math.sqrt(math.random())
			table.insert(flying, {
				part = part,
				offset = offset,
				pos = (cf * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)).Position,
				vel = Vector3.new(
					math.cos(a) * opts.out,
					opts.up * (0.6 + math.random() * 0.6),
					math.sin(a) * opts.out
				) * (0.5 + math.random() * 0.8),
				spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * opts.spin,
				rot = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
				gravity = opts.gravity,
				drag = opts.drag,
				sway = opts.sway or 0,
				seed = math.random() * 100,
				floor = opts.floor,
				life = opts.life * (0.75 + math.random() * 0.5),
				age = 0,
			})
		end
	end
end

RunService.PreRender:Connect(function(dt)
	for i = #flying, 1, -1 do
		local f = flying[i]
		f.age += dt
		if f.age > f.life then
			f.part:Destroy()
			table.remove(flying, i)
		else
			f.vel = (
				f.vel
				+ Vector3.new(
						math.noise(f.seed, f.age) * f.sway,
						-f.gravity,
						math.noise(f.age, f.seed) * f.sway
					)
					* dt
			) * math.exp(-f.drag * dt)
			f.pos += f.vel * dt
			if f.floor and f.pos.Y < f.floor and f.vel.Y < 0 then
				f.pos = Vector3.new(f.pos.X, f.floor, f.pos.Z)
				f.vel = Vector3.new(f.vel.X * 0.5, -f.vel.Y * 0.35, f.vel.Z * 0.5)
				f.spin *= 0.4
			end
			f.rot *= CFrame.Angles(f.spin.X * dt, f.spin.Y * dt, f.spin.Z * dt)
			f.part.CFrame = CFrame.new(f.pos) * f.rot * f.offset
			local fade = (f.age / f.life - 0.75) / 0.25
			if fade > 0 then
				f.part.Transparency = math.max(f.part.Transparency, fade)
			end
		end
	end
end)

-- The signature effect of each tile set. `size` 1 is a normal hand, 2 a yakuman.
function Fx.reveal(set, cf, size)
	local floor = cf.Position.Y
	local a, b = set.fx[1], set.fx[2]
	Fx.sparks(cf, set.fx, math.floor(40 * size), 1 + 0.3 * size)
	if set.reveal == "petals" then
		throw("petal", cf * CFrame.new(0, 7, 0), { a, b, a:Lerp(b, 0.5) }, math.floor(60 * size), {
			scale = 0.34,
			spread = 7,
			out = 1.5,
			up = 1,
			gravity = 2.4,
			drag = 1.2,
			sway = 9,
			spin = 7,
			life = 5,
		})
		throw("petal", cf, { a, b }, math.floor(26 * size), {
			scale = 0.3,
			spread = 2.6,
			out = 4,
			up = 9,
			gravity = 7,
			drag = 1.6,
			sway = 8,
			spin = 12,
			life = 3.5,
		})
	elseif set.reveal == "coins" then
		throw("coin", cf, { a, b }, math.floor(46 * size), {
			scale = 0.42,
			spread = 2.6,
			out = 4,
			up = 15,
			gravity = 34,
			drag = 0.2,
			spin = 22,
			life = 2.6,
			material = Enum.Material.Metal,
			reflectance = 0.25,
			floor = floor,
		})
		require("./Audio").play("coin", 0.7)
	elseif set.reveal == "shards" then
		throw("shard", cf, { a, b }, math.floor(50 * size), {
			scale = 0.6,
			spread = 3,
			out = 7,
			up = 11,
			gravity = 26,
			drag = 0.5,
			spin = 14,
			life = 2.2,
			material = Enum.Material.Glass,
			transparency = 0.2,
			floor = floor,
		})
	elseif set.reveal == "fire" then
		local p = anchor(cf, 3)
		p.Size = Vector3.new(6, 0.2, 1)
		local e = Fx.emitter(p, {
			tex = "fire",
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, b),
				ColorSequenceKeypoint.new(0.4, a),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 10, 10)),
			}),
			Size = seq(0, 0.6, 0.3, 1.6, 1, 0),
			Transparency = seq(0, 0.2, 1, 1),
			Lifetime = NumberRange.new(0.5, 1.1),
			Speed = NumberRange.new(4, 9),
			SpreadAngle = Vector2.new(14, 14),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-90, 90),
			Rate = 90 * size,
			LightEmission = 1,
			Brightness = 2,
		})
		e.Enabled = true
		e:Emit(30)
		task.delay(0.9, function()
			e.Enabled = false
		end)
	end
end

function Fx.confetti(cf, colors, count)
	throw(
		"petal",
		cf,
		colors,
		count,
		{ scale = 0.42, spread = 9, out = 2, up = 2, gravity = 3.4, drag = 1, sway = 8, spin = 10, life = 6 }
	)
end

Fx.folder = folder
Fx.anchor = anchor
return Fx
