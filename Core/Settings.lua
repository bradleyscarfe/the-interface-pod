--[[
Settings: what the player can change, with what it is before they do. One table for each part of the HUD; the
"Edit HUD" window and the pages in The Pod's options (Options.lua) are built from it, so a new option needs a line here and the code that reads it, nothing else.

	UI.Settings.Get("player", "health")        UI.Settings.Set("player", "health", 24)   -- tells everyone "SETTINGS", part, key

Only what the player changed is saved, so a better default reaches everyone who has not touched it. Every part also
has on, scale, and its place (point, x, y); parts the game keeps in place itself are marked fixed.
]]

local _, UI = ...

local Settings = {}
UI.Settings = Settings

local ALWAYS, FIGHT, HOVER = "always", "fight", "hover"
local function switch(key, name, default) return { key = key, name = name, kind = "switch", default = default } end
local function slider(key, name, default, low, high, step, unit) return { key = key, name = name, kind = "slider", default = default, low = low, high = high, step = step or 1, unit = unit } end
local function choice(key, name, default, ...) return { key = key, name = name, kind = "choice", default = default, choices = { ... } } end
local function show(default) return choice("show", "Show", default, { ALWAYS, "Always" }, { FIGHT, "Fight or target" }, { HOVER, "On hover" }) end
local function number(default) return choice("number", "Health number", default, { "none", "None" }, { "value", "Value" }, { "both", "Value and total" }, { "percent", "Percentage" }) end
local function portrait(default) return choice("portrait", "Portrait", default, { "none", "None" }, { "square", "Square" }, { "round", "Round" }) end
local PANEL = switch("panel", "Background", true)

-- How large a part is, for those that can be moved.
Settings.SIZE = slider("scale", "Size", 100, 50, 200, 5, "%")

Settings.WHOLE = { key = "hud", name = "Whole HUD", options = {
	slider("glass", "Panel strength", 72, 0, 100, 4, "%"),
	switch("chatFade", "Fade chat when quiet", true),
} }

Settings.PARTS = {
	{ key = "player", name = "Player", on = true, point = "TOPLEFT", x = 24, y = -24, options = {
		show(FIGHT), slider("width", "Width", 280, 160, 480, 4), slider("health", "Health height", 24, 4, 48, 2), slider("power", "Power height", 16, 0, 32, 2),
		portrait("none"), switch("name", "Name", true), switch("level", "Level", true), number("both"), switch("powerNumber", "Power number", true),
		switch("classColour", "Class colour", true), switch("combo", "Combo points", true), PANEL } },
	{ key = "target", name = "Target", on = true, point = "TOPLEFT", x = 312, y = -24, options = {
		show(ALWAYS), slider("width", "Width", 280, 160, 480, 4), slider("health", "Health height", 24, 4, 48, 2), slider("power", "Power height", 16, 0, 32, 2),
		portrait("none"), switch("name", "Name", true), switch("level", "Level", true), number("percent"), switch("powerNumber", "Power number", true),
		switch("classColour", "Class colour", true), switch("debuffs", "Debuffs", true), switch("mine", "Only my debuffs", false), switch("buffs", "Buffs", true),
		slider("icon", "Buff size", 24, 16, 48, 2), PANEL } },
	{ key = "targettarget", name = "Target's target", on = true, point = "TOPLEFT", x = 600, y = -24, options = {
		show(ALWAYS), slider("width", "Width", 160, 100, 320, 4), slider("health", "Health height", 8, 4, 40, 2), number("percent"), switch("classColour", "Class colour", true), PANEL } },
	{ key = "focus", name = "Focus", on = true, point = "TOPLEFT", x = 600, y = -76, options = {
		show(ALWAYS), slider("width", "Width", 160, 100, 480, 4), slider("health", "Health height", 8, 4, 40, 2), number("percent"),
		switch("cast", "Cast bar", true), switch("classColour", "Class colour", true), PANEL } },
	{ key = "pet", name = "Pet", on = true, point = "TOPLEFT", x = 24, y = -306, options = {
		show(FIGHT), slider("width", "Width", 280, 100, 480, 4), slider("health", "Health height", 8, 4, 40, 2), slider("power", "Power height", 0, 0, 32, 2), number("percent"), PANEL } },
	{ key = "party", name = "Party", on = true, point = "TOPLEFT", x = 24, y = -362, options = {
		show(ALWAYS), slider("width", "Width", 200, 100, 360, 4), slider("health", "Health height", 8, 4, 48, 2), slider("power", "Power height", 4, 0, 24, 2), number("percent"),
		switch("classColour", "Class colour", true), switch("debuffs", "Debuffs", true), slider("icon", "Debuff size", 24, 16, 40, 2), PANEL } },
	{ key = "auras", name = "Buffs and debuffs", on = true, point = "TOPLEFT", x = 24, y = -116, options = {
		show(ALWAYS), switch("buffs", "Buffs", true), switch("debuffs", "Debuffs", true), slider("icon", "Icon size", 40, 20, 56, 2), slider("perRow", "Icons in a row", 6, 4, 20),
		slider("rows", "Rows of buffs", 2, 1, 4), switch("time", "Time left", true) } },
	{ key = "cast", name = "Your cast bar", on = true, point = "BOTTOM", x = 0, y = 224, options = {
		slider("width", "Width", 320, 160, 560, 4), slider("height", "Height", 24, 4, 40, 2), switch("icon", "Icon", true), switch("name", "Name", true), switch("time", "Time left", true), PANEL } },
	{ key = "targetcast", name = "Target's cast bar", on = true, point = "BOTTOM", x = 0, y = 272, options = {
		slider("width", "Width", 320, 160, 560, 4), slider("height", "Height", 24, 4, 40, 2), switch("icon", "Icon", true), switch("name", "Name", true), switch("time", "Time left", true), PANEL } },
	{ key = "bars", name = "Action bars", on = true, point = "BOTTOM", x = 0, y = 32, options = {
		show(FIGHT), slider("slot", "Slot size", 40, 24, 64, 2), slider("gap", "Gap", 4, 0, 16), slider("perRow", "Slots in a row", 12, 4, 12), switch("keys", "Keys", true),
		switch("names", "Macro names", false), switch("empty", "Empty slots", true), PANEL } },
	{ key = "sidebars", name = "Side bars", on = false, point = "RIGHT", x = -24, y = 0, options = {
		show(FIGHT), slider("slot", "Slot size", 40, 24, 64, 2), slider("gap", "Gap", 4, 0, 16), slider("perRow", "Slots in a row", 1, 1, 12), switch("keys", "Keys", true),
		switch("names", "Macro names", false), switch("empty", "Empty slots", true), PANEL } },
	{ key = "petbar", name = "Pet bar", on = true, point = "BOTTOM", x = 0, y = 180, options = {
		show(FIGHT), slider("slot", "Slot size", 24, 16, 56, 2), slider("gap", "Gap", 4, 0, 16), slider("perRow", "Slots in a row", 10, 1, 10), switch("keys", "Keys", false), PANEL } },
	{ key = "stance", name = "Stance bar", on = true, point = "BOTTOM", x = -312, y = 32, options = {
		show(FIGHT), slider("slot", "Slot size", 24, 16, 56, 2), slider("gap", "Gap", 4, 0, 16), slider("perRow", "Slots in a row", 2, 1, 10), switch("keys", "Keys", false), PANEL } },
	{ key = "plates", name = "Enemy health bars", on = true, fixed = true, options = {
		slider("width", "Width", 160, 80, 280, 4), slider("height", "Health height", 8, 4, 28, 2), switch("level", "Level", true), number("none"), switch("cast", "Cast bars", true),
		switch("debuffs", "My debuffs", true), slider("icon", "Debuff size", 24, 16, 40, 2), switch("friends", "Friendly names", true) } },
	{ key = "map", name = "Map", on = true, point = "TOPRIGHT", x = -24, y = -24, options = {
		slider("size", "Map size", 240, 140, 400, 4), switch("round", "Round", true), switch("zone", "Area name", true), switch("clock", "Clock", true), switch("coords", "Coordinates", false), PANEL } },
	{ key = "chat", name = "Chat", on = true, point = "BOTTOMLEFT", x = 24, y = 32, options = {
		slider("width", "Width", 480, 280, 900, 10), slider("height", "Height", 200, 80, 600, 10), PANEL } },
	{ key = "xp", name = "Experience", on = true, fixed = true, options = { slider("height", "Height", 4, 2, 16), switch("text", "Text", true) } },
	{ key = "menu", name = "Menu and bag buttons", on = true, fixed = true, options = { show(HOVER), PANEL } },
}

