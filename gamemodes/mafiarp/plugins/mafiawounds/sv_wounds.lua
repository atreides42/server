--[[
	SERVER ONLY. Downing, bleeding out and reviving.
	The restriction (no weapons or items) goes through the law plugin's bookkeeping, so cuffs,
	jail and being downed can overlap without one undoing another.
]]

local PLUGIN = PLUGIN

local function UpdateRestriction(client)
	if (ix.law and ix.law.UpdateRestriction) then
		ix.law.UpdateRestriction(client)
	elseif (ix.wounds.IsDowned(client) != client:IsRestricted()) then
		client:SetRestricted(ix.wounds.IsDowned(client), true)
	end
end

function ix.wounds.Down(client, attacker)
	client:SetNetVar("mafiaDowned", CurTime() + ix.config.Get("mafiaBleedTime", 60))
	client.ixMafiaDownedBy = IsValid(attacker) and attacker:IsPlayer() and attacker != client and attacker or nil
	UpdateRestriction(client)

	client:EmitSound("vo/npc/" .. (client:IsFemale() and "female01" or "male01") .. "/pain0" .. math.random(1, 9) .. ".wav", 70)
	client:Notify("You're down and bleeding. Someone with a bandage can patch you up, or press C to give up.")
end

function ix.wounds.Clear(client)
	if (!ix.wounds.IsDowned(client)) then
		return
	end

	client:SetNetVar("mafiaDowned", nil)
	client.ixMafiaDownedBy = nil
	UpdateRestriction(client)
end

-- Bleeding out or giving up: the death goes to whoever put them down.
function ix.wounds.Finish(client)
	if (!client:Alive()) then
		return
	end

	local killer = client.ixMafiaDownedBy
	client.ixMafiaFinishing = true

	if (IsValid(killer)) then
		local damage = DamageInfo()
		damage:SetDamage(client:Health() + 1000)
		damage:SetDamageType(DMG_DIRECT)
		damage:SetAttacker(killer)
		damage:SetInflictor(killer)
		client:TakeDamageInfo(damage)
	end

	if (client:Alive()) then
		client:Kill()
	end

	client.ixMafiaFinishing = nil
end

function PLUGIN:EntityTakeDamage(target, damage)
	if (!target:IsPlayer() or !target:GetCharacter() or !target:Alive()) then
		return
	end

	-- Already down: anything finishes them.
	if (ix.wounds.IsDowned(target)) then
		if (!target.ixMafiaFinishing and damage:GetDamage() > 0) then
			damage:SetDamage(target:Health() + 1000)
		end

		return
	end

	if (!ix.config.Get("mafiaDowned", true) or damage:GetDamage() < target:Health()) then
		return
	end

	-- Leave them on 1 health and put them down.
	damage:SetDamage(math.max(target:Health() - 1, 0))
	ix.wounds.Down(target, damage:GetAttacker())
end

function PLUGIN:PlayerDeath(client)
	if (!ix.wounds.IsDowned(client)) then
		return
	end

	-- The weapons the restriction stored died with them; don't hand them back.
	client.ixRestrictWeps = nil
	client:SetNetVar("mafiaDowned", nil)
	client.ixMafiaDownedBy = nil
	UpdateRestriction(client)
end

function PLUGIN:PlayerSpawn(client)
	if (ix.wounds.IsDowned(client)) then
		ix.wounds.Clear(client)
	end
end

function PLUGIN:PrePlayerLoadedCharacter(client)
	client:SetNetVar("mafiaDowned", nil)
	client.ixMafiaDownedBy = nil
end

function PLUGIN:CanPlayerUseCharacter(client)
	if (ix.wounds.IsDowned(client)) then
		return false, "Not while you're bleeding out."
	end
end

-- Reviving takes a bandage, used up only when the patching finishes.
function ix.wounds.TryRevive(client)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return "Not right now."
	end

	local target = ix.law and ix.law.GetLookTarget(client)

	if (!target or !ix.wounds.IsDowned(target)) then
		return "Look at someone who's down, up close."
	end

	if (!character:GetInventory():HasItem("bandage")) then
		return "You need a bandage to patch them up."
	end

	ix.law.TimedAction(client, target, ix.config.Get("mafiaReviveTime", 6), "Patching them up...", "Someone's helping you...", function()
		if (!ix.wounds.IsDowned(target) or client:GetCharacter() != character) then
			return
		end

		-- Dropped or handed over meanwhile: nothing to patch them with.
		local bandage = character:GetInventory():HasItem("bandage")

		if (!bandage) then
			client:Notify("You've got nothing left to patch them with.")
			return
		end

		bandage:Remove()
		ix.wounds.Clear(target)
		target:SetHealth(math.min(ix.config.Get("mafiaReviveHealth", 25), target:GetMaxHealth()))
		target:Notify("You're back on your feet. Barely.")
		client:Notify("You got " .. target:Name() .. " back up.")
	end)
end

function ix.wounds.GiveUp(client)
	if (!ix.wounds.IsDowned(client)) then
		return "You're not dying. Yet."
	end

	ix.wounds.Finish(client)
end

timer.Create("ixMafiaBleed", 1, 0, function()
	local now = CurTime()

	for _, client in player.Iterator() do
		local finish = client:GetNetVar("mafiaDowned")

		if (finish and now >= finish) then
			ix.wounds.Finish(client)
		end
	end
end)
