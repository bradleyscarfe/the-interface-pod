--[[
Settings: what the player can change, with what it is before they do. One table for each part of the HUD; the
"Edit HUD" window and the pages in The Pod's options (Options.lua) are built from it, so a new option needs a line here and the code that reads it, nothing else.

	UI.Settings.Get("player", "health")        UI.Settings.Set("player", "health", 24)   -- tells everyone "SETTINGS", part, key

Only what the player changed is saved, so a better default reaches everyone who has not touched it. Every part also
has on, scale, and its place (point, x, y); parts the game keeps in place itself are marked fixed. The parts of the new
design are marked pixels: their sizes and places are in pixels of a screen 1440 high (Look.Pixel), as the design gives them.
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
local function numbers(name) return choice("numbers", name or "Health and power numbers", "hover", { "hover", "On hover" }, { "always", "Always" }, { "never", "Never" }) end
local PANEL = switch("panel", "Background", true)
local function slots(when, size, perRow)
	return { show(when), slider("slot", "Slot size", size, 24, 64, 2), slider("gap", "Gap", 4, 0, 16), slider("perRow", "Slots in a row", perRow, 1, 12), switch("keys", "Keys", true),
		switch("names", "Macro names", false), switch("empty", "Empty slots", true), PANEL }
end

-- How large a part is, for those that can be moved.
Settings.SIZE = slider("scale", "Size", 100, 50, 200, 5, "%")

Settings.WHOLE = { key = "hud", name = "Whole HUD", options = {
	switch("chatFade", "Fade chat when quiet", true), switch("errors", "Red error messages", false), switch("combatText", "Scrolling combat text", false),
} }

Settings.PARTS = {
	{ key = "player", name = "Player", on = true, pixels = true, point = "BOTTOM", x = -314, y = 316, options = {
		show(FIGHT), slider("width", "Width", 288, 220, 480, 4), slider("health", "Health height", 32, 20, 60, 2), slider("power", "Power height", 12, 0, 24, 2),
		numbers(), switch("portrait", "Portrait", true), switch("name", "Name", true), switch("level", "Level", true), switch("cast", "Cast bar", true), switch("combo", "Combo points", true) } },
	{ key = "target", name = "Target", on = true, pixels = true, point = "BOTTOM", x = 314, y = 316, options = {
		show(ALWAYS), slider("width", "Width", 288, 220, 480, 4), slider("health", "Health height", 32, 20, 60, 2), slider("power", "Power height", 12, 0, 24, 2),
		numbers(), switch("portrait", "Portrait", true), switch("name", "Name", true), switch("level", "Level", true), switch("cast", "Cast bar", true), switch("dragon", "Dragon for elites", true),
		switch("debuffs", "Debuffs", true), switch("mine", "Only my debuffs", false), switch("buffs", "Buffs", true), slider("icon", "Buff size", 32, 16, 48, 2) } },
	{ key = "targettarget", name = "Target's target", on = true, pixels = true, point = "BOTTOM", x = 368, y = 250, options = {
		show(ALWAYS), slider("width", "Width", 180, 140, 320, 4), slider("health", "Health height", 14, 10, 40, 2), slider("power", "Power height", 6, 0, 16, 2),
		numbers("Health number"), switch("portrait", "Portrait", true), switch("name", "Name", true) } },
	{ key = "focus", name = "Focus", on = true, point = "TOPLEFT", x = 600, y = -76, options = {
		show(ALWAYS), slider("width", "Width", 160, 100, 480, 4), slider("health", "Health height", 8, 4, 40, 2), number("percent"),
		switch("cast", "Cast bar", true), switch("classColour", "Class colour", true), PANEL } },
	{ key = "pet", name = "Pet", on = true, pixels = true, point = "BOTTOM", x = -368, y = 250, options = {
		show(FIGHT), slider("width", "Width", 180, 140, 320, 4), slider("health", "Health height", 14, 10, 40, 2), slider("power", "Power height", 6, 0, 16, 2),
		numbers("Health number"), switch("portrait", "Portrait", true), switch("name", "Name", true), switch("level", "Level", true), switch("mood", "Mood", true) } },
	{ key = "party", name = "Party", on = true, point = "TOPLEFT", x = 24, y = -362, options = {
		show(ALWAYS), slider("width", "Width", 200, 100, 360, 4), slider("health", "Health height", 8, 4, 48, 2), slider("power", "Power height", 4, 0, 24, 2), number("percent"),
		switch("classColour", "Class colour", true), switch("debuffs", "Debuffs", true), slider("icon", "Debuff size", 24, 16, 40, 2), PANEL } },
	{ key = "auras", name = "Buffs and debuffs", on = true, pixels = true, point = "TOPRIGHT", x = -296, y = -42, options = {
		show(ALWAYS), switch("buffs", "Buffs", true), switch("debuffs", "Debuffs", true), slider("icon", "Icon size", 32, 16, 56, 2), slider("perRow", "Icons in a row", 10, 3, 20),
		switch("time", "Time left", true) } },
	{ key = "bars", name = "Action bars 1 and 2", on = true, pixels = true, point = "BOTTOM", x = 0, y = 24, options = slots(FIGHT, 40, 12) },
	{ key = "barleft", name = "Action bar 3", on = true, pixels = true, point = "BOTTOM", x = -416, y = 24, options = slots(HOVER, 40, 6) },
	{ key = "barright", name = "Action bar 4", on = true, pixels = true, point = "BOTTOM", x = 416, y = 24, options = slots(HOVER, 40, 6) },
	{ key = "smallbar", name = "Pet, stance and totem bar", on = true, pixels = true, point = "BOTTOM", x = 0, y = 124, options = {
		show(FIGHT), slider("slot", "Slot size", 28, 20, 56, 2), slider("gap", "Gap", 4, 0, 16), slider("perRow", "Slots in a row", 10, 1, 10), switch("keys", "Keys", false), PANEL } },
	-- Off until they are wanted. The first of each pair is the outer one, whatever side it is on.
	{ key = "sideright", name = "Action bars 5 and 6", on = false, pixels = true, point = "RIGHT", x = -24, y = 0, options = slots(HOVER, 36, 1) },
	{ key = "sideleft", name = "Action bars 7 and 8", on = false, pixels = true, point = "LEFT", x = 24, y = 0, options = slots(HOVER, 36, 1) },
	{ key = "plates", name = "Nameplates", on = true, fixed = true, options = {
		slider("width", "Width", 160, 100, 280, 4), slider("height", "Health height", 12, 8, 28, 2), switch("level", "Level", true),
		switch("cast", "Cast bars", true), switch("debuffs", "My debuffs", true), switch("control", "Crowd control", true), slider("icon", "Debuff size", 24, 16, 40, 2),
		switch("quest", "Quest progress", true), switch("threat", "Threat colours in a group", true), switch("friends", "Friendly names", true) } },
	{ key = "map", name = "Map", on = true, pixels = true, point = "TOPRIGHT", x = -24, y = -24, options = {
		slider("size", "Map size", 256, 160, 400, 4), switch("zone", "Area name", true), switch("clock", "Clock", true), switch("group", "Group in class colours", true) } },
	{ key = "chat", name = "Chat", on = true, pixels = true, point = "BOTTOMLEFT", x = 24, y = 24, options = {
		slider("width", "Width", 480, 280, 900, 10), slider("height", "Height", 228, 120, 600, 4), switch("time", "Times", true), PANEL } },
	{ key = "tooltip", name = "Tooltip", on = true, pixels = true, point = "BOTTOMRIGHT", x = -24, y = 24, options = { switch("classColour", "Players in class colours", true) } },
	{ key = "xp", name = "Experience", on = true, pixels = true, fixed = true, options = { slider("height", "Height", 14, 2, 24) } },
	{ key = "menu", name = "Menu and bag buttons", on = false, fixed = true, options = { show(HOVER), PANEL } },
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
	TheInterfacePodDB.parts = type(TheInterfacePodDB.parts) == "table" and TheInterfacePodDB.parts or {}
	saved = TheInterfacePodDB.parts
	-- The second version has other sizes and places for the parts that were redrawn: what was chosen for the old ones doesn't fit.
	local version = tonumber(TheInterfacePodDB.version) or 1
	if version < 2 then
		for key in pairs(saved) do
			if not parts[key] or parts[key].pixels or key == "plates" then
				saved[key] = nil
			end
		end
	end
	-- The third moved your buffs beside the map.
	if version < 3 then
		saved.auras = nil
	end
	-- The fourth redrew the pet and the target's target, and made everything solid.
	if version < 4 then
		saved.pet, saved.targettarget = nil, nil
		for part, key in pairs({ hud = "glass", plates = "others" }) do
			if saved[part] then
				saved[part][key] = nil
				saved[part] = next(saved[part]) and saved[part]
			end
		end
	end
	-- The fifth redrew the experience bar.
	if version < 5 and saved.xp then
		saved.xp = saved.xp.on == false and { on = false } or nil
	end
	TheInterfacePodDB.version = 5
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
