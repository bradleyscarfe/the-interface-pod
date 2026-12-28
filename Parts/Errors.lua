--[[
Errors: hides the red messages at the top of the screen, such as "Out of range" and "Not enough mana". The yellow ones, such as
the progress of a quest, stay. The game plays a message's sound or voice only as it shows it, so those are gone as well.
]]

local _, UI = ...
local hidden = false

local function Apply()
	local hide = not UI.Settings.Get("hud", "errors")
	if hide ~= hidden then
		hidden = hide
		if hide then
			UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
		else
			UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
		end
	end
end

UI.OnLogin(function()
	Apply()
	-- Some macros turn the messages off and on again around a spell.
	hooksecurefunc(UIErrorsFrame, "RegisterEvent", function(self, event)
		if hidden and event == "UI_ERROR_MESSAGE" then
			self:UnregisterEvent(event)
		end
	end)
end)
UI.RegisterMessage("SETTINGS", function(_, part)
	if not part or part == "hud" then
		Apply()
	end
end)
