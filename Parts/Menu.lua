--[[
Menu: the game's own menu and bag buttons in the bottom right corner, which are off unless you want them. Their keys work
without them. When they are on, they have our background and stay where the game's Edit Mode has them.
]]

local _, UI = ...
local Style, Look, Parts = UI.Style, UI.Look, UI.Parts

UI.OnLogin(function()
	local part = Parts.New("menu")
	part.holder:Hide()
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

	-- Off, they wait in the holder, which is hidden: only faded, they would still take clicks. The game shows them again now
	-- and then, and gives the bags another parent after some of its full screens.
	local function Parent()
		return part:IsOn() and UIParent or part.holder
	end
	function part:Update()
		for i, frame in ipairs(self.fades) do
			if frame:GetParent() ~= Parent() then
				local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel()
				frame:SetParent(Parent())
				frame:SetFrameStrata(strata)
				frame:SetFrameLevel(level)
			end
			self.panels[i]:SetShown(self:HasPanel())
		end
	end
	for _, frame in ipairs(part.fades) do
		hooksecurefunc(frame, "SetParent", function(_, parent)
			if parent ~= Parent() then
				Parts.Apply("menu")
			end
		end)
	end
end)