local parts = { hud = Settings.WHOLE }
for _, part in ipairs(Settings.PARTS) do
	parts[part.key] = part
end
for _, part in pairs(parts) do
	part.default = { on = part.on, point = part.point, x = part.x, y = part.y, scale = 100 }
	for _, option in ipairs(part.options) do
		part.default[option.key] = option.default
	end
end

local saved = {}

function Settings.Load()
	TheInterfacePodDB = type(TheInterfacePodDB) == "table" and TheInterfacePodDB or {}
	TheInterfacePodDB.version = 1
	TheInterfacePodDB.parts = type(TheInterfacePodDB.parts) == "table" and TheInterfacePodDB.parts or {}
	saved = TheInterfacePodDB.parts
	-- These two are The Pod's now, for all of the addons. What was chosen here goes on there.
	local hud = saved.hud or {}
	ThePod.AdoptSettings({ theme = hud.light and "light" or nil, motion = hud.motion })
end

function Settings.Get(part, key)
	local mine = saved[part]
	if mine and mine[key] ~= nil then
		return mine[key]
	end
	return parts[part].default[key]
end

function Settings.Part(key)
	return parts[key]
end

local function Store(part, key, value)
	saved[part] = saved[part] or {}
	if value == parts[part].default[key] then
		value = nil
	end
	saved[part][key] = value
	if not next(saved[part]) then
		saved[part] = nil
	end
end

function Settings.Set(part, key, value)
	if Settings.Get(part, key) ~= value then
		Store(part, key, value)
		UI.SendMessage("SETTINGS", part, key)
	end
end

function Settings.Place(part, point, x, y)
	Store(part, "point", point)
	Store(part, "x", x)
	Store(part, "y", y)
	UI.SendMessage("SETTINGS", part, "point")
end

-- Everything back to how it came, for one part or for all.
function Settings.Reset(part)
	if part then
		saved[part] = nil
	else
		wipe(saved)
	end
	UI.SendMessage("SETTINGS", part)
end

-- A copy to come back to: move mode takes one when it opens, and Cancel puts it back.
function Settings.Snapshot()
	return CopyTable(saved)
end

function Settings.Restore(copy)
	wipe(saved)
	for key, values in pairs(copy) do
		saved[key] = CopyTable(values)
	end
	UI.SendMessage("SETTINGS")
end
