-- The remote events the server and clients talk through.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = {}
local folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage

-- Cast: client -> server (spell id, aim point)
-- Notify: server -> client (kind, text, color) for toasts and the feed
-- Bubble: server -> client (part, text) speech over someone's head
-- Fade: server -> client (seconds) fade to black and back
-- Story: server -> client (chapter index, event) story beats and cutscenes
-- Begin: client -> server (fresh) when the player leaves the title screen
for _, name in ipairs({ "Cast", "Notify", "Bubble", "Fade", "Story", "Begin" }) do
	if not folder:FindFirstChild(name) then
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = folder
	end
end

function Net.get(name)
	return folder:WaitForChild(name)
end

function Net.notify(player, text, color, kind)
	Net.get("Notify"):FireClient(player, kind or "feed", text, color)
end

function Net.bubble(player, part, text)
	Net.get("Bubble"):FireClient(player, part, text)
end

return Net
