-- A business front: the till of a shop a family owns. Placed with /FrontCreate and saved by
-- the crime plugin. E opens its window; everything it does is decided in sv_fronts.lua.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Business Front"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the crime plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "OwnerFaction")
	self:NetworkVar("Int", 1, "Price")
	self:NetworkVar("String", 0, "FrontName")
end

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_c17/cashregister01a.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end

		self.heat = self.heat or 0
		self.washed = self.washed or {}
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter() and ix.crime.OpenFront) then
			ix.crime.OpenFront(client, self)
		end
	end
else
	local labelDistance = 260 * 260

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		local owner = ix.faction.indices[self:GetOwnerFaction()]

		cam.Start3D2D(self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 8), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText(self:GetFrontName():utf8upper(), "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText(owner and owner.name or ("For sale  ·  " .. UI.Money(self:GetPrice())), "mafiaUI.Small", 0, 22,
				owner and owner.color or UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
