-- A posed copy of a player's avatar. Every body part is anchored and placed by hand, so it works the
-- same for Motor6D and AnimationConstraint rigs and never fights the default animations.
local Performer = {}
Performer.__index = Performer

local ORDER = {
	"LowerTorso",
	"UpperTorso",
	"Head",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
}

-- keepOriginal leaves the real avatar visible, for shop previews.
function Performer.new(character, parent, keepOriginal)
	local wasArchivable = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = wasArchivable
	if
		not clone
		or not clone:FindFirstChild("UpperTorso")
		or not clone:FindFirstChild("HumanoidRootPart")
	then
		if clone then
			clone:Destroy()
		end
		return nil
	end
	local self = setmetatable(
		{ model = clone, original = character, joints = {}, extras = {}, hiddenParts = {} },
		Performer
	)
	clone.Name = "Performer"
	for _, d in clone:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.LocalTransparencyModifier = 0
		end
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			self.joints[d.Part1.Name] = { p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1 }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			local a, b = d.Attachment0, d.Attachment1
			self.joints[b.Parent.Name] = { p0 = a.Parent, p1 = b.Parent, c0 = a.CFrame, c1 = b.CFrame }
		end
	end
	for _, name in ORDER do
		if not self.joints[name] then
			clone:Destroy()
			return nil
		end
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("Weld") and d.Part0 and d.Part1 then
			-- Accessory handle to body part
			local handle, body, offset = d.Part0, d.Part1, d.C1 * d.C0:Inverse()
			if self.joints[handle.Name] or handle.Name == "HumanoidRootPart" then
				handle, body, offset = d.Part1, d.Part0, d.C0 * d.C1:Inverse()
			end
			table.insert(self.extras, { part = handle, body = body, offset = offset })
		end
	end
	-- Hair and hats: their welds are made locally and do not survive a clone, so match attachments.
	for _, accessory in clone:GetChildren() do
		local handle = accessory:IsA("Accessory") and accessory:FindFirstChild("Handle")
		for _, a in handle and handle:GetChildren() or {} do
			if a:IsA("Attachment") then
				for name in self.joints do
					local body = clone:FindFirstChild(name)
					local b = body and body:FindFirstChild(a.Name)
					if b then
						local offset = b.CFrame * a.CFrame:Inverse()
						table.insert(self.extras, { part = handle, body = body, offset = offset })
					end
				end
			end
		end
	end
	local humanoid = clone:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		self.hip = humanoid.HipHeight + clone.HumanoidRootPart.Size.Y / 2
	end
	self.hip = self.hip or 3
	clone.Parent = parent
	for _, d in keepOriginal and {} or character:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(self.hiddenParts, d)
		end
	end
	self:_hide(1)
	return self
end

function Performer:_hide(value)
	for _, d in self.hiddenParts do
		d.LocalTransparencyModifier = value
	end
end

local function basis(dir, hint)
	local y = dir.Unit
	local x = y:Cross(hint)
	x = x.Magnitude > 1e-3 and x.Unit or y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end

-- Rotation that turns localDir (with localHint) onto worldDir (with worldHint).
local function align(localDir, localHint, worldDir, worldHint)
	return basis(worldDir, worldHint) * basis(localDir, localHint):Inverse()
end

-- root: world CFrame of the HumanoidRootPart. waist/head: rotation CFrames. hands: world CFrames whose
-- -Z is where the fingers point. seated: bends the legs over the edge of a chair.
function Performer:pose(root, waist, head, right, left, seated)
	self:_hide(1)
	local cf = {}
	local hrp = self.model.HumanoidRootPart
	cf[hrp] = root
	local function attach(name, transform)
		local j = self.joints[name]
		cf[j.p1] = (cf[j.p0] or root) * j.c0 * (transform or CFrame.new()) * j.c1:Inverse()
		return cf[j.p1]
	end
	attach("LowerTorso")
	attach("UpperTorso", waist)
	attach("Head", head)
	for _, side in { "Right", "Left" } do
		attach(side .. "UpperLeg", seated and CFrame.Angles(math.pi / 2, 0, 0) or nil)
		attach(side .. "LowerLeg", seated and CFrame.Angles(-math.pi / 2, 0, 0) or nil)
		attach(side .. "Foot")
		local target = side == "Right" and right or left
		local shoulder, elbow, wrist =
			self.joints[side .. "UpperArm"], self.joints[side .. "LowerArm"], self.joints[side .. "Hand"]
		local chest = cf[shoulder.p0]
		local s = (chest * shoulder.c0).Position
		local upperVec = elbow.c0.Position - shoulder.c1.Position
		local lowerVec = wrist.c0.Position - elbow.c1.Position
		local l1, l2 = upperVec.Magnitude, lowerVec.Magnitude
		-- The palm sits a little beyond the wrist.
		local goal = target.Position - target.LookVector * wrist.p1.Size.Y * 0.35
		local to = goal - s
		local reach = math.clamp(to.Magnitude, math.abs(l1 - l2) + 0.05, (l1 + l2) * 0.995)
		local dir = to.Unit
		local out = chest.RightVector * (side == "Right" and 1 or -1)
		local pole = (out * 0.8 - Vector3.yAxis - chest.LookVector * 0.35)
		pole = (pole - dir * pole:Dot(dir)).Unit
		local a = math.acos(math.clamp((l1 * l1 + reach * reach - l2 * l2) / (2 * l1 * reach), -1, 1))
		local elbowAt = s + (dir * math.cos(a) + pole * math.sin(a)) * l1
		local wristAt = s + dir * reach
		local upper = align(upperVec, Vector3.zAxis, elbowAt - s, -pole)
		cf[shoulder.p1] = CFrame.new(s) * upper * CFrame.new(-shoulder.c1.Position)
		local lower = align(lowerVec, Vector3.zAxis, wristAt - elbowAt, -pole)
		cf[elbow.p1] = CFrame.new(elbowAt) * lower * CFrame.new(-elbow.c1.Position)
		local hand = align(-Vector3.yAxis, Vector3.zAxis, target.LookVector, target.UpVector)
		cf[wrist.p1] = CFrame.new(wristAt) * hand * CFrame.new(-wrist.c1.Position)
	end
	for _, e in self.extras do
		if cf[e.body] then
			cf[e.part] = cf[e.body] * e.offset
		end
	end
	local parts, frames = {}, {}
	for p, c in cf do
		table.insert(parts, p)
		table.insert(frames, c)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Performer:destroy()
	self:_hide(0)
	self.model:Destroy()
end

return Performer
