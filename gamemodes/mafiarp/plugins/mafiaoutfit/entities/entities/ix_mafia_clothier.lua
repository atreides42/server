-- A clothing store clerk. Placed with /ClothierCreate and saved by the outfit plugin.
-- E opens the rack; buying happens in sv_store.lua.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Clothing store"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the outfit plugin instead
ENT.AutomaticFrameAdvance = true
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "ClerkName")
	self:NetworkVar("String", 1, "Line")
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
		self:SetModel("models/humans/group01/female_02.mdl")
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
	function ENT:Use(activator)
		if (IsValid(activator) and activator:IsPlayer() and activator:GetCharacter() and ix.outfit.OpenClothier) then
			ix.outfit.OpenClothier(activator, self)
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
			draw.SimpleText(self:GetClerkName():utf8upper(), "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText("Clothing  ·  Press E", "mafiaUI.Small", 0, 22, UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
