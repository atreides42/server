-- Zip ties (uniqueID "rope", kept so inventories carry over). Ties up the person you're looking at (plugins/mafialaw). Used up when it works.
ITEM.name = "Zip Ties"
ITEM.description = "A fistful of heavy nylon ties from the hardware store. Good for cables, and for people who won't sit still."
ITEM.model = "models/props_junk/garbage_bag001a.mdl" -- placeholder model
ITEM.category = "Tools"
ITEM.width = 1
ITEM.height = 1
ITEM.price = 60

ITEM.functions.TieUp = {
	name = "Tie up",
	icon = "icon16/link.png",
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player)
	end,
	OnRun = function(item)
		local client = item.player
		local id = item:GetID()

		if (!ix.law or !ix.law.TryTie) then
			return false
		end

		-- Look at someone first. The ties are only used up if the tying finishes.
		local bStarted, err = ix.law.TryTie(client, function()
			local rope = ix.item.instances[id]

			if (!rope or rope:GetOwner() != client) then
				return false
			end

			rope:Remove()
		end)

		if (!bStarted and err) then
			ix.org.Reply(client, err)
		end

		return false
	end
}
