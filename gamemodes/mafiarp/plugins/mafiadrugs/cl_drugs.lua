--[[
	CLIENT ONLY. The dealer's window, and the HUD line and marker for your order.
	The window only shows what the server sent; the server checks the order again.
]]

local PLUGIN = PLUGIN

net.Receive("ixMafiaDealerOpen", function()
	local dealer = net.ReadEntity()
	local blocker = net.ReadString()
	local maxAmount = net.ReadUInt(8)
	local minutes = net.ReadUInt(16)
	local drugs = {}

	for i = 1, net.ReadUInt(8) do
		drugs[i] = {id = net.ReadString(), name = net.ReadString(), price = net.ReadUInt(32)}
	end

	local UI = ix.mafiaUI

	if (!UI or !IsValid(dealer)) then
		return
	end

	if (IsValid(ix.gui.mafiaDealer)) then
		ix.gui.mafiaDealer:Remove()
	end

	local colors = UI.colors
	local rowHeight = UI.Scale(36)

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle("The dealer", "delivery in " .. minutes .. " min")
	frame:SetSize(UI.Scale(460), UI.Scale(150) + rowHeight * #drugs)
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaDealer = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(dealer) or LocalPlayer():GetPos():DistToSqr(dealer:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	local text = frame:Add("DLabel")
	text:Dock(TOP)
	text:DockMargin(0, 0, 0, UI.Scale(10))
	text:SetFont("mafiaUI.Body")
	text:SetTextColor(blocker != "" and colors.muted or colors.text)
	text:SetText(blocker != "" and blocker or "\"Pay up front, marked bills are fine. I'll tell you where to pick it up.\"")
	text:SetWrap(true)
	text:SetAutoStretchVertical(true)

	for _, drug in ipairs(drugs) do
		local amount = 1

		local row = frame:Add("Panel")
		row:Dock(TOP)
		row:SetTall(rowHeight)

		local order = row:Add("ixMafiaButton")
		order:Dock(RIGHT)
		order:SetWide(UI.Scale(120))
		order:SetEnabled(blocker == "")

		local function Refresh()
			order:SetLabel("Order " .. UI.Money(drug.price * amount))
		end

		local function Step(label, delta)
			local button = row:Add("ixMafiaButton")
			button:Dock(RIGHT)
			button:SetWide(UI.Scale(28))
			button:SetLabel(label)
			button:SetEnabled(blocker == "")
			button.DoClick = function()
				amount = math.Clamp(amount + delta, 1, maxAmount)
				Refresh()
			end
		end

		Step("+", 1)

		local count = row:Add("DLabel")
		count:Dock(RIGHT)
		count:SetWide(UI.Scale(36))
		count:SetFont("mafiaUI.Body")
		count:SetTextColor(colors.text)
		count:SetContentAlignment(5)
		count.Think = function(this)
			this:SetText(tostring(amount))
		end

		Step("-", -1)

		local name = row:Add("DLabel")
		name:Dock(FILL)
		name:SetFont("mafiaUI.Body")
		name:SetTextColor(colors.text)
		name:SetText(drug.name .. "   " .. UI.Money(drug.price) .. " each")

		order.DoClick = function()
			net.Start("ixMafiaDealerOrder")
				net.WriteEntity(dealer)
				net.WriteString(drug.id)
				net.WriteUInt(amount, 8)
			net.SendToServer()
			frame:Close()
		end

		Refresh()
	end
end)

local target -- {name, pos} of your dropped package, refreshed with the HUD

function PLUGIN:GetMafiaHUDLines(lines, character)
	local state = LocalPlayer():GetLocalVar("mafiaDrugOrder")

	target = nil

	if (!istable(state)) then
		return
	end

	if (state.pos) then
		target = state
		local meters = math.Round(LocalPlayer():GetPos():Distance(state.pos) * 0.01905)
		lines[#lines + 1] = {"Package at " .. state.name .. "  ·  " .. meters .. "m", ix.mafiaUI.colors.accent}
	elseif (state.at) then
		local minutes = math.max(1, math.ceil((state.at - CurTime()) / 60))
		lines[#lines + 1] = {"Package in " .. minutes .. " min", ix.mafiaUI.colors.muted}
	end
end

hook.Add("HUDPaint", "ixMafiaDrugMarker", function()
	if (!target or IsValid(ix.gui.menu) or !LocalPlayer():GetCharacter()) then
		return
	end

	local screen = (target.pos + Vector(0, 0, 40)):ToScreen()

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
