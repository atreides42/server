-- Picks door locks and handcuffs (plugins/mafiacrime). Look at a locked door or a cuffed person.
-- Can snap on a failed attempt. Contraband.
ITEM.name = "Lockpick Set"
ITEM.description = "A tension wrench and a few bent picks in a leather roll."
ITEM.model = "models/props_c17/tools_wrench01a.mdl" -- placeholder model
ITEM.category = "Tools"
ITEM.width = 1
ITEM.height = 1
ITEM.price = 150
ITEM.contraband = true

ITEM.functions.Pick = {
	name = "Pick a lock",
	icon = "icon16/key.png",
	OnCanRun = function(item)
		return !IsValid(item.entity) and IsValid(item.player)
	end,
	OnRun = function(item)
		if (ix.crime and ix.crime.TryLockpick) then
			ix.crime.TryLockpick(item.player, item:GetID())
		end

		return false
	end
}
