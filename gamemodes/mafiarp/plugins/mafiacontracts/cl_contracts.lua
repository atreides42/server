--[[
	CLIENT ONLY. The contract board: who, how much, the note, and time left. Buttons send a
	request; the server checks it and sends the board back.
]]

local function SendAction(action, id)
	net.Start("ixMafiaContractAction")
		net.WriteString(action)
		net.WriteUInt(id, 32)
	net.SendToServer()
end

local function Duration(seconds)
	seconds = math.max(seconds, 0)

	if (seconds >= 3600) then
		return math.floor(seconds / 3600) .. "h " .. math.floor(seconds % 3600 / 60) .. "m"
	end

	return math.ceil(seconds / 60) .. "m"
end

local function BuildRow(list, contract)
	local UI = ix.mafiaUI
	local colors = UI.colors

	local row = list:Add("Panel")
	row:Dock(TOP)
	row:SetTall(UI.Scale(58))
	row.Paint = function(this, w, h)
		local status

		if (contract.takenByMe) then
			status = "yours  ·  " .. Duration(contract.left) .. " left"
		elseif (contract.taken) then
			status = "someone's on it"
		else
			status = "open  ·  " .. Duration(contract.left)
		end

		if (contract.mine) then
			status = "placed by you  ·  " .. status
		end

		draw.SimpleText(contract.name, "mafiaUI.Body", 0, UI.Scale(8), colors.text)
		draw.SimpleText(UI.Money(contract.amount), "mafiaUI.Body", UI.Scale(250), UI.Scale(8), colors.accent)
		draw.SimpleText(contract.note != "" and ("\"" .. contract.note .. "\"") or status, "mafiaUI.Small", 0, UI.Scale(32),
			contract.note != "" and colors.muted or colors.muted)

		if (contract.note != "") then
			draw.SimpleText(status, "mafiaUI.Small", UI.Scale(250), UI.Scale(32), colors.muted)
		end

		UI.DrawRule(0, h - 1, w, colors.panel)
	end

	local label, action, variant

	if (contract.takenByMe) then
		label, action = "Walk away", "drop"
	elseif (contract.mine and !contract.taken) then
		label, action, variant = "Call off", "cancel", "danger"
	elseif (!contract.mine and !contract.taken) then
		label, action = "Take it", "take"
	end

	if (label) then
		local button = row:Add("ixMafiaButton")
		button:SetLabel(label)
		button:SetVariant(variant or "normal")
		button:SizeToLabel()
		button:Dock(RIGHT)
		button:DockMargin(0, UI.Scale(12), 0, UI.Scale(12))
		button.DoClick = function()
			SendAction(action, contract.id)
		end
	end
end

net.Receive("ixMafiaContracts", function()
	local length = net.ReadUInt(32)
	local raw = util.Decompress(net.ReadData(length) or "")
	local rows = raw and util.JSONToTable(raw)
	local UI = ix.mafiaUI

	if (!rows or !UI) then
		return
	end

	-- Re-use the open window so a button press doesn't make it flash.
	local frame = ix.gui.mafiaContracts

	if (!IsValid(frame)) then
		frame = vgui.Create("ixMafiaFrame")
		frame:SetTitle("Contracts", "word on the street")
		frame:SetSize(UI.Scale(620), UI.Scale(520))
		frame:Center()
		frame:MakePopup()
		ix.gui.mafiaContracts = frame

		frame.list = frame:Add("ixMafiaScroll")
		frame.list:Dock(FILL)

		local hint = frame:Add("DLabel")
		hint:Dock(BOTTOM)
		hint:DockMargin(0, UI.Scale(10), 0, 0)
		hint:SetFont("mafiaUI.Small")
		hint:SetTextColor(UI.colors.muted)
		hint:SetText("Place one with /Contract <name> <amount> [note]. The money is held until the job's done.")
		hint:SizeToContents()
	end

	frame.list:Clear()

	if (#rows == 0) then
		local empty = frame.list:Add("DLabel")
		empty:Dock(TOP)
		empty:SetFont("mafiaUI.Body")
		empty:SetTextColor(UI.colors.muted)
		empty:SetText("Nothing on the board. Quiet week.")
		empty:SizeToContents()
		return
	end

	for _, contract in ipairs(rows) do
		BuildRow(frame.list, contract)
	end
end)
