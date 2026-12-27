-- Hands out copies of the Blender meshes. Returns nil for a mesh that could not be built, so callers
-- can fall back to plain parts (runtime meshes need "Allow Mesh / Image APIs" on a published game).
local AssetService = game:GetService("AssetService")
local Assets = require("./Assets")
local Baked = script.Parent.Baked.Meshes

local MeshLibrary = {}

local templates = {} -- [name] = { part, offset, size } in tile widths
local loaded = false

local function numbers(text)
	local out = {}
	for n in string.gmatch(text, "%S+") do
		table.insert(out, tonumber(n))
	end
	return out
end

-- Texture coordinates in tile widths, chosen per triangle. "ring" follows a square frame around.
local PROJECTION = { table_rim = "ring", table_trim = "ring" }

local function uvOf(mode, p, normal, side)
	if mode == "ring" then
		local along = side and p.Z or p.X
		return Vector2.new(along / 9, (math.max(math.abs(p.X), math.abs(p.Z)) - p.Y) / 4.5)
	end
	local x, y, z = math.abs(normal.X), math.abs(normal.Y), math.abs(normal.Z)
	if y >= x and y >= z then
		return Vector2.new(p.X, p.Z) / 1.5
	elseif z >= x then
		return Vector2.new(p.X, -p.Y) / 1.5
	end
	return Vector2.new(p.Z, -p.Y) / 1.5
end

local function build(module)
	local data = require(module)
	local v, n, f = numbers(data.v), numbers(data.n), numbers(data.f)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for i = 1, #v, 3 do
		local p = Vector3.new(v[i], v[i + 1], v[i + 2]) / 1000
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local content
	local uploaded = Assets.meshes[module.Name]
	if uploaded then
		content = Content.fromUri(uploaded)
	else
		local mode = PROJECTION[module.Name]
		local mesh = AssetService:CreateEditableMesh()
		-- A runtime mesh is drawn around its own origin, so centre it or the part's offset counts twice.
		local centre = (lo + hi) / 2
		local verts, normals = {}, {}
		for i = 1, #v, 3 do
			table.insert(verts, mesh:AddVertex(Vector3.new(v[i], v[i + 1], v[i + 2]) / 1000 - centre))
			table.insert(normals, mesh:AddNormal(Vector3.new(n[i], n[i + 1], n[i + 2]).Unit))
		end
		for i = 1, #f, 3 do
			local a, b, c = f[i], f[i + 1], f[i + 2]
			local face = mesh:AddTriangle(verts[a], verts[b], verts[c])
			mesh:SetFaceNormals(face, { normals[a], normals[b], normals[c] })
			local pa, pb, pc =
				mesh:GetPosition(verts[a]), mesh:GetPosition(verts[b]), mesh:GetPosition(verts[c])
			local normal = (pb - pa):Cross(pc - pa)
			local mid = (pa + pb + pc) / 3
			local side = math.abs(mid.X) > math.abs(mid.Z)
			mesh:SetFaceUVs(face, {
				mesh:AddUV(uvOf(mode, pa, normal, side)),
				mesh:AddUV(uvOf(mode, pb, normal, side)),
				mesh:AddUV(uvOf(mode, pc, normal, side)),
			})
		end
		-- Editable meshes have a small memory budget on clients; a frozen copy hardly counts.
		local _
		_, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		mesh:Destroy()
	end
	local part = AssetService:CreateMeshPartAsync(content, {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	templates[module.Name] = { part = part, offset = (lo + hi) / 2, size = hi - lo }
end

-- A flat sheet for the playing surface, one unit square, with a single texture across it.
local function buildSheet()
	local mesh = AssetService:CreateEditableMesh()
	-- An underside keeps the part's height honest; a truly flat mesh is scaled unpredictably.
	for _, y in { 0.02, -0.02 } do
		local v, uv = {}, {}
		for i, c in { { -0.5, -0.5 }, { -0.5, 0.5 }, { 0.5, 0.5 }, { 0.5, -0.5 } } do
			v[i] = mesh:AddVertex(Vector3.new(c[1], y, c[2]))
			uv[i] = mesh:AddUV(Vector2.new(c[1] + 0.5, c[2] + 0.5))
		end
		local normal = mesh:AddNormal(Vector3.new(0, math.sign(y), 0))
		for _, t in y > 0 and { { 1, 2, 3 }, { 1, 3, 4 } } or { { 3, 2, 1 }, { 4, 3, 1 } } do
			local face = mesh:AddTriangle(v[t[1]], v[t[2]], v[t[3]])
			mesh:SetFaceNormals(face, { normal, normal, normal })
			mesh:SetFaceUVs(face, { uv[t[1]], uv[t[2]], uv[t[3]] })
		end
	end
	local _, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	templates.sheet = { part = part, offset = Vector3.zero, size = Vector3.new(1, 0.04, 1) }
end

-- One at a time: the editing budget only fits a few meshes at once. Tiles and tables come first.
local FIRST = { tile_body = 1, tile_back = 2, table_rim = 3, table_trim = 4, table_leg = 5 }

function MeshLibrary.load()
	local modules = Baked:GetChildren()
	table.sort(modules, function(a, b)
		return (FIRST[a.Name] or 9) < (FIRST[b.Name] or 9)
	end)
	local ok, err = pcall(buildSheet)
	if not ok then
		warn("[Mesh] sheet: " .. tostring(err))
	end
	for _, module in modules do
		ok, err = pcall(build, module)
		if not ok then
			task.wait(0.1)
			ok, err = pcall(build, module)
		end
		if not ok then
			warn("[Mesh] " .. module.Name .. ": " .. tostring(err))
		end
	end
	loaded = true
end

-- Returns the part and the offset from the model's origin to the part's centre.
function MeshLibrary.get(name, scale)
	assert(loaded, "MeshLibrary.load has not finished")
	local t = templates[name]
	if not t then
		return nil
	end
	local p = t.part:Clone()
	p.Name = name
	p.Size = t.size * scale
	return p, CFrame.new(t.offset * scale)
end

return MeshLibrary
