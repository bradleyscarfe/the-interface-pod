--[[
Menu: the game's own menu and bag buttons in the bottom right corner, on our background. They stay where the game's
Edit Mode has them.
]]

local _, UI = ...
local Style, Look, Parts = UI.Style, UI.Look, UI.Parts

UI.OnLogin(function()
	local part = Parts.New("menu")
	part.panels = {}
	for _, frame in ipairs({ MicroMenuContainer, BagsBar }) do
		table.insert(part.fades, frame)
		local panel = Style.Panel(frame)
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", -Look.gap, Look.gap)
		panel:SetPoint("BOTTOMRIGHT", Look.gap, -Look.gap)
		panel:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
		table.insert(part.panels, panel)
	end
	part.hoverFrames = part.fades
	function part:Update()
		for _, panel in ipairs(self.panels) do
			panel:SetShown(self:HasPanel())
		end
	end
end)
