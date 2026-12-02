-- A family's stash. Placed with /StashCreate <family> and saved by the stash plugin.
-- Only members of the owning family see a label; to everyone else it's just a crate.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Stash"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true -- saved by the stash plugin instead
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Family")
end

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_junk/wood_crate002a.mdl") -- placeholder model
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (IsValid(client) and client:IsPlayer() and ix.stash.Use) then
			ix.stash.Use(client, self)
		end
	end
else
	local LABEL_DISTANCE = 200 * 200

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI
		local character = LocalPlayer():GetCharacter()

		if (!UI or !character or character:GetFaction() != self:GetFamily() or
			EyePos():DistToSqr(self:GetPos()) > LABEL_DISTANCE) then
			return
		end

		cam.Start3D2D(self:GetPos() + Vector(0, 0, 50), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("STASH", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
