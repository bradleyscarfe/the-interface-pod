--[[
Experience: a bar along the bottom of the screen. It shows for a while when you gain experience, and while the mouse is where
it is; what it says only for the mouse. In front of what you have, blue is as far as the rested bonus reaches and gold what
the finished quests in your log will give. At the highest level there is no bar.
]]

local _, UI = ...
local Style, Look, Anim, Parts = UI.Style, UI.Look, UI.Anim, UI.Parts

-- What the quests that are ready to hand in will give: only those that the quest log shows (so no world tasks or hidden
-- ones) with every objective done. Ready alone isn't enough, as a quest with nothing to do before handing in may be ready from the start.
local function Finished(quest)
	if quest.isHeader or quest.isHidden or quest.isTask or quest.isInternalOnly then
		return false
	end
	return C_QuestLog.IsComplete(quest.questID) and C_QuestLog.ReadyForTurnIn(quest.questID)
end
local function FinishedQuests()
	local sum = 0
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local quest = C_QuestLog.GetInfo(i)
		if quest and Finished(quest) then
			sum = sum + (GetQuestLogRewardXP(quest.questID) or 0)
		end
	end
	return sum
end

UI.OnLogin(function()
	local part = Parts.New("xp")
	local holder, motion = part.holder, Look.motion
	holder:SetPoint("BOTTOMLEFT", UIParent, Look.xp.side, 0)

	local bar = CreateFrame("Frame", nil, holder)
	bar:SetPoint("BOTTOMLEFT", 0, Look.xp.below)
	bar:SetAlpha(0)
	Style.Tray(bar, nil, "small")
	local meter = Style.Meter(bar, { corners = true })
	meter:SetPoint("BOTTOMLEFT", Look.xp.border, Look.xp.border)
	meter:Paint(Look.meter.experience)

	-- From the back, each as long as the point it reaches: the rested bonus, finished quests, and what was just gained.
	local function Mark(colour, sub, light)
		local mark = Style.Texture(meter, "BORDER", "white", colour, sub)
		mark:SetPoint("TOPLEFT")
		mark:SetPoint("BOTTOMLEFT")
		mark.at = 0
		if light then
			mark.sheen = Style.Texture(meter, "BORDER", "sheen", nil, sub + 1)
			mark.sheen:SetAllPoints(mark)
			mark.sheen:SetAlpha(light)
		end
		return mark
	end
	local rested, quests, gained = Mark("rested", 1, 0.64), Mark("questsDone", 4, 1), Mark("gained", 6)
	rested.line = Style.Texture(meter, "BORDER", "white", "restedEnd", 3)
	rested.line:SetPoint("TOPRIGHT", rested)
	rested.line:SetPoint("BOTTOMRIGHT", rested)
	rested.line:SetWidth(Look.xp.mark)

	local words = CreateFrame("Frame", nil, meter.over)
	words:SetAllPoints()
	words:SetAlpha(0)
	local text = Style.LitText(words, "number", "lit", "CENTER")
	text:SetPoint("CENTER")

	-- How far a mark or the bar itself reaches, as a share of the level.
	local function Reach(mark, share)
		mark.at = share
		mark:SetShown(share > 0)
		mark:SetWidth(math.max(0.01, share * meter:GetWidth()))
		for _, region in ipairs({ mark.sheen or false, mark.line or false }) do
			if region then
				region:SetShown(share > 0)
			end
		end
	end
	local function Fill(share)
		meter.at = share
		meter:Fill(share, 1, true)
		meter:Light(share > 0 and share < 1 and Look.spark.strength or 0)
	end
	local function Move(mark, share, instantly)
		local from = mark.at
		Anim.Run(mark, "reach", instantly and 0 or motion.xpMark, function(t) Reach(mark, from + (share - from) * t) end)
	end
	-- What was gained is there at once, and the bar runs into it a moment later.
	local function Run(share, instantly)
		local from, whole = meter.at or 0, motion.xpWait + motion.xpRun
		Reach(gained, share)
		Anim.Run(meter, "run", instantly and 0 or whole, function(t)
			local left = 1 - math.max(0, t * whole - motion.xpWait) / motion.xpRun
			Fill(share + (from - share) * left ^ 3)
		end, nil, true)
	end

	local now, turning, quietAt = nil, nil, 0

	local function Say(level, xp, max)
		text:SetText(("Lvl %d · %s / %s (%d%%)"):format(level, BreakUpLargeNumbers(xp), BreakUpLargeNumbers(max), math.floor(xp / max * 100)))
	end

	local function Refresh(instantly)
		local level, xp, max = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
		local shown = not GameRulesUtil.IsPlayerAtEffectiveMaxLevel() and max > 0
		holder:SetShown(shown)
		if instantly or not shown then
			turning = nil
		end
		if not shown or turning then
			now = shown and now or nil
			return
		end
		local last = now
		now = { level = level, xp = xp, max = max }
		instantly = instantly or not last
		if last and xp ~= last.xp then
			quietAt = GetTime() + Look.xp.stay
			-- A new level: the bar fills up, starts again at nothing and runs on to what is left.
			if (xp < last.xp or level ~= last.level or max ~= last.max) and not instantly and ThePod.HasMotion() then
				local turn = {}
				turning = turn
				Say(last.level, last.max, last.max)
				Run(1)
				C_Timer.After(Look.xp.turn, function()
					if turning == turn then
						turning, now = nil, { level = level, xp = 0, max = max }
						Anim.Stop(meter, "run")
						Fill(0)
						Refresh()
					end
				end)
				return
			end
		end
		local bonus, done = GetXPExhaustion() or 0, FinishedQuests()
		Say(level, xp, max)
		Run(xp / max, instantly)
		Move(rested, bonus > 0 and math.min(1, (xp + bonus) / max) or 0, instantly)
		Move(quests, done > 0 and math.min(1, (xp + done) / max) or 0, instantly)
	end

	function part:Update()
		local unit, height = self:Unit(), self:Get("height")
		local width, border = UIParent:GetWidth() / unit - 2 * Look.xp.side, Look.xp.border
		holder:SetScale(unit)
		holder:SetSize(width, Look.xp.below + height + 2 * border + Look.xp.over)
		bar:SetSize(width, height + 2 * border)
		meter:Layout(width - 2 * border, height, 0)
		Refresh(true)
	end

	-- One gain comes as several events, and the level and what is left of it not always together.
	local waiting
	local function Soon()
		if not waiting then
			waiting = true
			C_Timer.After(0.1, function()
				waiting = nil
				Refresh()
			end)
		end
	end
	for _, event in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE" }) do
		UI.RegisterEvent(event, Soon)
	end

	local seen, over
	C_Timer.NewTicker(0.1, function()
		local mouse = holder:IsMouseOver()
		local show = mouse or UI.editing or GetTime() < quietAt
		if show ~= seen then
			seen = show
			Anim.Fade(bar, show and 1 or 0, show and motion.chatShow or motion.chatHide)
		end
		if mouse ~= over then
			over = mouse
			Anim.Fade(words, mouse and 1 or 0)
		end
	end)
	Parts.PutAway(StatusTrackingBarManager)
end)
