--[[
	Corner HUD, top right: cash, organisation and rank, and turf when you're standing in one.
	The text is rebuilt four times a second, not every frame; painting only draws cached strings.
	Other plugins add a line through the hook GetMafiaHUDTurf (returns text, colour, progress or nil),
	and any number of lines through GetMafiaHUDLines(lines, character) by appending {text, colour}.
]]

local UI = ix.mafiaUI
local cache = {lines = {}, bar = nil}
local displayedMoney

local function Rebuild()
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	cache.lines = {}
	cache.bar = nil

	if (!character) then
		return
	end

	local colors = UI.colors
	local money = character:GetMoney()

	-- Count up or down towards the real figure so changes are noticeable but calm.
	displayedMoney = displayedMoney or money

	if (displayedMoney != money) then
		local step = math.max(math.ceil(math.abs(money - displayedMoney) * 0.35), 1)
		displayedMoney = displayedMoney < money and math.min(displayedMoney + step, money) or math.max(displayedMoney - step, money)
	end

	cache.lines[1] = {UI.Money(displayedMoney), "mafiaUI.HUD", displayedMoney == money and colors.text or colors.accent}

	local faction = ix.faction.indices[character:GetFaction()]
	local rankName = ix.org.GetRankName(character)

	if (faction) then
		local text = rankName and (rankName .. "  ·  " .. faction.name) or faction.name
		cache.lines[2] = {text, "mafiaUI.HUDSmall", colors.muted}
	end

	local turfText, turfColor, turfProgress = hook.Run("GetMafiaHUDTurf")

	if (turfText) then
		cache.lines[#cache.lines + 1] = {turfText, "mafiaUI.HUDSmall", turfColor or colors.muted}
		cache.bar = turfProgress
	end

	-- Any plugin can append {text, color} pairs (jail time, wanted list, heists...).
	-- Hooks must not return a value, so every plugin gets its turn.
	local extra = {}
	hook.Run("GetMafiaHUDLines", extra, character)

	for _, line in ipairs(extra) do
		cache.lines[#cache.lines + 1] = {line[1], "mafiaUI.HUDSmall", line[2] or colors.muted}
	end
end

timer.Create("ixMafiaHUD", 0.25, 0, function()
	if (IsValid(LocalPlayer())) then
		Rebuild()
	end
end)

hook.Add("HUDPaint", "ixMafiaHUD", function()
	if (!ix.option.Get("mafiaHUD", true) or #cache.lines == 0) then
		return
	end

	local client = LocalPlayer()

	if (!client:Alive() or IsValid(ix.gui.menu) or IsValid(ix.gui.characterMenu)) then
		return
	end

	local x, y = ScrW() - UI.Scale(28), UI.Scale(24)

	for _, line in ipairs(cache.lines) do
		local _, height = draw.SimpleText(line[1], line[2], x, y, line[3], TEXT_ALIGN_RIGHT)
		y = y + height + UI.Scale(2)
	end

	if (cache.bar) then
		local width = UI.Scale(140)
		UI.DrawBar(x - width, y + UI.Scale(4), width, UI.Scale(2), cache.bar)
	end
end)
