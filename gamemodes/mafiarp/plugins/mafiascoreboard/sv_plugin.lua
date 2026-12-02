--[[
	SERVER ONLY. Builds each viewer's scoreboard. Nothing about an unknown person leaves here
	apart from their ping.
]]

local PLUGIN = PLUGIN
local board = ix.mafiaScoreboard

util.AddNetworkString("ixMafiaScoreboardRequest")
util.AddNetworkString("ixMafiaScoreboard")

local REQUEST_COOLDOWN = 0.5

-- Does viewer's character know target's character?
function board.Knows(viewer, target)
	if (viewer == target) then
		return true
	end

	local mine, theirs = viewer:GetCharacter(), target:GetCharacter()

	if (!theirs) then
		return false
	end

	if (board.IsPublicFaction(theirs:GetFaction())) then
		return true
	end

	if (!mine or !mine.DoesRecognize) then
		return false
	end

	return mine:DoesRecognize(theirs) == true
end

-- What a face looks like: the outfit plugin's saved look (rig plus worn parts), else the model.
local function Look(target, character)
	local look = character:GetData("outfitLook")

	if (istable(look) and isstring(look.rig) and target:GetModel() == look.rig) then
		return {rig = look.rig, parts = look.parts, skin = target:GetSkin()}
	end

	return {rig = target:GetModel(), parts = {}, skin = target:GetSkin()}
end

local function OrgLabel(viewerCharacter, character)
	local index = character:GetFaction()
	local faction = ix.faction.indices[index]

	if (!faction) then
		return nil
	end

	local own = viewerCharacter and viewerCharacter:GetFaction() == index

	if (!own and !board.IsPublicFaction(index)) then
		return nil
	end

	-- Citizens aren't an organisation worth a label.
	if (faction.isDefault and !ix.org.IsOrg(index) and !ix.org.IsFamily(index)) then
		return nil
	end

	local rank = ix.org.GetRankName(character)
	local color = faction.color

	return {
		text = rank and (rank .. "  ·  " .. faction.name) or faction.name,
		color = color and {color.r, color.g, color.b} or nil
	}
end

-- The list one viewer may see: you first, then people you know by name, then strangers.
function board.Build(viewer)
	local viewerCharacter = viewer:GetCharacter()
	local staff = viewer:IsAdmin()
	local you, known, strangers = {}, {}, {}
	local total = 0

	for _, target in ipairs(player.GetAll()) do
		total = total + 1

		local character = target:GetCharacter()

		if (character) then
			local row = {ping = target:Ping()}
			local bKnown = board.Knows(viewer, target)

			if (bKnown or staff) then
				row.name = character:GetName()
				row.look = Look(target, character)
				row.org = OrgLabel(viewerCharacter, character)
				row.stranger = !bKnown or nil -- staff view: shown, but marked as unknown in character
			end

			if (target == viewer) then
				row.you = true
				you[1] = row
			elseif (bKnown) then
				known[#known + 1] = row
			else
				strangers[#strangers + 1] = row
			end
		end
	end

	table.sort(known, function(a, b) return a.name:lower() < b.name:lower() end)

	-- Strangers in a fixed but meaningless order (staff: by name), so position gives nothing away.
	if (staff) then
		table.sort(strangers, function(a, b) return a.name:lower() < b.name:lower() end)
	else
		table.sort(strangers, function(a, b) return a.ping < b.ping end)
	end

	local rows = you

	for _, row in ipairs(known) do rows[#rows + 1] = row end
	for _, row in ipairs(strangers) do rows[#rows + 1] = row end

	return {total = total, rows = rows}
end

function board.Send(viewer)
	net.Start("ixMafiaScoreboard")
		net.WriteTable(board.Build(viewer))
	net.Send(viewer)
end

net.Receive("ixMafiaScoreboardRequest", function(length, client)
	if ((client.ixMafiaScoreboardNext or 0) > CurTime()) then
		return
	end

	client.ixMafiaScoreboardNext = CurTime() + REQUEST_COOLDOWN
	board.Send(client)
end)
