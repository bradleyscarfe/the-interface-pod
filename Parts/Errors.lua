--[[
Errors: hides the red messages at the top of the screen, such as "Out of range" and "Not enough mana". The yellow ones, such as
the progress of a quest, stay. The game plays a red message's sound or voice as it shows it, so that is done here instead; the
game has its own option for the voice.
]]

local _, UI = ...
local AGAIN = 2.5 -- seconds that a message is there for in the game, which doesn't repeat its sound while it is

local played = {}

local function Sound(_, kind)
	local now = GetTime()
	if BLACK_LISTED_MESSAGE_TYPES[kind] or UIErrorsFrame:GetMessagesSuppressed() or now - (played[kind] or -AGAIN) < AGAIN then
		return
	end
	played[kind] = now
	local _, sound, voice = GetGameMessageInfo(kind)
	if voice then
		C_Sound.PlayVocalErrorSound(voice)
	elseif sound then
		PlaySound(sound)
	end
end

local hidden = false

local function Apply()
	local hide = not UI.Settings.Get("hud", "errors")
	if hide == hidden then
		return
	end
	hidden = hide
	if hide then
		UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
		UI.RegisterEvent("UI_ERROR_MESSAGE", Sound)
	else
		UI.UnregisterEvent("UI_ERROR_MESSAGE", Sound)
		UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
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
