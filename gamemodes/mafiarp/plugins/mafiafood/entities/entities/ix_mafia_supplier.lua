-- A supplier NPC who sells ingredients to people running a kitchen. Placed with /SupplierCreate
-- and saved by the food plugin. E opens their price list; buying happens in sv_supply.lua.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Supplier"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the food plugin instead
ENT.AutomaticFrameAdvance = true
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "SupplierName")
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
		self:SetModel("models/humans/group02/male_04.mdl")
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
		if (IsValid(activator) and activator:IsPlayer() and activator:GetCharacter() and ix.food.OpenSupplier) then
			ix.food.OpenSupplier(activator, self)
		end
	end

	-- Keeps the idle animation playing; nothing else runs here.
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
			draw.SimpleText(self:GetSupplierName():utf8upper(), "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText("Wholesale  ·  Press E", "mafiaUI.Small", 0, 22, UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
