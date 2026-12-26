--[[
Options: the HUD's pages in The Pod's options menu (/pod), built from the list in Settings. They change the same settings as
the "Edit HUD" window does; where the parts are is only changed there.
]]

local _, UI = ...
local Settings = UI.Settings

local PAGES = {
	{ key = "frames", title = "Frames", icon = "columns", parts = { "player", "target", "targettarget", "focus", "pet", "party", "plates" } },
	{ key = "casts", title = "Casts and auras", icon = "automation", parts = { "cast", "targetcast", "auras" } },
	{ key = "bars", title = "Action bars", icon = "use", parts = { "bars", "sidebars", "petbar", "stance", "menu" } },
	{ key = "map", title = "Map and chat", icon = "map", parts = { "map", "chat", "xp" } },
}
local TYPES = { switch = "toggle", slider = "slider", choice = "choice" }

local function Setting(part, option, shown)
	return { type = TYPES[option.kind], label = option.name, values = option.choices, low = option.low, high = option.high, step = option.step, unit = option.unit, shown = shown,
		get = function() return Settings.Get(part, option.key) end, set = function(value) Settings.Set(part, option.key, value) end }
end

local function AddPart(list, part)
	local function isOn() return Settings.Get(part.key, "on") end
	list[#list + 1] = { type = "heading", label = part.name, fold = true, folded = #list > 0 }
	list[#list + 1] = Setting(part.key, { key = "on", name = "On the screen", kind = "switch" })
	if part.point then
		list[#list + 1] = Setting(part.key, Settings.SIZE, isOn)
	end
	for _, option in ipairs(part.options) do
		list[#list + 1] = Setting(part.key, option, isOn)
	end
	list[#list + 1] = { type = "button", label = "As it came", note = part.point and "Its place on the screen too." or nil, text = "Reset", onClick = function() Settings.Reset(part.key) end }
end

local whole = { { type = "button", label = "Edit HUD", note = "Drag the parts to where you want them, and change their size. Also /hud.", text = "Edit", onClick = function()
	if not UI.editing then
		UI.ToggleEdit()
	end
	if UI.editing then
		ThePodOptions:Hide()
	end
end } }
for _, option in ipairs(Settings.WHOLE.options) do
	whole[#whole + 1] = Setting("hud", option)
end
UI.AddPage({ key = "hud", title = "Whole HUD", icon = "general", refreshOn = { "SETTINGS" }, settings = whole })

for _, page in ipairs(PAGES) do
	local settings = {}
	for _, key in ipairs(page.parts) do
		AddPart(settings, Settings.Part(key))
	end
	UI.AddPage({ key = page.key, title = page.title, icon = page.icon, refreshOn = { "SETTINGS" }, settings = settings })
end
