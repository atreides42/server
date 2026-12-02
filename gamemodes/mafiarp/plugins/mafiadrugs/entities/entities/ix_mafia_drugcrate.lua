-- A dropped-off drug order. E takes what fits (anyone can: it's worth hijacking); police with
-- "raid" seize it. Removed by the plugin once it's empty or nobody came for it in time.
-- Only the character who ordered it sees a label.
AddCSLuaFile()

ENT.Type = "anim"
ENT.PrintName = "Package"
ENT.Category = "MafiaRP"
ENT.Spawnable = false
ENT.bNoPersist = true
ENT.RenderGroup = RENDERGROUP_BOTH

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "Drug")
	self:NetworkVar("Int", 0, "Units")
	self:NetworkVar("Int", 1, "OwnerID")
end

if (SERVER) then
	function ENT:Initialize()
		self:SetModel("models/props_junk/cardboard_box001a.mdl") -- placeholder model
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
		end
	end

	function ENT:Use(client)
		if (!IsValid(client) or !client:IsPlayer() or (client.ixMafiaNextCrate or 0) > CurTime()) then
			return
		end

		client.ixMafiaNextCrate = CurTime() + 0.5

		local result = ix.drugs.UseCrate(client, self)

		if (isstring(result)) then
			client:Notify(result)
		end
	end
else
	local labelDistance = 200 * 200

	function ENT:Draw()
		self:DrawModel()
	end

	function ENT:DrawTranslucent()
		local UI = ix.mafiaUI
		local character = LocalPlayer():GetCharacter()

		if (!UI or !character or character:GetID() != self:GetOwnerID()
			or EyePos():DistToSqr(self:GetPos()) > labelDistance) then
			return
		end

		local item = ix.item.list[self:GetDrug()]

		cam.Start3D2D(self:GetPos() + Vector(0, 0, self:OBBMaxs().z + 10), Angle(0, EyeAngles().y - 90, 90), 0.08)
			draw.SimpleText("YOUR PACKAGE", "mafiaUI.Label", 0, 0, UI.colors.accent, TEXT_ALIGN_CENTER)
			draw.SimpleText(self:GetUnits() .. "x " .. (item and item.name or "?"), "mafiaUI.Small", 0, 22, UI.colors.text, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
