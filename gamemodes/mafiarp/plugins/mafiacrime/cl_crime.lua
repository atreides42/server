--[[
	CLIENT ONLY. The business front window, and alarm markers for police.
	Both only show what the server sent; buttons send a request the server checks again.
]]

--[[ Alarms: a small diamond at the alarm's position with its name and distance. ]]

local alarms = {} -- {{text, position, expires}}

net.Receive("ixMafiaAlarm", function()
	local text = net.ReadString()
	local position = net.ReadVector()
	local duration = net.ReadUInt(16)

	alarms[#alarms + 1] = {text, position, CurTime() + duration}
	surface.PlaySound("ambient/alarms/klaxon1.wav")
end)

local function PruneAlarms()
	local now = CurTime()

	for i = #alarms, 1, -1 do
		if (alarms[i][3] < now) then
			table.remove(alarms, i)
		end
	end
end

function PLUGIN:GetMafiaHUDLines(lines, character)
	PruneAlarms()

	for _, alarm in ipairs(alarms) do
		lines[#lines + 1] = {"Alarm: " .. alarm[1], ix.mafiaUI.colors.danger}
	end
end

hook.Add("HUDPaint", "ixMafiaAlarms", function()
	if (#alarms == 0 or IsValid(ix.gui.menu)) then
		return
	end

	local UI = ix.mafiaUI
	local now = CurTime()
	local eye = EyePos()

	for _, alarm in ipairs(alarms) do
		if (alarm[3] > now) then
			local screen = (alarm[2] + Vector(0, 0, 40)):ToScreen()

			if (screen.visible) then
				local size = UI.Scale(6)
				local pulse = 150 + 105 * math.abs(math.sin(now * 3))
				local c = UI.colors.danger

				draw.NoTexture()
				surface.SetDrawColor(c.r, c.g, c.b, pulse)
				surface.DrawPoly({
					{x = screen.x, y = screen.y - size},
					{x = screen.x + size, y = screen.y},
					{x = screen.x, y = screen.y + size},
					{x = screen.x - size, y = screen.y}
				})

				local meters = math.Round(eye:Distance(alarm[2]) * 0.01905)
				draw.SimpleText(alarm[1] .. "  ·  " .. meters .. "m", "mafiaUI.HUDSmall", screen.x, screen.y + size + UI.Scale(4),
					UI.colors.text, TEXT_ALIGN_CENTER)
			end
		end
	end
end)

--[[ The front window ]]

local function SendAction(action)
	net.Start("ixMafiaFrontAction")
		net.WriteString(action)
	net.SendToServer()
end

net.Receive("ixMafiaFrontOpen", function()
	local front = net.ReadEntity()
	local isMember = net.ReadBool()
	local canManage = net.ReadBool()
	local canInvestigate = net.ReadBool()
	local capacity = net.ReadUInt(32)
	local dirty = net.ReadUInt(32)
	local rate = net.ReadUInt(7)
	local heat = net.ReadUInt(10)
	local seizeHeat = net.ReadUInt(10)
	local UI = ix.mafiaUI

	if (!UI or !IsValid(front)) then
		return
	end

	if (IsValid(ix.gui.mafiaFront)) then
		ix.gui.mafiaFront:Remove()
	end

	local owner = ix.faction.indices[front:GetOwnerFaction()]
	local colors = UI.colors

	local frame = vgui.Create("ixMafiaFrame")
	frame:SetTitle(front:GetFrontName(), owner and owner.name or "For sale")
	frame:SetSize(UI.Scale(460), UI.Scale(isMember and 380 or 330))
	frame:Center()
	frame:MakePopup()
	ix.gui.mafiaFront = frame

	local baseThink = frame.Think
	frame.Think = function(this)
		baseThink(this)

		if (!IsValid(front) or LocalPlayer():GetPos():DistToSqr(front:GetPos()) > 160 * 160) then
			this:Close()
		end
	end

	-- Figures: two columns of label + value.
	local figures = {}

	if (owner) then
		figures[#figures + 1] = {"YOU GET BACK", rate .. "%", colors.text}
		figures[#figures + 1] = {"CAN WASH THIS HOUR", UI.Money(capacity), colors.text}
	else
		figures[#figures + 1] = {"PRICE", UI.Money(front:GetPrice()), colors.accent}
	end

	figures[#figures + 1] = {"MARKED BILLS ON YOU", UI.Money(dirty), dirty > 0 and colors.accent or colors.muted}

	if (isMember) then
		local hot = heat >= seizeHeat * 0.75
		figures[#figures + 1] = {"HEAT", heat .. " / " .. seizeHeat, hot and colors.danger or colors.muted}
	end

	local grid = frame:Add("Panel")
	grid:Dock(TOP)
	grid:SetTall(UI.Scale(56) * math.ceil(#figures / 2))
	grid.Paint = function(this, w, h)
		for i, figure in ipairs(figures) do
			local column = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			local x, y = column * w * 0.5, row * UI.Scale(56)

			draw.SimpleText(figure[1], "mafiaUI.Label", x, y, colors.muted)
			draw.SimpleText(figure[2], "mafiaUI.Heading", x, y + UI.Scale(16), figure[3])
		end
	end

	local note = frame:Add("DLabel")
	note:Dock(TOP)
	note:DockMargin(0, UI.Scale(6), 0, 0)
	note:SetFont("mafiaUI.Small")
	note:SetTextColor(colors.muted)
	note:SetWrap(true)
	note:SetAutoStretchVertical(true)

	if (!owner) then
		note:SetText("Nobody runs this place yet. A family that buys it gets a steady income and somewhere to wash money.")
	elseif (isMember) then
		note:SetText("Washing raises the heat. If the police look into the books while it's high, the family loses the place.")
	else
		note:SetText("The " .. owner.name .. " take a cut of anything washed here.")
	end

	-- Buttons along the bottom, most important last (it sits at the very bottom).
	local function Button(label, action, variant)
		local button = frame:Add("ixMafiaButton")
		button:SetLabel(label)
		button:Dock(BOTTOM)
		button:DockMargin(0, UI.Scale(8), 0, 0)
		button:SetVariant(variant or "normal")
		button.DoClick = function()
			SendAction(action)
		end

		return button
	end

	if (canInvestigate and owner) then
		Button("Go through the books", "investigate")
	end

	if (canManage and owner) then
		Button("Sell the business", "sell", "danger").DoClick = function()
			Derma_Query("Sell " .. front:GetFrontName() .. "? The family gets part of the price back.", "Sell",
				"Sell", function() SendAction("sell") end, "Keep it")
		end
	elseif (canManage) then
		Button("Buy for the family  ·  " .. UI.Money(front:GetPrice()), "buy")
	end

	if (owner and !canInvestigate) then
		Button("Wash my marked bills", "launder"):SetEnabled(dirty > 0 and capacity > 0)
	end
end)
