--[[
	CLIENT ONLY. Draws the creation menu fields. This file makes no decisions:
	it shows what the server sent and passes the player's picks back. The server checks everything.
]]

local function CreateSlider(parent, min, max, value)
	local slider = parent:Add("DNumSlider")
	slider:Dock(TOP)
	slider:SetTall(28)
	slider:SetMinMax(min, max)
	slider:SetDecimals(0)
	slider:SetValue(value)
	slider:SetText("")
	slider.Label:SetVisible(false)
	slider.TextArea:SetFont("ixMediumFont")
	slider.TextArea:SetTextColor(color_white)
	slider.TextArea:SetWide(48)

	return slider
end

-- Age slider
ix.char.vars.age.OnDisplay = function(self, container, payload)
	local minAge, maxAge = ix.config.Get("mafiaAgeMin", 18), ix.config.Get("mafiaAgeMax", 75)
	local start = math.Clamp(self.default, minAge, maxAge)

	local slider = CreateSlider(container, minAge, maxAge, start)
	slider.OnValueChanged = function(this, value)
		payload:Set("age", math.Round(value))
	end

	payload:Set("age", start)

	return slider
end

-- Dropdown grid (two columns). Choices come from the server.
ix.char.vars.mafiaBackground.OnDisplay = function(self, container, payload)
	local fields = ix.mafiaChar.choiceFields
	local choices = GetNetVar("mafiaChoices", {})
	local rowHeight, gap = 54, 8

	local grid = container:Add("Panel")
	grid:Dock(TOP)
	grid:SetTall(math.ceil(#fields / 2) * rowHeight)
	grid.cells = {}

	for i, info in ipairs(fields) do
		local cell = grid:Add("Panel")

		local label = cell:Add("DLabel")
		label:SetFont("ixMenuButtonLabelFont")
		label:SetText(info.label:utf8upper())
		label:SizeToContents()
		label:Dock(TOP)

		local combo = cell:Add("DComboBox")
		combo:Dock(FILL)
		combo:DockMargin(0, 2, 0, 0)
		combo:SetFont("ixMediumFont")
		combo:SetSortItems(false)
		combo:SetValue(payload[info.key] or L("mafiaSelect"))

		for _, option in ipairs(choices[info.key] or {}) do
			combo:AddChoice(option)
		end

		combo.OnSelect = function(this, index, value)
			payload:Set(info.key, value)
		end

		grid.cells[i] = cell
	end

	grid.PerformLayout = function(this, width, height)
		local cellWidth = (width - gap) / 2

		for i, cell in ipairs(this.cells) do
			cell:SetPos(((i - 1) % 2) * (cellWidth + gap), math.floor((i - 1) / 2) * rowHeight)
			cell:SetSize(cellWidth, rowHeight - 6)
		end
	end

	return grid
end

-- Stat sliders sharing one point pool (replaces Helix's +/- bars).
ix.char.vars.attributes.OnDisplay = function(self, container, payload)
	local pool = hook.Run("GetDefaultAttributePoints", LocalPlayer(), payload) or 10

	if (pool < 1) then
		return
	end

	local sliderMax = ix.config.Get("mafiaStatSliderMax", 10)

	local panel = container:Add("Panel")
	panel:Dock(TOP)

	local remaining = panel:Add("DLabel")
	remaining:SetFont("ixMenuButtonLabelFont")
	remaining:Dock(TOP)
	remaining:DockMargin(0, 0, 0, 8)

	local function UpdateRemaining(total)
		remaining:SetText(L("mafiaPointsLeft", pool - total))
		remaining:SizeToContents()
	end

	-- statOrder first, then any other attributes alphabetically
	local ordered, seen = {}, {}

	for _, key in ipairs(ix.mafiaChar.statOrder) do
		if (ix.attributes.list[key]) then
			ordered[#ordered + 1] = key
			seen[key] = true
		end
	end

	for key, _ in SortedPairsByMemberValue(ix.attributes.list, "name") do
		if (!seen[key]) then
			ordered[#ordered + 1] = key
		end
	end

	payload.attributes = {}

	local total, height = 0, 0

	for _, key in ipairs(ordered) do
		local attribute = ix.attributes.list[key]
		payload.attributes[key] = 0

		local name = panel:Add("DLabel")
		name:SetFont("ixMenuButtonLabelFont")
		name:SetText(L(attribute.name):utf8upper())
		name:SizeToContents()
		name:Dock(TOP)

		local description = panel:Add("DLabel")
		description:SetFont("ixSmallFont")
		description:SetText(L(attribute.description))
		description:SetTextColor(Color(200, 200, 200))
		description:SizeToContents()
		description:Dock(TOP)

		local slider = CreateSlider(panel, 0, math.min(attribute.maxValue or sliderMax, sliderMax), 0)
		slider:DockMargin(0, 0, 0, 10)
		slider:SetEnabled(!attribute.noStartBonus)

		slider.OnValueChanged = function(this, value)
			if (this.bClamping) then
				return
			end

			-- stop the slider at whatever is left in the pool
			local others = total - payload.attributes[key]
			local allowed = math.Clamp(math.Round(value), 0, pool - others)

			if (this:GetValue() != allowed) then
				this.bClamping = true
				this:SetValue(allowed)
				this.bClamping = nil
			end

			payload.attributes[key] = allowed
			total = others + allowed

			UpdateRemaining(total)
		end

		height = height + name:GetTall() + description:GetTall() + slider:GetTall() + 10
	end

	UpdateRemaining(total)
	panel:SetTall(height + remaining:GetTall() + 8)

	return panel
end

--[[
	Quick "did you fill it in?" checks, so players are told on the page they're on instead of
	being sent back to the start after the server rejects the character. These only catch blanks;
	the real checks (allowed options, limits) are still done by the server in sv_validation.lua.
]]

for _, info in ipairs(ix.mafiaChar.choiceFields) do
	ix.char.vars[info.key].OnValidate = function(self, value, payload, client)
		if (!isstring(value) or value == "") then
			return false, "invalid", info.label
		end
	end
end

do
	local nameVar = ix.char.vars.name
	local baseValidate = nameVar.OnValidate

	nameVar.OnValidate = function(self, value, payload, client)
		local results = {baseValidate(self, value, payload, client)}

		if (results[1] == false) then
			return unpack(results)
		end

		local name = isstring(results[1]) and results[1] or tostring(value or "")

		if (ix.config.Get("mafiaRequireFullName", true) and !name:find("%S+%s+%S+")) then
			return false, "mafiaNeedFullName"
		end

		return unpack(results)
	end
end
