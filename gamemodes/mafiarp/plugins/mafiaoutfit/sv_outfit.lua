--[[
	SERVER ONLY. Works out what a character wears and puts it on them.

	Every part is a small server entity (ix_outfit_part) parented to the player with bonemerge, so
	it follows the rig's skeleton and animations exactly and the engine networks it to everyone:
	no client code decides what anyone looks like. The same parts go on Helix's fall-over ragdolls
	and on the body left behind after death.
]]

local PLUGIN = PLUGIN

local MAX_CORPSES = 24
local DEFAULT_VIEW_HANDS = {model = "models/weapons/c_arms_citizen.mdl", skin = 0, body = "0000000"}

-- Which worn items decide the first-person arms, in order (sleeves first, then the head's own).
local VIEW_HANDS_FROM = {"gloves", "jacket", "shirt"}

--[[ Working out the look ]]

-- Returns the look (rig model + ordered part list, saved for the character menu), the parts by
-- slot, and the worn items by slot. nil when the character doesn't use separate parts.
function ix.outfit.Resolve(character)
	local head = ix.outfit.GetHead(character)
	local rig = head and ix.outfit.rigs[head.rig]

	if (!rig or !rig.model) then
		return nil
	end

	local worn = {}
	local inventory = character:GetInventory()

	if (inventory) then
		for _, item in pairs(inventory:GetItems()) do
			if (item.isMafiaClothing and item:GetData("equip") and item.outfitRig == head.rig) then
				worn[item.outfitSlot] = item
			end
		end
	end

	local hidden = {}

	for _, item in pairs(worn) do
		for _, slot in ipairs(item.outfitHides or {}) do
			hidden[slot] = true
		end
	end

	local parts = {head = {model = head.model, skin = head.skin}}

	if (head.hands and !hidden.hands) then
		parts.hands = {model = head.hands, skin = head.skin}
	end

	for _, slot in ipairs(ix.outfit.slots) do
		if (!hidden[slot.id]) then
			local item = worn[slot.id]
			local default = rig.defaults[slot.id]

			if (item) then
				parts[slot.id] = {model = item.outfitModel, skin = item.outfitSkin, bodygroups = item.outfitBodygroups}
			elseif (default) then
				parts[slot.id] = {model = default.model, skin = default.skin, bodygroups = default.bodygroups}
			end
		end
	end

	local look = {rig = rig.model, parts = {}}

	local function Add(key)
		if (parts[key]) then
			parts[key].slot = key
			look.parts[#look.parts + 1] = parts[key]
		end
	end

	Add("head")
	Add("hands")

	for _, slot in ipairs(ix.outfit.slots) do
		Add(slot.id)
	end

	return look, parts, worn
end

--[[ Putting parts on an entity (a player, a ragdoll, a body) ]]

function ix.outfit.Strip(entity)
	if (!entity or !entity.ixOutfitParts) then
		return
	end

	for _, part in pairs(entity.ixOutfitParts) do
		if (IsValid(part)) then
			part:Remove()
		end
	end

	entity.ixOutfitParts = nil
end

-- parts: slot -> {model, skin, bodygroups}. Only what changed is touched, so swapping a shirt
-- doesn't flicker the head.
function ix.outfit.Dress(entity, parts)
	if (!entity.ixOutfitParts) then
		entity.ixOutfitParts = {}
		entity:CallOnRemove("ixOutfitParts", function(removed)
			ix.outfit.Strip(removed)
		end)
	end

	local store = entity.ixOutfitParts

	for key, part in pairs(store) do
		if (!parts[key] or !IsValid(part)) then
			if (IsValid(part)) then
				part:Remove()
			end

			store[key] = nil
		end
	end

	for key, info in pairs(parts) do
		local part = store[key]

		if (!IsValid(part)) then
			part = ents.Create("ix_outfit_part")
			part:SetModel(info.model)
			part:SetPos(entity:GetPos())
			part:SetAngles(entity:GetAngles())
			part:SetParent(entity)
			part:Spawn()
			store[key] = part
		elseif (part:GetModel() != info.model) then
			part:SetModel(info.model)
		end

		part:SetSkin(info.skin or 0)
		part:SetBodyGroups(info.bodygroups or "")
	end
end

local function SameLook(a, b)
	if (!istable(a) or !istable(b) or a.rig != b.rig or #a.parts != #b.parts) then
		return false
	end

	for i, part in ipairs(a.parts) do
		local other = b.parts[i]

		if (!istable(other) or other.model != part.model or other.skin != part.skin or other.bodygroups != part.bodygroups) then
			return false
		end
	end

	return true
end

-- Puts the character's current look on the player. Safe to call any time.
function ix.outfit.Refresh(client)
	if (!IsValid(client)) then
		return
	end

	local character = client:GetCharacter()
	local look, parts = nil, nil

	if (character) then
		look, parts = ix.outfit.Resolve(character)
	end

	if (!look) then
		ix.outfit.Strip(client)
		return
	end

	if (!SameLook(character:GetData("outfitLook"), look)) then
		character:SetData("outfitLook", look) -- the character menu draws slot cards from this
	end

	if (!client:Alive()) then
		return
	end

	if (client:GetModel() != look.rig) then
		client:SetModel(look.rig)
	end

	ix.outfit.Dress(client, parts)
	client:SetupHands()
end

--[[ Wearing and taking off ]]

local function Carrying(character, item)
	local inventory = character and character:GetInventory()

	return inventory != nil and item.invID == inventory:GetID()
end

function ix.outfit.Wear(client, item)
	local character = client:GetCharacter()

	if (!Carrying(character, item)) then
		return false
	end

	if (client:IsRestricted() or IsValid(client.ixRagdoll) or !client:Alive()) then
		client:NotifyLocalized("notNow")
		return false
	end

	local bFits, reason = ix.outfit.Fits(character, item)

	if (!bFits) then
		client:Notify(reason)
		return false
	end

	for _, other in pairs(character:GetInventory():GetItems()) do
		if (other != item and other.isMafiaClothing and other.outfitSlot == item.outfitSlot and other:GetData("equip")) then
			other:SetData("equip", nil)
		end
	end

	item:SetData("equip", true)
	ix.outfit.Refresh(client)

	return true
end

function ix.outfit.TakeOff(client, item, bQuiet)
	if (!item:GetData("equip")) then
		return false
	end

	item:SetData("equip", nil)

	if (IsValid(client)) then
		ix.outfit.Refresh(client)
	end

	return true
end

--[[ Hooks ]]

-- Helix sets the character's model in PlayerLoadout; dress them right after.
function PLUGIN:PostPlayerLoadout(client)
	ix.outfit.Refresh(client)
end

function PLUGIN:PlayerSpawn(client)
	client.ixOutfitCorpse = nil

	if (!client:GetCharacter()) then
		ix.outfit.Strip(client)
	end
end

function PLUGIN:PrePlayerLoadedCharacter(client, character, oldCharacter)
	ix.outfit.Strip(client)
end

function PLUGIN:PlayerDisconnected(client)
	ix.outfit.Strip(client)
end

-- Something else set a whole new model (an admin's /CharSetModel): take the parts off.
function PLUGIN:PlayerModelChanged(client, model)
	if (client.ixOutfitParts and isstring(model)) then
		local rig = ix.outfit.GetRig(client:GetCharacter())

		if (!rig or rig.model != model:lower()) then
			ix.outfit.Strip(client)
		end
	end
end

-- A worn item left the inventory for good (deleted, confiscated): redraw its owner.
function PLUGIN:InventoryItemRemoved(inventory, item)
	if (!item or !item.isMafiaClothing or !item:GetData("equip")) then
		return
	end

	local owner = inventory and inventory.GetOwner and inventory:GetOwner()

	if (IsValid(owner)) then
		timer.Simple(0, function()
			ix.outfit.Refresh(owner)
		end)
	end
end

function PLUGIN:OnCharacterCreated(client, character)
	local look = ix.outfit.BaseLook(ix.outfit.GetHead(character))

	if (look) then
		character:SetData("outfitLook", look)
	end
end

-- Falling over (Helix's ragdoll): the parts go on the ragdoll; the player is hidden meanwhile.
function PLUGIN:OnCharacterFallover(client, entity, bFallenOver)
	if (!bFallenOver or !IsValid(entity) or !client.ixOutfitParts) then
		return
	end

	local _, parts = ix.outfit.Resolve(client:GetCharacter())

	if (parts) then
		ix.outfit.Dress(entity, parts)
	end
end

--[[ Death: a dressed body instead of the engine's undressed client ragdoll ]]

local corpses = {}

local function AddCorpse(entity)
	corpses[#corpses + 1] = entity

	while (#corpses > MAX_CORPSES) do
		local oldest = table.remove(corpses, 1)

		if (IsValid(oldest)) then
			oldest:Remove()
		end
	end
end

function PLUGIN:DoPlayerDeath(client, attacker, damageInfo)
	local character = client:GetCharacter()
	local _, parts = nil, nil

	if (character and client.ixOutfitParts) then
		_, parts = ix.outfit.Resolve(character)
	end

	if (!parts) then
		return
	end

	local corpse = client:CreateServerRagdoll(true)
	local fallen = client.ixRagdoll

	-- Died while already on the ground: start the body from that ragdoll's pose.
	if (IsValid(fallen) and fallen:GetModel() == corpse:GetModel()) then
		for i = 0, math.min(corpse:GetPhysicsObjectCount(), fallen:GetPhysicsObjectCount()) - 1 do
			local from, to = fallen:GetPhysicsObjectNum(i), corpse:GetPhysicsObjectNum(i)

			if (IsValid(from) and IsValid(to)) then
				to:SetPos(from:GetPos())
				to:SetAngles(from:GetAngles())
				to:SetVelocity(from:GetVelocity())
			end
		end
	end

	ix.outfit.Dress(corpse, parts)
	ix.outfit.Strip(client)
	client.ixOutfitCorpse = true
	AddCorpse(corpse)

	timer.Simple(ix.config.Get("mafiaOutfitCorpseTime", 120), function()
		if (IsValid(corpse)) then
			corpse:Remove()
		end
	end)
end

function PLUGIN:ShouldSpawnClientRagdoll(client)
	if (client.ixOutfitCorpse) then
		return false
	end
end

--[[ First-person hands ]]

-- The c_arms a playermodel addon registered for the complete model a part came from.
local function HandsFor(source)
	if (!isstring(source) or !player_manager) then
		return nil
	end

	local name = player_manager.TranslateToPlayerModelName(source)
	local model = name and player_manager.TranslatePlayerModel(name)

	if (isstring(model) and model:lower() == source:lower()) then
		return player_manager.TranslatePlayerHands(name)
	end
end

function ix.outfit.ViewHands(client)
	local character = client:GetCharacter()
	local head = ix.outfit.GetHead(character)

	if (!head) then
		return nil
	end

	local _, _, worn = ix.outfit.Resolve(character)

	for _, slot in ipairs(VIEW_HANDS_FROM) do
		local item = worn and worn[slot]
		local hands = item and HandsFor(item.outfitSource)

		if (hands) then
			return hands
		end
	end

	local rig = ix.outfit.rigs[head.rig]

	return HandsFor(head.source) or (rig and rig.viewHands) or DEFAULT_VIEW_HANDS
end

function PLUGIN:PlayerSetHandsModel(client, hands)
	local info = ix.outfit.ViewHands(client)

	if (info) then
		hands:SetModel(info.model)
		hands:SetSkin(info.skin or 0)
		hands:SetBodyGroups(info.body or "0000000")

		return true
	end
end

--[[ Admin helpers ]]

function ix.outfit.AdminSetHead(character, headID)
	local head = ix.outfit.heads[headID]

	if (!head) then
		return "There's no head called \"" .. tostring(headID) .. "\". /OutfitList shows them."
	end

	if (!ix.outfit.CanUseHead(head, character:GetFaction())) then
		return "That head isn't available to " .. character:GetName() .. "'s faction, or its rig isn't registered."
	end

	character:SetHead(head.id)
	character:SetModel(ix.outfit.rigs[head.rig].model)

	local client = character:GetPlayer()

	if (IsValid(client) and client:GetCharacter() == character) then
		ix.outfit.Refresh(client)
	else
		character:SetData("outfitLook", ix.outfit.BaseLook(head))
	end

	return character:GetName() .. " now has the " .. head.name .. " head."
end

function ix.outfit.Summary()
	local lines = {}

	for id, rig in SortedPairs(ix.outfit.rigs) do
		local defaults = table.GetKeys(rig.defaults)
		table.sort(defaults)

		lines[#lines + 1] = "Rig " .. id .. ": " .. (rig.model or "NOT REGISTERED (only defaults point at it)") ..
			(#defaults > 0 and ("  ·  defaults: " .. table.concat(defaults, ", ")) or "")
	end

	for _, id in ipairs(ix.outfit.headOrder) do
		local head = ix.outfit.heads[id]
		lines[#lines + 1] = "Head " .. id .. ": " .. head.name .. " (" .. head.rig .. ")"
	end

	local count = table.Count(ix.outfit.clothing)
	lines[#lines + 1] = Schema.Count(count, "clothing item") .. "."

	return table.concat(lines, "\n")
end
