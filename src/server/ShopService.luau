local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Net = require(Shared.Net)
local DataService = require("./DataService")

local ShopService = {}

local owned = {} -- [player] = { [passId] = true }
local byPass = {}
for _, list in Catalog.all do
	for _, item in list do
		if item.passId and item.passId > 0 then
			byPass[item.passId] = item
		end
	end
end

function ShopService.owns(player, item)
	if Catalog.isFree(item) then
		return true
	end
	if RunService:IsStudio() and Config.STUDIO_UNLOCKS_EVERYTHING then
		return true
	end
	if item.needWins then
		local p = DataService.get(player)
		return p ~= nil and p.wins >= item.needWins
	end
	return owned[player] ~= nil and owned[player][item.passId] == true
end

local function ownedList(player)
	local out = { table = {}, tileSet = {}, celebration = {} }
	for _, list in Catalog.all do
		for _, item in list do
			if ShopService.owns(player, item) then
				out[item.slot][item.id] = true
			end
		end
	end
	return out
end

function ShopService.push(player)
	DataService.push(player, { owned = ownedList(player) })
end

function ShopService.load(player)
	owned[player] = {}
	for passId in byPass do
		task.spawn(function()
			local ok, has =
				pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
			if ok and has and owned[player] then
				owned[player][passId] = true
				ShopService.push(player)
			end
		end)
	end
end

function ShopService.release(player)
	owned[player] = nil
end

-- What other players see on this player's side of the table.
function ShopService.equipped(player)
	local p = DataService.get(player)
	local out = table.clone(Catalog.defaults)
	if p then
		for slot, id in p.equipped do
			local item = Catalog.get(slot, id)
			if item and ShopService.owns(player, item) then
				out[slot] = id
			end
		end
	end
	return out
end

local changed = {}
function ShopService.onEquip(fn)
	table.insert(changed, fn)
end

local function equip(player, item)
	local p = DataService.get(player)
	if not p or not ShopService.owns(player, item) then
		return false
	end
	p.equipped[item.slot] = item.id
	DataService.markDirty(player)
	ShopService.push(player)
	for _, fn in changed do
		task.spawn(fn, player)
	end
	return true
end

function ShopService.start()
	Net.Equip.OnServerEvent:Connect(function(player, slot, id)
		if type(slot) ~= "string" or type(id) ~= "string" then
			return
		end
		local item = Catalog.get(slot, id)
		if item then
			equip(player, item)
		end
	end)

	Net.Buy.OnServerEvent:Connect(function(player, slot, id)
		if type(slot) ~= "string" or type(id) ~= "string" then
			return
		end
		local item = Catalog.get(slot, id)
		if not item or not item.passId or ShopService.owns(player, item) then
			return
		end
		if item.passId == 0 then
			Net.Toast:FireClient(player, "comingSoon")
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, item.passId)
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		local item = byPass[passId]
		if bought and item and owned[player] then
			owned[player][passId] = true
			-- Put the new item on straight away: that is why they bought it.
			equip(player, item)
			Net.Toast:FireClient(player, "bought", { item.name })
		end
	end)
end

return ShopService
