--[[
	CLIENT ONLY. While you carry a liquor crate, the HUD says where it goes and a marker shows the
	speakeasy. The destination comes from the crate's own data and the server's list of speakeasies.
]]

local function FindCrate(character)
	local inventory = character:GetInventory()

	if (!inventory) then
		return
	end

	for _, item in pairs(inventory:GetItems()) do
		if (item.uniqueID == "liquorcrate") then
			return item
		end
	end
end

local target -- {name, pos} of the crate's speakeasy, refreshed with the HUD

function PLUGIN:GetMafiaHUDLines(lines, character)
	local crate = FindCrate(character)
	local drop = crate and GetNetVar("mafiaRunDrops", {})[crate:GetData("drop", 0)]

	target = drop

	if (drop) then
		local meters = math.Round(LocalPlayer():GetPos():Distance(drop.pos) * 0.01905)
		lines[#lines + 1] = {"Crate for " .. drop.name .. "  ·  " .. meters .. "m", ix.mafiaUI.colors.accent}
	end
end

hook.Add("HUDPaint", "ixMafiaRunMarker", function()
	if (!target or IsValid(ix.gui.menu) or !LocalPlayer():GetCharacter()) then
		return
	end

	local screen = (target.pos + Vector(0, 0, 60)):ToScreen()

	if (!screen.visible) then
		return
	end

	local UI = ix.mafiaUI
	local size = UI.Scale(5)
	local c = UI.colors.accent

	draw.NoTexture()
	surface.SetDrawColor(c.r, c.g, c.b, 220)
	surface.DrawPoly({
		{x = screen.x, y = screen.y - size},
		{x = screen.x + size, y = screen.y},
		{x = screen.x, y = screen.y + size},
		{x = screen.x - size, y = screen.y}
	})

	draw.SimpleText(target.name, "mafiaUI.HUDSmall", screen.x, screen.y + size + UI.Scale(4), UI.colors.text, TEXT_ALIGN_CENTER)
end)
