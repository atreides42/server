-- A property's deed sign: "For sale" or the owner's name. Placed with /PropertyCreate and saved by
-- the food plugin. E opens the property window; everything it does is decided in sv_properties.lua.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Property Deed"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the food plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "PropertyID")
	self:NetworkVar("Int", 1, "Price")
	self:NetworkVar("String", 0, "PropertyName")
	self:NetworkVar("String", 1, "OwnerName")
end

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_lab/clipboard.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter() and ix.food.OpenDeed) then
			ix.food.OpenDeed(client, self)
		end
	end
else
	local labelDistance = 300 * 300

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		local owner = self:GetOwnerName()

		cam.Start3D2D(self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 8), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText(self:GetPropertyName():utf8upper(), "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText(owner != "" and owner or ("For sale  ·  " .. UI.Money(self:GetPrice())), "mafiaUI.Small", 0, 22,
				owner != "" and UI.colors.text or UI.colors.muted, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
