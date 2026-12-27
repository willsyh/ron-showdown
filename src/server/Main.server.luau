local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Ranks = require(ReplicatedStorage.Shared.Ranks)
local DataService = require("./DataService")
local ShopService = require("./ShopService")
local TableService = require("./TableService")
local World = require("./World")
local Leaderboard = require("./Leaderboard")
local Crown = require("./Crown")

local places, board = World.build()
for id, place in places do
	TableService.add(id, place.center, place.chairs, place.mode)
	for _, d in place.model:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.Triggered:Connect(function(player)
				TableService.sit(player, d:GetAttribute("TableId"), d:GetAttribute("Seat"))
			end)
		end
	end
end

DataService.start()
ShopService.start()
TableService.start()
Crown.start()
Leaderboard.start(board)

Net.Ready.OnServerEvent:Connect(function(player)
	if DataService.waitFor(player) then
		ShopService.push(player)
		TableService.sync(player)
	end
end)

Net.Coach.OnServerEvent:Connect(function(player, on)
	local profile = DataService.get(player)
	if profile and type(on) == "boolean" then
		profile.coach = on and "on" or "off"
		DataService.markDirty(player)
	end
end)

local function onPlayer(player)
	local profile = DataService.load(player)
	if not profile then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local rating = Instance.new("IntValue")
	rating.Name = "Rating"
	rating.Value = profile.rating
	rating.Parent = stats
	local rank = Instance.new("StringValue")
	rank.Name = "Rank"
	rank.Parent = stats
	local wins = Instance.new("IntValue")
	wins.Name = "Menang"
	wins.Value = profile.wins
	wins.Parent = stats
	stats.Parent = player
	ShopService.load(player)
	task.spawn(function()
		while player:IsDescendantOf(Players) do
			local p = DataService.get(player)
			if p then
				rating.Value, wins.Value = p.rating, p.wins
				local placed = p.ranked >= Config.PLACEMENT
				rank.Value = placed and Ranks.describe(p.rating).name or "-"
				player:SetAttribute("Rating", placed and p.rating or nil)
			end
			task.wait(3)
		end
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	TableService.leave(player)
	TableService.forget(player)
	DataService.release(player)
	ShopService.release(player)
end)
