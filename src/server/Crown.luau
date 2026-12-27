-- One crown per server. Win a match in the Sultan room to take it from whoever wears it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require("./DataService")

local Crown = {}
local holder
local GOLD, RUBY = Color3.fromRGB(255, 200, 84), Color3.fromRGB(200, 24, 44)

local function build(head)
	local model = Instance.new("Model")
	model.Name = "SultanCrown"
	local top = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.55, 0)
	local function add(shape, size, offset, color, material)
		local p = Instance.new("Part")
		p.Shape, p.Size, p.Color, p.Material = shape, size, color, material
		p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
		p.CFrame = top * offset
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C1 = p, head, head.CFrame:ToObjectSpace(p.CFrame)
		w.Parent = p
		p.Parent = model
	end
	add(
		Enum.PartType.Cylinder,
		Vector3.new(0.28, 1.35, 1.35),
		CFrame.Angles(0, 0, math.pi / 2),
		GOLD,
		Enum.Material.Metal
	)
	for i = 0, 5 do
		local spin = CFrame.Angles(0, i * math.pi / 3, 0)
		add(
			Enum.PartType.Block,
			Vector3.new(0.3, 0.5, 0.1),
			spin * CFrame.new(0, 0.32, 0.62) * CFrame.Angles(0.16, 0, 0),
			GOLD,
			Enum.Material.Metal
		)
		add(
			Enum.PartType.Ball,
			Vector3.one * 0.2,
			spin * CFrame.new(0, 0.66, 0.68),
			i % 2 == 0 and RUBY or GOLD,
			Enum.Material.Glass
		)
	end
	return model
end

local function wear(player, on)
	local character = player and player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("SultanCrown")
	if old then
		old:Destroy()
	end
	local head = character:FindFirstChild("Head")
	if on and head then
		build(head).Parent = character
	end
end

-- winner is nil when a bot came first; a holder who sat at the table and lost gives the crown up.
function Crown.settle(winner, present)
	local before = holder
	if winner then
		holder = winner
		local p = DataService.get(winner)
		if p then
			p.crowns += 1
			DataService.markDirty(winner)
		end
	elseif holder and table.find(present, holder) then
		holder = nil
	end
	if before ~= holder then
		wear(before, false)
	end
	if holder then
		wear(holder, true)
	end
	if winner then
		Net.Toast:FireAllClients(before == winner and "crownKept" or "crownTaken", { winner.DisplayName })
	end
end

function Crown.start()
	local function watch(player)
		player.CharacterAppearanceLoaded:Connect(function()
			if holder == player then
				wear(player, true)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if holder == player then
			holder = nil
		end
	end)
end

return Crown
