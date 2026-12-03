-- A stove in a property's kitchen. Placed with /StoveCreate and saved by the food plugin.
-- E opens the recipe window for members of the owning faction; cooking happens in sv_cooking.lua.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Stove"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the food plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "PropertyID")
end

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_c17/furniturestove001a.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and client:GetCharacter() and ix.food.OpenStove) then
			ix.food.OpenStove(client, self)
		end
	end
else
	local labelDistance = 200 * 200

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 6), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("STOVE", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
