--[[
	CLIENT ONLY. Keeps the turf state the server sends and gives the HUD its turf line.
	Which turf you're in is worked out here from your own position four times a second
	(a handful of box checks), so nothing extra is sent for it.
]]

local function ReadState()
	local name = net.ReadString()
	local owner = net.ReadUInt(8)
	local attacker = net.ReadUInt(8)

	ix.turf.state[name] = {
		owner = owner > 0 and owner or nil,
		attacker = attacker > 0 and attacker or nil,
		progress = net.ReadUInt(7) / 100,
		contested = net.ReadBool()
	}
end

net.Receive("ixMafiaTurfSync", function()
	ix.turf.state = {}

	for _ = 1, net.ReadUInt(16) do
		ReadState()
	end
end)

net.Receive("ixMafiaTurfUpdate", ReadState)

function PLUGIN:GetMafiaHUDTurf()
	local client = LocalPlayer()
	local name = ix.turf.FindAt(client:GetPos() + client:OBBCenter())

	if (!name) then
		return
	end

	local state = ix.turf.state[name] or {}
	local owner = state.owner and ix.faction.indices[state.owner]
	local attacker = state.attacker and ix.faction.indices[state.attacker]
	local colors = ix.mafiaUI.colors

	if (state.contested) then
		return name .. "  ·  contested", colors.danger, attacker and state.progress or nil
	end

	if (attacker and state.progress > 0) then
		return name .. "  ·  " .. attacker.name .. " moving in", colors.accent, state.progress
	end

	return name .. "  ·  " .. (owner and owner.name or "unclaimed"), colors.muted
end
