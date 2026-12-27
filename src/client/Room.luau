-- Dresses the hall in painted textures. The server builds it from plain parts; this only runs on clients,
-- and a part keeps its built-in material until its texture is ready.
local Materials = require("./Materials")

local Room = {}

local rgb = Color3.fromRGB
local GOLD = rgb(232, 184, 98)
local Face = Enum.NormalId

-- { painting, studs per repeat, brightness of the part colour used as tint }
local FINISH = {
	parquet = { "parquet", 12, 1 },
	carpet = { "carpet", 5, 1 },
	coffer = { "panel", 13, 0.75 },
	silk = { "silk", 6, 1.35 },
	panel = { "panel", 5, 1.15 },
	leather = { "leather", 1.7, 0.8 },
	paper = { "paper", 5, 0.95 },
	wood = { "wood", 6, 1.05 },
	marble = { "marble", 11, 1 },
}
local OF_MATERIAL = {
	[Enum.Material.WoodPlanks] = "parquet",
	[Enum.Material.Wood] = "wood",
	[Enum.Material.Leather] = "leather",
	[Enum.Material.Marble] = "marble",
	[Enum.Material.Plaster] = "silk",
}
local MARBLE, VEIN = rgb(74, 58, 60), rgb(206, 164, 96)

-- Width and height of each face as a Texture sees it
local function faces(size)
	return {
		[Face.Top] = { size.X, size.Z },
		[Face.Bottom] = { size.X, size.Z },
		[Face.Front] = { size.X, size.Y },
		[Face.Back] = { size.X, size.Y },
		[Face.Left] = { size.Z, size.Y },
		[Face.Right] = { size.Z, size.Y },
	}
end

local function put(part, face, kind, studs, tint, order, c1, c3)
	Materials.tiled(kind, function(texture)
		if not part.Parent then
			return
		end
		local t = texture:Clone()
		t.Face = face
		t.StudsPerTileU, t.StudsPerTileV = studs, studs
		t.Color3 = tint
		t.ZIndex = order
		t.Parent = part
	end, c1, c3)
end

local function brighten(c, k)
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

local function dress(part)
	if not part:IsA("Part") or part.Shape ~= Enum.PartType.Block or part.Transparency > 0.5 then
		return
	end
	local name = part:GetAttribute("Finish") or OF_MATERIAL[part.Material]
	local finish = FINISH[name]
	if not finish then
		return
	end
	local only = part:GetAttribute("Faces")
	for face, wh in faces(part.Size) do
		local w, h = wh[1], wh[2]
		-- Slivers and undersides nobody sees are not worth a texture.
		if math.min(w, h) >= 0.3 and w * h >= 1 and (not only or string.find(only, face.Name)) then
			local kind = finish[1]
			if kind == "wood" and h > w then
				kind = "post"
			end
			local marble = kind == "marble"
			put(
				part,
				face,
				kind,
				finish[2],
				marble and Color3.new(1, 1, 1) or brighten(part.Color, finish[3]),
				1,
				marble and MARBLE or nil,
				marble and VEIN or nil
			)
			local trim = part:GetAttribute("Trim") -- gold line work on top, as "painting studs"
			if trim then
				local over, studs = string.match(trim, "(%a+) ([%d.]+)")
				put(part, face, over, tonumber(studs), part:GetAttribute("TrimColor") or GOLD, 2)
			end
		end
	end
end

function Room.dress(hall)
	local parts = hall:GetDescendants()
	-- Big surfaces first, so the hall is transformed in the first seconds.
	local function area(p)
		return p:IsA("BasePart") and p.Size.X * p.Size.Y + p.Size.Y * p.Size.Z + p.Size.X * p.Size.Z or 0
	end
	table.sort(parts, function(a, b)
		return area(a) > area(b)
	end)
	for i, p in parts do
		dress(p)
		if i % 60 == 0 then
			task.wait()
		end
	end
end

return Room
