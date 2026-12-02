--[[
	The outfit registry. Shared because Helix items have to exist on both sides, but it is
	plain data: nothing here decides anything for a player.

	tools/outfit writes calls to these into parts/sh_<model>.lua. You can also write them by hand.

	ix.outfit.RegisterRig(id, data)
	  The invisible player model everything is bonemerged onto. One per body type.
	    model      "models/mafiarp/rig/male.mdl"
	    gender     "Male" (matched against the Gender dropdown; leave out to allow any)
	    viewHands  optional {model = "models/weapons/c_arms_citizen.mdl", skin = 0} for first person

	ix.outfit.RegisterHead(id, data)
	  A face players pick in character creation. Saved on the character as its id.
	    name       shown in the menu
	    rig        rig id it was cut for
	    model      the head part (head, hair, neck)
	    hands      the hands part cut from the same model, so skin tone matches
	    skin       optional skin number on the head and hands
	    gender     optional, defaults to the rig's
	    factions   optional {"citizen", "family"}: only these factions can pick it
	    source     optional, the complete model it came from (used for first-person hands)

	ix.outfit.RegisterDefault(rig, slot, data)
	  What shows in a slot with nothing worn there (an undershirt, plain trousers, socks).
	  Free, not an item, can't be taken off. Slots without a default show nothing.
	    model, skin, bodygroups

	ix.outfit.RegisterClothing(id, data)
	  A clothing item. Creates the Helix item "outfit_<id>". Don't rename the id once people
	  own it: the item id is what's saved in their inventory.
	    name, description
	    slot       one of the slot ids below
	    rig        rig id it fits
	    model      the part model
	    skin, bodygroups   optional
	    price      what clothing stores charge (before mafiaClothierPricePercent)
	    hides      optional {"shirt"}: slots not drawn while this is worn (a suit jacket that
	               already has its own shirt front, gloves that cover the hands)
	    lines      optional {"tailor", "budget"}: only stores with one of these lines sell it.
	               Leave out and every store sells it.
	    source     optional, the complete model it came from (used for first-person sleeves)
	    icon       optional model for the inventory icon and the dropped item (defaults to the part)
]]

ix.outfit.rigs = ix.outfit.rigs or {}
ix.outfit.heads = ix.outfit.heads or {}
ix.outfit.headOrder = ix.outfit.headOrder or {}
ix.outfit.clothing = ix.outfit.clothing or {}

-- Clothing slots. One item per slot at a time. "group" is the item category players see
-- (inventory and stores); accessories share a group but each kind has its own slot, so you
-- can wear a hat, glasses and a watch together.
ix.outfit.slots = {
	{id = "shirt", group = "Shirts", label = "Shirt"},
	{id = "pants", group = "Pants", label = "Pants"},
	{id = "shoes", group = "Shoes", label = "Shoes"},
	{id = "jacket", group = "Jackets", label = "Jacket"},
	{id = "hat", group = "Accessories", label = "Hat"},
	{id = "eyewear", group = "Accessories", label = "Glasses"},
	{id = "neck", group = "Accessories", label = "Tie or scarf"},
	{id = "gloves", group = "Accessories", label = "Gloves"},
	{id = "wrist", group = "Accessories", label = "Watch or bracelet"},
	{id = "accessory", group = "Accessories", label = "Accessory"}
}

-- The two parts every dressed character has, besides the clothing slots.
ix.outfit.bodySlots = {"head", "hands"}

ix.outfit.slotIndex = {}

for i, slot in ipairs(ix.outfit.slots) do
	ix.outfit.slotIndex[slot.id] = slot
	slot.order = i
end

local function Lower(value)
	return isstring(value) and value:lower() or nil
end

function ix.outfit.RegisterRig(id, data)
	assert(isstring(id) and isstring(data.model), "ix.outfit.RegisterRig needs an id and a model")

	data.id = id
	data.model = data.model:lower()
	data.defaults = (ix.outfit.rigs[id] and ix.outfit.rigs[id].defaults) or data.defaults or {}
	ix.outfit.rigs[id] = data

	return data
end

function ix.outfit.RegisterDefault(rigID, slot, data)
	assert(ix.outfit.slotIndex[slot], "ix.outfit.RegisterDefault: unknown slot " .. tostring(slot))

	-- Rigs and defaults can be registered in any file order.
	local rig = ix.outfit.rigs[rigID]

	if (!rig) then
		rig = {id = rigID, defaults = {}, bPending = true}
		ix.outfit.rigs[rigID] = rig
	end

	rig.defaults[slot] = {model = Lower(data.model), skin = data.skin, bodygroups = data.bodygroups}
end

