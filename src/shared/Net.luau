-- One place for remotes, so client and server can never disagree on names.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAMES = {
	"TableUpdate", -- server: tableId, view, events
	"TableState", -- server: tableId, summary (seats, countdown)
	"Move", -- client: move
	"Leave", -- client
	"QuickPlay", -- client
	"Continue", -- client: skip the result screen
	"Profile", -- server: profile
	"Equip", -- client: slot, id
	"Buy", -- client: slot, id
	"Toast", -- server: key, args
	"Ready", -- client: finished loading
	"Coach", -- client: true or false, whether the coach helps
	"Ladder", -- client: asks; server: the ladder and your place on it
	"Emote", -- to server: index, target seat; to clients: table, seat, index, target seat
}

local Net = {}

local folder
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in NAMES do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

for _, name in NAMES do
	Net[name] = folder:WaitForChild(name)
end

return Net
