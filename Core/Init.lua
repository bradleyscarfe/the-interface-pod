--[[
Init: the addon joins The Pod, the addon with what my addons share. The Pod's Core/Addons.lua says what that gives UI: game
events, messages between parts, start-up, and waiting for the end of a fight. Every other file builds on this.

The message "SETTINGS" (part, key) says that something the player can change is different; without a part, everything is.
]]

local FOLDER, UI = ...
_G[FOLDER] = UI

ThePod.RegisterAddon(FOLDER, UI, { order = 10, tintLogo = true, onLoad = function() UI.Settings.Load() end })
UI.issecret = issecretvalue or function() return false end

-- Once every part has built its frames, they are all drawn as the settings say.
local start = UI.NewModule("Start")
function start:OnEnable()
	UI.SendMessage("SETTINGS")
end
