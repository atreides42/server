-- A shopkeeper families can shake down. Placed with /ShopkeeperCreate and saved by the racket
-- plugin. E opens their window; sv_racket.lua decides everything.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Shopkeeper"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the racket plugin instead
ENT.AutomaticFrameAdvance = true
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Protector")
	self:NetworkVar("String", 0, "ShopName")
end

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
		self:SetModel(self.model or "models/humans/group01/male_07.mdl")
		self:SetUseType(SIMPLE_USE)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_BBOX)
		self:SetCollisionBounds(Vector(-14, -14, 0), Vector(14, 14, 72))
	end

	timer.Simple(1, function()
		if (IsValid(self)) then
			self:SetIdle()
		end
	end)
end

if (SERVER) then
	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter() and ix.racket.Open) then
			ix.racket.Open(client, self)
		end
	end

	function ENT:Think()
		self:NextThink(CurTime() + 0.2)
		return true
	end
else
	local labelDistance = 240 * 240

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, 80), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText(self:GetShopName():utf8upper(), "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText("Press E to talk", "mafiaUI.Small", 0, 22, UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
