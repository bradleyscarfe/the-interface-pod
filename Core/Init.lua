--[[
Init: the addon's start-up and the ways its parts talk. Every other file builds on this.

	UI.OnLogin(function() end)              -- once, when the player is in the world: build frames here
	UI.On("UNIT_PET", callback)             -- a game event: callback(event, ...)
	UI.Listen("SETTINGS", callback)         -- a message between parts; UI.Tell("SETTINGS", ...) sends one
	UI.WhenSafe("bars", fn)                 -- now, or as soon as the fight ends: the game locks clickable frames in a fight

An error in one callback is reported to the game's error handler and the others carry on.
]]

local FOLDER, UI = ...
_G[FOLDER] = UI

UI.folder = FOLDER -- where the pictures and fonts are, and what every frame's name starts with
UI.title = C_AddOns.GetAddOnMetadata(FOLDER, "Title") -- the name the player reads: it is written only in the .toc
UI.issecret = issecretvalue or function() return false end

local events, messages, startup = {}, {}, {}
local waiting, waitingOrder = {}, {}
local driver = CreateFrame("Frame")

local function Run(callback, ...)
	local ok, err = pcall(callback, ...)
	if not ok then
		geterrorhandler()(err)
	end
end

function UI.On(event, callback)
	if not events[event] then
		events[event] = {}
		driver:RegisterEvent(event)
	end
	table.insert(events[event], callback)
end

driver:SetScript("OnEvent", function(_, event, ...)
	for _, callback in ipairs(events[event]) do
		Run(callback, event, ...)
	end
end)

function UI.Listen(message, callback)
	messages[message] = messages[message] or {}
	table.insert(messages[message], callback)
end

function UI.Tell(message, ...)
	for _, callback in ipairs(messages[message] or {}) do
		Run(callback, ...)
	end
end

function UI.OnLogin(callback)
	table.insert(startup, callback)
end

-- The key keeps one waiting job for each subject: asking twice in a fight runs the newest one once.
function UI.WhenSafe(key, job)
	if not InCombatLockdown() then
		waiting[key] = nil
		job()
		return
	end
	if not waiting[key] then
		waitingOrder[#waitingOrder + 1] = key
	end
	waiting[key] = job
end

UI.On("PLAYER_REGEN_ENABLED", function()
	local order = waitingOrder
	waitingOrder = {}
	for _, key in ipairs(order) do
		local job = waiting[key]
		waiting[key] = nil
		if job then
			Run(job)
		end
	end
end)

function UI.Print(text)
	DEFAULT_CHAT_FRAME:AddMessage(UI.title .. ": " .. text)
end

UI.On("PLAYER_LOGIN", function()
	UI.Settings.Load()
	for _, callback in ipairs(startup) do
		Run(callback)
	end
	UI.Tell("SETTINGS")
end)
