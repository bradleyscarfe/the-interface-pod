--[[
Map: the game's own small map in our shape and size, with a line below it for the place and the time. Its buttons
appear when the mouse is over it; new mail always shows.
]]

local _, UI = ...
local Style, Look, Anim, Parts = UI.Style, UI.Look, UI.Anim, UI.Parts

-- A round button on the map's edge. x and y are its middle, as parts of the map's size from the top left.
local function Pin(map, x, y)
	local pin = CreateFrame("Button", nil, map)
	pin:SetSize(Look.pin, Look.pin)
	pin.x, pin.y = x, y
	pin.back = Style.Texture(pin, "BACKGROUND", "round", "tag")
	pin.back:SetAllPoints()
	pin:SetFrameLevel(map:GetFrameLevel() + 20)
	return pin
end

local function TextPin(map, x, y, letter, onClick)
	local pin = Pin(map, x, y)
	local text = Style.LitText(pin, "big", "lit", "CENTER")
	text:SetPoint("CENTER")
	text:SetText(letter)
	pin:SetScript("OnClick", onClick)
	return pin
end

UI.OnLogin(function()
	local part = Parts.New("map")
	local holder = part.holder
	local cluster, map = MinimapCluster, Minimap

	map:SetParent(holder)
	map:ClearAllPoints()
	map:SetPoint("TOP")
	map:SetFrameStrata("LOW")
	for _, piece in ipairs({ MinimapBackdrop, map.ZoomIn, map.ZoomOut, map.ZoomHitArea }) do
		piece:SetAlpha(0)
		piece:EnableMouse(false)
	end

	local function Zoom(by)
		return function()
			map:SetZoom(math.max(0, math.min(map:GetZoomLevels() - 1, map:GetZoom() + by)))
		end
	end
	local hoverPins = { TextPin(map, 0.94, 0.68, "+", Zoom(1)), TextPin(map, 0.875, 0.81, "-", Zoom(-1)) }

	-- The game's own buttons, moved onto ours: what they track, the calendar and the addons' list.
	local function Adopt(button, x, y)
		if button then
			local pin = Pin(map, x, y)
			button:SetParent(pin)
			button:ClearAllPoints()
			button:SetPoint("CENTER")
			button:SetFrameLevel(pin:GetFrameLevel() + 1)
			table.insert(hoverPins, pin)
		end
	end
	Adopt(cluster.Tracking and cluster.Tracking.Button, 0.06, 0.23)
	Adopt(GameTimeFrame, 0.94, 0.23)
	Adopt(AddonCompartmentFrame, 0.06, 0.77)

	local mail = Pin(map, 0.86, 0.14)
	mail.icon = Style.Texture(mail, "ARTWORK", "mail", "gold")
	mail.icon:SetSize(Look.mark, Look.mark)
	mail.icon:SetPoint("CENTER")
	mail:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText(HAVE_MAIL)
		GameTooltip:Show()
	end)
	mail:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local edge = map:CreateTexture(nil, "OVERLAY")
	edge:SetAllPoints()

	-- The line below: the place, where in it you are, and the time.
	local info = CreateFrame("Button", nil, holder)
	info:SetHeight(24)
	info:SetPoint("TOP", map, "BOTTOM", 0, -Look.pad)
	part:Panel(info)
	local place = Style.Text(info, "small")
	place:SetPoint("LEFT", Look.pad, 0)
	local coords = Style.Text(info, "number", "quiet", "RIGHT")
	local clock = Style.Text(info, "number", "quiet", "RIGHT")
	clock:SetPoint("RIGHT", -Look.pad, 0)
	info:SetScript("OnClick", function() ToggleTimeManager() end)

	Parts.PutAway(cluster)

	local function Mask()
		local round = part:Get("round")
		map:SetMaskTexture(Look.picture[round and "round" or "square"])
		edge:SetTexture(Look.picture[round and "ring" or "edge"])
		if round then
			edge:ClearTextureSlice()
			edge:SetScale(1)
		else
			Style.Slice(edge)
		end
		edge:SetAllPoints()
		Style.Colour(edge, "edge")
	end
	hooksecurefunc(cluster, "UpdateMinimapConfig", function() UI.WhenSafe("map", function() part:Update() end) end)

	-- Other addons ask this to put their own buttons along the edge.
	function GetMinimapShape()
		return part:Get("round") and "ROUND" or "SQUARE"
	end

	local function Place()
		place:SetText(GetMinimapZoneText())
	end
	local function Mail()
		mail:SetShown(HasNewMail())
	end
	local function Tick()
		clock:SetText(GameTime_GetTime(false))
		if part:Get("coords") then
			local id = C_Map.GetBestMapForUnit("player")
			local spot = id and C_Map.GetPlayerMapPosition(id, "player")
			local x, y
			if spot then
				x, y = spot:GetXY()
			end
			coords:SetText(x and not UI.issecret(x) and ("%.0f, %.0f"):format(x * 100, y * 100) or "")
		end
	end

	function part:Update()
		local size = self:Get("size")
		map:SetSize(size, size)
		Mask()
		-- The map draws its new size only when its zoom changes.
		local zoom = map:GetZoom()
		map:SetZoom(zoom > 0 and zoom - 1 or zoom + 1)
		map:SetZoom(zoom)
		for _, pin in ipairs({ mail, unpack(hoverPins) }) do
			pin:ClearAllPoints()
			pin:SetPoint("CENTER", map, "TOPLEFT", pin.x * size, -pin.y * size)
		end

		local showPlace, showClock, showCoords = self:Get("zone"), self:Get("clock"), self:Get("coords")
		local any = showPlace or showClock or showCoords
		info:SetShown(any)
		info:SetWidth((showPlace and 120 or 0) + (showClock and 40 or 0) + (showCoords and 48 or 0) + (showPlace and 0 or 2 * Look.pad))
		place:SetShown(showPlace)
		place:SetWidth(120 - Look.pad - 4)
		clock:SetShown(showClock)
		coords:SetShown(showCoords)
		coords:ClearAllPoints()
		coords:SetPoint("RIGHT", showClock and -Look.pad - 44 or -Look.pad, 0)
		local panel = self:HasPanel()
		Style.Ground(place, "text", panel)
		Style.Ground(coords, "quiet", panel)
		Style.Ground(clock, "quiet", panel)
		Place()
		Mail()
		Tick()
		self:Size(size, size + (any and 24 + Look.pad or 0))
	end

	for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		UI.RegisterEvent(event, Place)
	end
	UI.RegisterEvent("UPDATE_PENDING_MAIL", Mail)
	C_Timer.NewTicker(0.5, Tick)

	-- The buttons come and go with the mouse.
	local over
	for _, pin in ipairs(hoverPins) do
		pin:SetAlpha(0)
	end
	C_Timer.NewTicker(0.1, function()
		local now = map:IsMouseOver(8, -8, -8, 8)
		if now ~= over then
			over = now
			for _, pin in ipairs(hoverPins) do
				Anim.Fade(pin, now and 1 or 0)
			end
		end
	end)
end)
