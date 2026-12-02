-- One piece of someone's look (a head, hands, a shirt...). Made and removed by sv_outfit.lua,
-- parented to a player or ragdoll and bonemerged onto its skeleton. Not solid, not saved.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Outfit part"
ENT.Spawnable = false
ENT.bNoPersist = true
ENT.RenderGroup = RENDERGROUP_BOTH -- hair and lashes are often translucent

function ENT:Initialize()
	if (SERVER) then
		self:SetSolid(SOLID_NONE)
		self:SetMoveType(MOVETYPE_NONE)
		self:AddEffects(bit.bor(EF_BONEMERGE, EF_BONEMERGE_FASTCULL, EF_PARENT_ANIMATES))
		self:SetLocalPos(vector_origin)
		self:SetLocalAngles(angle_zero)
		self:SetTransmitWithParent(true)
		self:DrawShadow(true)
	end
end

if (CLIENT) then
	-- Hidden when its wearer is: in your own first person, dead, or hidden (observer, fallen over).
	function ENT:Draw(flags)
		local parent = self:GetParent()

		if (IsValid(parent)) then
			if (parent:GetNoDraw()) then
				return
			end

			if (parent:IsPlayer() and (!parent:Alive() or (parent == LocalPlayer() and !parent:ShouldDrawLocalPlayer()))) then
				return
			end
		end

		self:DrawModel(flags)
	end

	function ENT:DrawTranslucent(flags)
		self:Draw(flags)
	end
end
