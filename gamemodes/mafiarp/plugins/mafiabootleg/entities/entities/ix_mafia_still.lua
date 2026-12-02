-- Moonshine still. Brewing runs on the server on a slow think (every 2 seconds), and the
-- client only draws the label from two networked numbers.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Moonshine Still"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Jars")
	self:NetworkVar("Int", 1, "OwnerID")
	self:NetworkVar("Float", 0, "BrewStart")
	self:NetworkVar("Float", 1, "BrewEnd")
end

if (SERVER) then
	local THINK_INTERVAL = 2

	function ENT:Initialize()
		self:SetModel("models/props_c17/furnitureboiler001a.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)
		self.health = 150
		self.placedAt = CurTime()

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end

		-- Work out the turf once; stills don't move.
		timer.Simple(0, function()
			if (IsValid(self) and ix.turf) then
				self.turf = ix.turf.FindAt(self:WorldSpaceCenter())
			end
		end)
	end

	function ENT:GetBrewTime()
		local seconds = ix.config.Get("mafiaStillBrewTime", 300)

		if (self.turf and self.ownerFaction and ix.turf.GetOwner(self.turf) == self.ownerFaction) then
			seconds = seconds * (1 - ix.config.Get("mafiaStillTurfBonus", 25) / 100)
		end

		return seconds
	end

	function ENT:StartBrew()
		self:SetBrewStart(CurTime())
		self:SetBrewEnd(CurTime() + self:GetBrewTime())
	end

	function ENT:Think()
		local maxJars = ix.config.Get("mafiaStillMaxJars", 4)

		if (self:GetJars() >= maxJars) then
			self:SetBrewEnd(0)
		elseif (self:GetBrewEnd() == 0) then
			self:StartBrew()
		elseif (CurTime() >= self:GetBrewEnd()) then
			self:SetJars(self:GetJars() + 1)
			self:EmitSound("ambient/water/drip" .. math.random(1, 4) .. ".wav", 60)

			if (self:GetJars() < maxJars) then
				self:StartBrew()
			else
				self:SetBrewEnd(0)
			end
		end

		self:NextThink(CurTime() + THINK_INTERVAL)
		return true
	end

	-- Puts up to `amount` items in the inventory; returns how many fit.
	local function GiveItems(inventory, uniqueID, amount)
		local given = 0

		for _ = 1, amount do
			if (!inventory:Add(uniqueID)) then
				break
			end

			given = given + 1
		end

		return given
	end

	function ENT:Use(client)
		local character = IsValid(client) and client:IsPlayer() and client:GetCharacter()

		if (!character or client:GetPos():DistToSqr(self:GetPos()) > 128 * 128) then
			return
		end

		if ((client.ixMafiaNextStillUse or 0) > CurTime()) then
			return
		end

		client.ixMafiaNextStillUse = CurTime() + 0.5

		-- Police raid.
		if (ix.org and ix.org.IsPolice(character:GetFaction())) then
			if (!ix.org.HasPerm(character, "raid")) then
				client:Notify("Your rank can't raid stills.")
				return
			end

			local reward = ix.config.Get("mafiaRaidReward", 150)

			-- No bounty for a still the officer set up (on any of their characters), or one
			-- that only just went down: otherwise buying and smashing stills is free money.
			if (self.ownerSteamID == client:SteamID64() or
				CurTime() - (self.placedAt or 0) < ix.config.Get("mafiaRaidMinAge", 180)) then
				reward = 0
			end

			if (reward > 0) then
				character:GiveMoney(reward)
			end

			ix.log.Add(client, "mafiaStill", "smashed a still.")
			client:Notify("You smashed the still." .. (reward > 0 and (" The city pays " .. ix.currency.Get(reward) .. ".") or ""))
			self:Smash()
			return
		end

		local inventory = character:GetInventory()

		-- Owner packing up.
		if (character:GetID() == self:GetOwnerID() and client:KeyDown(IN_WALK)) then
			if (!inventory:Add("still")) then
				client:Notify("You need room for the still.")
				return
			end

			local jars = self:GetJars()
			local given = GiveItems(inventory, "moonshine", jars)

			if (given < jars) then
				client:Notify((jars - given) .. " jars didn't fit and were left behind.")
			end

			self:Remove()
			return
		end

		local jars = self:GetJars()

		if (jars == 0) then
			local fraction = self:GetBrewEnd() > 0 and (CurTime() - self:GetBrewStart()) / (self:GetBrewEnd() - self:GetBrewStart()) or 0
			client:Notify("Nothing ready yet. The next jar is " .. math.floor(fraction * 100) .. "% done.")
			return
		end

		local given = GiveItems(inventory, "moonshine", jars)

		if (given == 0) then
			client:Notify("You have no room for a jar.")
			return
		end

		self:SetJars(jars - given)

		if (self:GetBrewEnd() == 0) then
			self:StartBrew()
		end

		if (character:GetID() != self:GetOwnerID()) then
			ix.log.Add(client, "mafiaStill", "took " .. given .. " jars from someone else's still.")
		end

		client:Notify("You took " .. given .. (given == 1 and " jar." or " jars."))
	end

	function ENT:Smash()
		local effect = EffectData()
		effect:SetOrigin(self:WorldSpaceCenter())
		effect:SetMagnitude(2)
		util.Effect("Sparks", effect)

		self:EmitSound("physics/metal/metal_box_break" .. math.random(1, 2) .. ".wav")
		self:Remove()
	end

	function ENT:OnTakeDamage(damageInfo)
		self.health = self.health - damageInfo:GetDamage()

		if (self.health <= 0 and !self.bSmashed) then
			self.bSmashed = true
			self:Smash()
		end
	end
else
	local labelDistance = 220 * 220

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		local jars = self:GetJars()
		local brewEnd, brewStart = self:GetBrewEnd(), self:GetBrewStart()
		local status

		if (brewEnd > 0) then
			local fraction = math.Clamp((CurTime() - brewStart) / math.max(brewEnd - brewStart, 1), 0, 1)
			status = "brewing " .. math.floor(fraction * 100) .. "%"
		else
			status = "full"
		end

		local position = self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 10)

		cam.Start3D2D(position, Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("STILL", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText(jars .. (jars == 1 and " jar" or " jars") .. "  ·  " .. status, "mafiaUI.Small", 0, 22, UI.colors.text, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
