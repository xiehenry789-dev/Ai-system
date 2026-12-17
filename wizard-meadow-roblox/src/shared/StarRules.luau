-- Shared dimensions, timers and rewards for the Starfall encounter.
local Rules = {
	Center = Vector3.new(-106, 6.2, 230),
	Radius = 40,
	Seconds = 75,
	Level = 3,
	Name = "Aster, the Comet Griffin",
	Cooldown = 18,
}
Rules.Altar = Rules.Center + Vector3.new(0, 0, -34)

function Rules.tier(wins)
	if wins >= 7 then return 3, "Aurora", Color3.fromRGB(242, 141, 255) end
	if wins >= 3 then return 2, "Eclipse", Color3.fromRGB(255, 209, 98) end
	if wins >= 1 then return 1, "Starlight", Color3.fromRGB(111, 238, 255) end
	return 0, "Starfall", Color3.fromRGB(190, 197, 223)
end

Rules.Milestones = { 1, 3, 7 }
function Rules.style(player)
	local wins = player:GetAttribute("StarWins") or 0
	local choice = player:GetAttribute("StarStyle") or 0
	if Rules.Milestones[choice] and Rules.Milestones[choice] <= wins then
		return Rules.tier(Rules.Milestones[choice])
	end
	return Rules.tier(wins)
end

function Rules.bestText(ms)
	if not ms or ms <= 0 then return "No clear yet" end
	return string.format("%.1f s", ms / 1000)
end
return Rules
