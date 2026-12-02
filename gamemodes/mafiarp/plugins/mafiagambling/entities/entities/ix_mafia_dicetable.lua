-- A dice table. Placed with /DiceTableCreate and saved by the gambling plugin. Rolled from the C menu.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Dice Table"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the gambling plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_c17/FurnitureTable001a.mdl") -- placeholder model
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer()) then
			client:Notify("Dice. Press C while looking at the table to roll against the house.")
		end
	end
else
	local LABEL_DISTANCE = 250 * 250

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI

		if (!UI or EyePos():DistToSqr(self:GetPos()) > LABEL_DISTANCE) then
			return
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, 40), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("DICE", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText("C TO ROLL", "mafiaUI.Label", 0, 24, ColorAlpha(UI.colors.text, 150), TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
