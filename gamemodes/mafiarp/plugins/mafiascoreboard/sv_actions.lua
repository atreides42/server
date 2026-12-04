--[[
	SERVER ONLY. Introducing yourself from the C menu (see schema/sh_interact.lua). Look at
	someone and they learn your name; with nobody in front of you, everyone within talking
	distance does. It's Helix's recognition underneath, so the Tab list, chat names and name
	tags all follow. Without the recognition plugin these lines don't show.
]]

local board = ix.mafiaScoreboard

-- Teaches listener's character who speaker is. True if they didn't know before.
function board.Introduce(speaker, listener)
	local mine, theirs = speaker:GetCharacter(), IsValid(listener) and listener:GetCharacter()

	if (!mine or !theirs or listener == speaker or !theirs.Recognize or !theirs:Recognize(mine:GetID())) then
		return false
	end

	listener:Notify(mine:GetName() .. " introduces themselves.")
	hook.Run("CharacterRecognized", speaker, mine:GetID())

	return true
end

local function Strangers(client)
	local mine = client:GetCharacter()
	local range = ix.config.Get("chatRange", 280)
	local list = {}

	for _, other in player.Iterator() do
		local theirs = other:GetCharacter()

		if (other != client and theirs and theirs.Recognize and other:Alive()
			and !theirs:DoesRecognize(mine)
			and other:GetPos():DistToSqr(client:GetPos()) <= range * range) then
			list[#list + 1] = other
		end
	end

	return list
end

ix.interact.Add("introduce", {
	target = "player",
	order = 10,
	label = "Introduce yourself",
	Show = function(client, target)
		local theirs = target:GetCharacter()

		return theirs.Recognize != nil and !theirs:DoesRecognize(client:GetCharacter())
	end,
	Run = function(client, target)
		if (!board.Introduce(client, target)) then
			return "They already know who you are."
		end

		return "You introduce yourself."
	end
})

ix.interact.Add("introduceAll", {
	target = "self",
	section = "Notes",
	order = 5,
	label = "Introduce yourself to everyone nearby",
	Show = function(client) return #Strangers(client) > 0 end,
	Run = function(client)
		local count = 0

		for _, other in ipairs(Strangers(client)) do
			if (board.Introduce(client, other)) then
				count = count + 1
			end
		end

		if (count == 0) then
			return "Everyone here already knows you."
		end

		return "You introduce yourself to " .. Schema.Count(count, "person", "people") .. "."
	end
})