function ix.outfit.RegisterHead(id, data)
	assert(isstring(id) and isstring(data.model) and isstring(data.rig), "ix.outfit.RegisterHead needs an id, a model and a rig")

	data.id = id
	data.model = data.model:lower()
	data.hands = Lower(data.hands)
	data.name = data.name or id

	if (!ix.outfit.heads[id]) then
		ix.outfit.headOrder[#ix.outfit.headOrder + 1] = id
	end

	ix.outfit.heads[id] = data

	return data
end

function ix.outfit.RegisterClothing(id, data)
	local slot = ix.outfit.slotIndex[data.slot]

	assert(isstring(id) and slot and isstring(data.model) and isstring(data.rig),
		"ix.outfit.RegisterClothing(" .. tostring(id) .. ") needs a known slot, a model and a rig")

	local uniqueID = "outfit_" .. id:lower()
	local ITEM = ix.item.Register(uniqueID, "base_mafiaclothing", false, nil, true)

	ITEM.name = data.name or id
	ITEM.description = data.description or "Something to wear."
	ITEM.category = slot.group
	ITEM.model = Lower(data.icon) or data.model:lower()
	ITEM.price = data.price or 0
	ITEM.outfitSlot = slot.id
	ITEM.outfitRig = data.rig
	ITEM.outfitModel = data.model:lower()
	ITEM.outfitSkin = data.skin
	ITEM.outfitBodygroups = data.bodygroups
	ITEM.outfitHides = data.hides or {}
	ITEM.outfitLines = data.lines
	ITEM.outfitSource = Lower(data.source)

	ix.outfit.clothing[uniqueID] = ITEM

	return ITEM
end

--[[ Lookups used by both sides ]]

function ix.outfit.GetHead(character)
	local id = character and character.GetHead and character:GetHead()

	return id and ix.outfit.heads[id] or nil
end

function ix.outfit.GetRig(character)
	local head = ix.outfit.GetHead(character)

	return head and ix.outfit.rigs[head.rig] or nil
end

function ix.outfit.HeadGender(head)
	local rig = ix.outfit.rigs[head.rig]

	return head.gender or (rig and rig.gender)
end

-- Does this faction pick heads (true) or complete models (false)?
function ix.outfit.UsesHeads(factionIndex)
	local faction = ix.faction.indices[factionIndex]

	if (!faction or faction.outfitHeads == false) then
		return false
	end

	for _, id in ipairs(ix.outfit.headOrder) do
		if (ix.outfit.CanUseHead(ix.outfit.heads[id], factionIndex)) then
			return true
		end
	end

	return false
end

-- gender is the Gender dropdown's value; leave it out to skip that check.
function ix.outfit.CanUseHead(head, factionIndex, gender)
	if (!head or !ix.outfit.rigs[head.rig] or !ix.outfit.rigs[head.rig].model) then
		return false
	end

	if (head.factions) then
		local faction = ix.faction.indices[factionIndex]

		if (!faction or !table.HasValue(head.factions, faction.uniqueID)) then
			return false
		end
	end

	local headGender = ix.outfit.HeadGender(head)

	if (isstring(gender) and gender != "" and isstring(headGender) and headGender:lower() != gender:lower()) then
		return false
	end

	return true
end

-- Heads to offer in character creation, in registration order.
function ix.outfit.HeadsFor(factionIndex, gender)
	local list = {}

	for _, id in ipairs(ix.outfit.headOrder) do
		local head = ix.outfit.heads[id]

		if (ix.outfit.CanUseHead(head, factionIndex, gender)) then
			list[#list + 1] = head
		end
	end

	return list
end

-- What a freshly made character with this head looks like: the head, hands and the rig's defaults.
function ix.outfit.BaseLook(head)
	local rig = head and ix.outfit.rigs[head.rig]

	if (!rig) then
		return nil
	end

	local parts = {{model = head.model, skin = head.skin, slot = "head"}}

	if (head.hands) then
		parts[#parts + 1] = {model = head.hands, skin = head.skin, slot = "hands"}
	end

	for _, slot in ipairs(ix.outfit.slots) do
		local default = rig.defaults[slot.id]

		if (default) then
			parts[#parts + 1] = {model = default.model, skin = default.skin, bodygroups = default.bodygroups, slot = slot.id}
		end
	end

	return {rig = rig.model, parts = parts}
end

-- Can this character wear this item at all? Shared so the inventory only offers "Wear" when it can.
function ix.outfit.Fits(character, item)
	local head = ix.outfit.GetHead(character)

	if (!head) then
		return false, "Your character doesn't wear separate clothes."
	end

	if (item.outfitRig != head.rig) then
		return false, "That doesn't fit you."
	end

	return true
end
