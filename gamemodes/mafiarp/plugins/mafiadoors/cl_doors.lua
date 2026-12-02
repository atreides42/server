--[[
	CLIENT ONLY. A small label under the crosshair naming the faction that owns the door you look
	at. The server only sends the doors this player may know about, so there's nothing to hide here.
]]

local owners = {} -- [entity index] = faction index
local RANGE = 140 * 140
local alpha = 0
local shown

net.Receive("ixMafiaDoorOwners", function()
	owners = {}

	for _ = 1, net.ReadUInt(12) do
		local index = net.ReadUInt(16)
		owners[index] = net.ReadUInt(8)
	end
end)

local function Target(client)
	if (!client:Alive() or !client:GetCharacter() or IsValid(ix.gui.menu) or IsValid(ix.gui.characterMenu)) then
		return
	end

	local trace = client:GetEyeTraceNoCursor()
	local entity = trace.Entity

	if (IsValid(entity) and owners[entity:EntIndex()] and trace.StartPos:DistToSqr(trace.HitPos) < RANGE) then
		return ix.faction.indices[owners[entity:EntIndex()]]
	end
end

hook.Add("HUDPaint", "ixMafiaDoorOwner", function()
	local client = LocalPlayer()

	if (!IsValid(client)) then
		return
	end

	local target = Target(client)

	if (target) then
		shown = target
	end

	alpha = math.Approach(alpha, target and 1 or 0, FrameTime() * 4)

	if (alpha <= 0 or !shown) then
		return
	end

	local UI = ix.mafiaUI
	local x, y = ScrW() * 0.5, ScrH() * 0.5 + UI.Scale(26)
	local _, height = draw.SimpleText(shown.name, "mafiaUI.HUDSmall", x, y,
		ColorAlpha(UI.colors.text, 210 * alpha), TEXT_ALIGN_CENTER)

	-- A short line in the faction's colour, so a glance is enough.
	local width = UI.Scale(24)
	surface.SetDrawColor(ColorAlpha(shown.color or UI.colors.accent, 200 * alpha))
	surface.DrawRect(x - width * 0.5, y + height + UI.Scale(3), width, 1)
end)
