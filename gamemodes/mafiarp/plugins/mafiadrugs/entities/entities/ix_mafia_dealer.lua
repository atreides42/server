-- Drug dealer NPC. Families order from him (E); everyone else gets the cold shoulder.
-- Placed with /DealerCreate and saved by the plugin, not Helix persistence.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Dealer"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true
ENT.AutomaticFrameAdvance = true
ENT.RenderGroup = RENDERGROUP_BOTH
ENT.npcModel = "models/humans/group02/male_04.mdl" -- placeholder model

function ENT:SetIdle()
	for index, name in ipairs(self:GetSequenceList()) do
		name = name:lower()

		if (name:find("idle") and name != "idlenoise") then
			return self:ResetSequence(index)
		end
	end
end

function ENT:Initialize()
	if (SERVER) then
		self:SetModel(self.npcModel)
		self:SetUseType(SIMPLE_USE)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-14, -14, 0), Vector(14, 14, 72))
		self:DrawShadow(true)
	end

	timer.Simple(1, function()
		if (IsValid(self)) then
			self:SetIdle()
		end
	end)
end

if (SERVER) then
	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter()
			and (client.ixMafiaNextNPC or 0) <= CurTime()) then
			client.ixMafiaNextNPC = CurTime() + 0.5
			ix.drugs.OpenDealer(client, self)
		end
	end

	-- Keeps the idle animation playing; nothing else runs here.
	function ENT:Think()
		self:NextThink(CurTime() + 0.2)
		return true
	end
else
	function ENT:Draw()
		self:DrawModel()
	end
end
