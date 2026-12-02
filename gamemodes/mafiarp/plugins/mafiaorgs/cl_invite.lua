--[[
	CLIENT ONLY. The invitation card: a small panel above the chat that shows who invited you
	and how long you have. Answering goes through /AcceptInvite and /DeclineInvite, so the
	server handles it exactly like a typed command. It never takes the mouse or keyboard.
]]

local function RemoveCard()
	if (IsValid(ix.gui.mafiaInvite)) then
		ix.gui.mafiaInvite:Remove()
	end
end

net.Receive("ixMafiaInvite", function()
	RemoveCard()

	if (!net.ReadBool()) then
		return
	end

	local faction = ix.faction.indices[net.ReadUInt(8)]
	local inviter = net.ReadString()
	local seconds = net.ReadUInt(16)
	local UI = ix.mafiaUI

	if (!faction or !UI) then
		return
	end

	local expires = CurTime() + seconds
	local card = vgui.Create("Panel")
	card:SetSize(UI.Scale(380), UI.Scale(96))
	card:SetPos(ScrW() * 0.5 - card:GetWide() * 0.5, ScrH() * 0.68)
	card:SetAlpha(0)
	card:AlphaTo(255, 0.2)
	card:MoveToFront()

	card.Think = function(this)
		if (CurTime() > expires) then
			this:Remove()
		end
	end

	card.Paint = function(this, w, h)
		local colors = UI.colors
		local pad = UI.Scale(16)

		UI.DrawPanel(0, 0, w, h, colors.bg, colors.line)

		surface.SetDrawColor(faction.color.r, faction.color.g, faction.color.b, 255)
		surface.DrawRect(0, 0, 2, h)

		draw.SimpleText("INVITATION", "mafiaUI.Label", pad, pad, colors.muted)
		draw.SimpleText(inviter .. " wants you in the " .. faction.name .. ".", "mafiaUI.Body", pad, pad + UI.Scale(18), colors.text)
		draw.SimpleText("/AcceptInvite  or  /DeclineInvite", "mafiaUI.Small", pad, pad + UI.Scale(44), colors.accent)

		UI.DrawBar(0, h - 2, w, 2, (expires - CurTime()) / seconds, colors.accent)
	end

	ix.gui.mafiaInvite = card
	surface.PlaySound("buttons/button17.wav")
end)
