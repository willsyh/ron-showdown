local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Net = require(Shared.Net)

local DataService = {}

local AUTOSAVE = 120
local store, board
do
	-- Unpublished places have no data stores. The game still runs, without saving.
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore("Profiles_v1")
		board = DataStoreService:GetOrderedDataStore("Rating_v1")
	end)
	if not ok then
		warn("[Data] saving is off: " .. tostring(err))
	end
end

local profiles = {}
local canSave = {}
local dirty = {}

local function fresh()
	return {
		rating = Config.START_RATING,
		peak = 0,
		ranked = 0, -- rated matches played
		places = { 0, 0, 0, 0 }, -- how often each place, rated matches only
		matches = 0,
		wins = 0,
		hands = 0,
		bestHand = 0,
		yakuman = 0,
		streak = 0,
		crowns = 0,
		coach = "auto", -- or "on" or "off", once the player has chosen
		equipped = table.clone(Catalog.defaults),
	}
end

local function reconcile(data)
	local out = fresh()
	if type(data) == "table" then
		for k, v in out do
			if type(data[k]) == type(v) then
				out[k] = data[k]
			end
		end
		for slot, fallback in Catalog.defaults do
			local id = out.equipped[slot]
			if type(id) ~= "string" or not Catalog.get(slot, id) then
				out.equipped[slot] = fallback
			end
		end
	end
	return out
end

local function retry(fn)
	local ok, result
	for attempt = 1, 4 do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		task.wait(attempt)
	end
	return false, result
end

local function key(player)
	return "User_" .. player.UserId
end

function DataService.load(player)
	if profiles[player] then
		return profiles[player]
	end
	local ok, data = false, nil
	if store then
		if RunService:IsStudio() then
			ok, data = pcall(store.GetAsync, store, key(player))
		else
			ok, data = retry(function()
				return store:GetAsync(key(player))
			end)
		end
	end
	if not player:IsDescendantOf(Players) then
		return nil
	end
	-- A failed read must never be saved over the real profile.
	canSave[player] = ok
	profiles[player] = reconcile(data)
	return profiles[player]
end

function DataService.get(player)
	return profiles[player]
end

function DataService.waitFor(player)
	while player:IsDescendantOf(Players) and not profiles[player] do
		task.wait(0.1)
	end
	return profiles[player]
end

function DataService.markDirty(player)
	dirty[player] = true
end

function DataService.push(player, extra)
	local p = profiles[player]
	if not p then
		return
	end
	local out = table.clone(p)
	for k, v in extra or {} do
		out[k] = v
	end
	Net.Profile:FireClient(player, out)
end

-- Books one rated match.
function DataService.rate(player, change, place)
	local p = profiles[player]
	p.rating = math.max(0, p.rating + change)
	p.ranked += 1
	p.places[place] += 1
	if p.ranked >= Config.PLACEMENT then
		p.peak = math.max(p.peak, p.rating)
	end
	dirty[player] = true
end

function DataService.save(player)
	local p = profiles[player]
	if not (store and p and canSave[player] and dirty[player]) then
		return
	end
	dirty[player] = nil
	local id = player.UserId
	local ok, err = retry(function()
		store:UpdateAsync("User_" .. id, function()
			return p, { id }
		end)
	end)
	if not ok then
		dirty[player] = true
		warn("[Data] save failed for " .. id .. ": " .. tostring(err))
		return
	end
	if p.ranked >= Config.PLACEMENT then
		pcall(function()
			board:SetAsync(tostring(id), p.rating)
		end)
	end
end

function DataService.release(player)
	DataService.save(player)
	profiles[player], canSave[player], dirty[player] = nil, nil, nil
end

-- nil when the ladder cannot be read.
function DataService.top(count)
	if not board then
		return nil
	end
	local ok, pages = pcall(function()
		return board:GetSortedAsync(false, count)
	end)
	return ok and pages:GetCurrentPage() or nil
end

function DataService.start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player in table.clone(profiles) do
				task.spawn(DataService.save, player)
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player in table.clone(profiles) do
			left += 1
			task.spawn(function()
				DataService.save(player)
				left -= 1
			end)
		end
		local t = os.clock()
		while left > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
end

return DataService
