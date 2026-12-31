-- DailyGoals.lua
-- Minimal transparent Lua backend for Desktop Goals Rainmeter widget.
-- Reads appearance & behavior variables from @Resources\settings.inc (editable via Settings UI).
-- Visible resting elements: Title + "+" button + subtle Settings icon + Goals.

local SLOT_COUNT = 10
local ROW_GAP = 4
local LIST_TOP = 48
local BOTTOM_PAD = 10

local tasks = {}
local scrollOffset = 0
local lastMinuteKey = ""
local lastDateKey = ""
local lastFileRaw = nil
local pollCounter = 0

local taskFile = ""
local stateFile = ""

-- Settings loaded from Rainmeter variables (from settings.inc)
local autoDailyReset = true
local widgetWidth = 340
local maxVisible = 10
local bgOpacity = 0
local showTime = true
local showBadge = true
local showDelete = true
local showShadow = true
local textColor = "248,250,252,255"

-- Colors (warm yellow/amber theme)
local COL_YELLOW       = "251,191,36,255"
local COL_YELLOW_SOFT  = "255,244,214,255"
local COL_DONE_TEXT    = "190,202,218,165"
local COL_DONE_GREEN   = "74,222,128,255"
local COL_DARK_INK     = "15,23,42,255"

local DEFAULT_TASKS_TEXT = table.concat({
  "# Daily Study Goals format: done|HH:MM-HH:MM|Topic",
  "# done: 0 = pending, 1 = completed (click any row to toggle)",
  "# Time range is optional (24h like 09:00-10:30 or 12h like 7pm-8:30pm)",
  "0|09:00-10:30|Python & HTTP Fundamentals",
  "0|11:00-12:30|MySQL & SQL Practice",
  "0|14:00-15:30|Django REST & PostgreSQL",
  "0|16:00-17:30|DSA Problem Solving",
  "0|19:00-20:00|Testing & Docker",
  ""
}, "\n")

local function trim(s)
  if not s then return "" end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function readFile(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  return content
end

local function writeFile(path, content)
  local f = io.open(path, "w")
  if not f then
    SKIN:Bang("!Log", "DailyGoals.lua: Could not write to " .. tostring(path), "Error")
    return false
  end
  f:write(content)
  f:close()
  return true
end

local function getTodayKey()
  return os.date("%Y-%m-%d")
end

local function getNowMinutes()
  local t = os.date("*t")
  return t.hour * 60 + t.min
end

local function parseTimeToken(raw)
  local s = trim(raw):lower():gsub("%s+", "")
  if s == "" then return nil end

  local h, m, ampm = s:match("^(%d%d?):(%d%d)([ap]m?)$")
  if not h then
    h, m = s:match("^(%d%d?):(%d%d)$")
  end
  if not h then
    h, ampm = s:match("^(%d%d?)([ap]m?)$")
    m = 0
  end
  if not h then return nil end

  h = tonumber(h)
  m = tonumber(m)
  if not h or not m or m < 0 or m > 59 then return nil end

  if ampm then
    local isPM = ampm:sub(1, 1) == "p"
    if h < 1 or h > 12 then return nil end
    if isPM and h ~= 12 then h = h + 12 end
    if (not isPM) and h == 12 then h = 0 end
  else
    if h < 0 or h > 23 then return nil end
  end

  return h * 60 + m
end

local function formatMinutes(mins)
  if not mins then return "" end
  local h = math.floor(mins / 60) % 24
  local m = mins % 60
  return string.format("%02d:%02d", h, m)
end

local function parseTimeSlot(raw)
  local s = trim(raw)
  if s == "" then return nil, nil end
  s = s:gsub("\226\128\147", "-"):gsub("\226\128\148", "-")
  local p1, p2 = s:match("^([^%-]+)%-(.+)$")
  if p1 and p2 then
    local startM = parseTimeToken(p1)
    local endM = parseTimeToken(p2)
    if startM and endM then
      return startM, endM
    end
  end
  local single = parseTimeToken(s)
  if single then
    return single, nil
  end
  return nil, nil
end

local function parseTaskLine(line)
  local s = trim((line or ""):gsub("\r", ""))
  if s == "" or s:sub(1, 1) == "#" or s:sub(1, 1) == ";" then
    return nil
  end

  local a, b, c = s:match("^([^|]+)|([^|]*)|(.+)$")
  if a and c then
    local doneFlag = trim(a)
    if doneFlag == "0" or doneFlag == "1" then
      local startM, endM = parseTimeSlot(b)
      local topic = trim(c)
      if topic ~= "" then
        return { done = (doneFlag == "1"), startMin = startM, endMin = endM, topic = topic }
      end
    end
  end

  local dFlag, rest = s:match("^([01])|(.+)$")
  if dFlag and rest then
    local topic = trim(rest)
    if topic ~= "" then
      return { done = (dFlag == "1"), startMin = nil, endMin = nil, topic = topic }
    end
  end

  local done = false
  local checkBody = s:match("^%[([ xX])%]%s*(.+)$")
  if checkBody then
    done = (checkBody:lower() == "x")
    s = trim(s:match("^%[[ xX]%]%s*(.+)$"))
  end

  local left, right = s:match("^([^|]+)|(.+)$")
  if left and right then
    local startM, endM = parseTimeSlot(left)
    if startM then
      return { done = done, startMin = startM, endMin = endM, topic = trim(right) }
    end
  end

  local slot, topicRest = s:match("^(%d%d?:%d%d%s*[ap]?m?%s*%-%s*%d%d?:%d%d%s*[ap]?m?)%s+(.+)$")
  if slot and topicRest then
    local startM, endM = parseTimeSlot(slot)
    if startM then
      return { done = done, startMin = startM, endMin = endM, topic = trim(topicRest) }
    end
  end

  return { done = done, startMin = nil, endMin = nil, topic = s }
end

local function formatTimeSlot(task)
  if not task.startMin then return "ANYTIME" end
  if task.endMin then
    return formatMinutes(task.startMin) .. " - " .. formatMinutes(task.endMin)
  end
  return formatMinutes(task.startMin)
end

local function serializeTask(task)
  local flag = task.done and "1" or "0"
  local slot = ""
  if task.startMin then
    if task.endMin then
      slot = formatMinutes(task.startMin) .. "-" .. formatMinutes(task.endMin)
    else
      slot = formatMinutes(task.startMin)
    end
  end
  return flag .. "|" .. slot .. "|" .. task.topic
end

local function sortTasks()
  for i, t in ipairs(tasks) do
    t._idx = i
  end
  table.sort(tasks, function(a, b)
    if a.startMin and b.startMin then
      if a.startMin ~= b.startMin then return a.startMin < b.startMin end
      return a._idx < b._idx
    elseif a.startMin then
      return true
    elseif b.startMin then
      return false
    end
    return a._idx < b._idx
  end)
end

local function saveTasks()
  local lines = {
    "# Daily Study Goals format: done|HH:MM-HH:MM|Topic",
    "# done: 0 = pending, 1 = completed (click any row to toggle)",
    "# Time range is optional (24h like 09:00-10:30 or 12h like 7pm-8:30pm)",
  }
  for _, t in ipairs(tasks) do
    lines[#lines + 1] = serializeTask(t)
  end
  local text = table.concat(lines, "\n") .. "\n"
  writeFile(taskFile, text)
  lastFileRaw = text
end

local function loadTasks()
  local raw = readFile(taskFile)
  if not raw then
    writeFile(taskFile, DEFAULT_TASKS_TEXT)
    raw = DEFAULT_TASKS_TEXT
  end
  lastFileRaw = raw
  tasks = {}
  for line in (raw .. "\n"):gmatch("([^\n]*)\n") do
    local parsed = parseTaskLine(line)
    if parsed then
      tasks[#tasks + 1] = parsed
    end
  end
  sortTasks()
end

local function readStateDate()
  local raw = readFile(stateFile)
  if not raw then return nil end
  return raw:match("(%d%d%d%d%-%d%d%-%d%d)")
end

local function writeStateDate(dateKey)
  writeFile(stateFile, "LastResetDate=" .. dateKey .. "\n")
end

local function checkDailyReset(todayKey)
  local savedDate = readStateDate()
  if not savedDate then
    writeStateDate(todayKey)
    return false
  end
  if autoDailyReset and savedDate ~= todayKey then
    for _, t in ipairs(tasks) do
      t.done = false
    end
    saveTasks()
    writeStateDate(todayKey)
    return true
  end
  return false
end

local function getTaskStatus(task, nowMin)
  if task.done then return "DONE" end
  if not task.startMin then return "ANY" end
  if task.endMin then
    if task.endMin >= task.startMin then
      if nowMin >= task.startMin and nowMin < task.endMin then
        return "NOW"
      elseif nowMin >= task.endMin then
        return "DUE"
      else
        return "NEXT"
      end
    else
      if nowMin >= task.startMin or nowMin < task.endMin then
        return "NOW"
      else
        return "NEXT"
      end
    end
  else
    if nowMin >= task.startMin and nowMin < task.startMin + 60 then
      return "NOW"
    elseif nowMin >= task.startMin + 60 then
      return "DUE"
    else
      return "NEXT"
    end
  end
end

local function clampScroll()
  local maxOffset = math.max(0, #tasks - maxVisible)
  if scrollOffset < 0 then scrollOffset = 0 end
  if scrollOffset > maxOffset then scrollOffset = maxOffset end
end

local function render()
  local nowMin = getNowMinutes()
  local total = #tasks
  clampScroll()

  local rowH = showTime and 44 or 32
  local rowW = widgetWidth - 20
  local visibleCount = math.min(total, maxVisible)
  if visibleCount == 0 then visibleCount = 1 end
  local listHeight = visibleCount * rowH + math.max(0, visibleCount - 1) * ROW_GAP
  local cardHeight = LIST_TOP + listHeight + BOTTOM_PAD

  -- Background canvas (0 = fully transparent; >0 = sleek dark card)
  if bgOpacity > 0 then
    local strokeAlpha = math.min(60, math.floor(bgOpacity * 0.3 + 12))
    SKIN:Bang("!SetOption", "MeterBg", "Shape",
      string.format("Rectangle 0,0,%d,%d,12 | Fill Color 15,23,42,%d | StrokeWidth 1 | Stroke Color 255,255,255,%d",
        widgetWidth, cardHeight, bgOpacity, strokeAlpha))
  else
    SKIN:Bang("!SetOption", "MeterBg", "Shape",
      string.format("Rectangle 0,0,%d,%d | Fill Color 0,0,0,0 | StrokeWidth 0",
        widgetWidth, cardHeight))
  end

  local effectStr = showShadow and "Shadow" or "None"
  SKIN:Bang("!SetOption", "MeterTitle", "StringEffect", effectStr)

  -- Empty state
  if total == 0 then
    SKIN:Bang("!SetOption", "MeterEmptyState", "StringEffect", effectStr)
    SKIN:Bang("!SetOption", "MeterEmptyState", "Y", tostring(LIST_TOP + 8))
    SKIN:Bang("!ShowMeter", "MeterEmptyState")
  else
    SKIN:Bang("!HideMeter", "MeterEmptyState")
  end

  -- Task rows
  for slot = 1, SLOT_COUNT do
    local taskIdx   = scrollOffset + slot
    local bgName    = "RowBg" .. slot
    local chkName   = "RowCheck" .. slot
    local timeName  = "RowTime" .. slot
    local badgeName = "RowBadge" .. slot
    local textName  = "RowText" .. slot
    local delName   = "RowDel" .. slot

    if slot <= maxVisible and taskIdx <= total then
      local task = tasks[taskIdx]
      local status = getTaskStatus(task, nowMin)
      local y = LIST_TOP + (slot - 1) * (rowH + ROW_GAP)

      local barCol = COL_YELLOW
      local timeCol = COL_YELLOW
      local badgeText = ""
      local badgeCol = COL_YELLOW
      local topicCol = COL_YELLOW_SOFT
      local strike = "None"

      if status == "DONE" then
        barCol = "0,0,0,0"
        timeCol = "140,215,165,205"
        badgeText = "DONE"
        badgeCol = COL_DONE_GREEN
        topicCol = COL_DONE_TEXT
        strike = "Strikethrough"
      elseif status == "NOW" then
        barCol = COL_YELLOW
        timeCol = COL_YELLOW
        badgeText = "NOW"
        badgeCol = COL_YELLOW
        topicCol = textColor
      elseif status == "DUE" then
        barCol = COL_YELLOW
        timeCol = COL_YELLOW
        badgeText = "DUE"
        badgeCol = COL_YELLOW
        topicCol = COL_YELLOW_SOFT
      elseif task.startMin then
        badgeText = "NEXT"
        badgeCol = COL_YELLOW
      end

      -- Transparent row hitbox + yellow left accent bar
      SKIN:Bang("!SetOption", bgName, "Y", tostring(y))
      SKIN:Bang("!SetOption", bgName, "Shape",
        string.format("Rectangle 0,0,%d,%d | Fill Color 0,0,0,1 | StrokeWidth 0", rowW, rowH))
      SKIN:Bang("!SetOption", bgName, "Shape2",
        string.format("Rectangle 0,6,3,%d,1.5 | Fill Color %s | StrokeWidth 0", rowH - 12, barCol))

      -- Checkbox
      local chkY = y + math.floor((rowH - 18) / 2)
      SKIN:Bang("!SetOption", chkName, "Y", tostring(chkY))
      if task.done then
        SKIN:Bang("!SetOption", chkName, "Shape",
          string.format("Rectangle 0,0,18,18,4.5 | Fill Color %s | StrokeWidth 0", COL_DONE_GREEN))
        SKIN:Bang("!SetOption", chkName, "Shape2",
          string.format("Line 4.5,9.5,7.5,12.5 | StrokeWidth 2.2 | Stroke Color %s | StrokeLineCap Round", COL_DARK_INK))
        SKIN:Bang("!SetOption", chkName, "Shape3",
          string.format("Line 7.5,12.5,13.5,5.8 | StrokeWidth 2.2 | Stroke Color %s | StrokeLineCap Round", COL_DARK_INK))
      else
        SKIN:Bang("!SetOption", chkName, "Shape",
          string.format("Rectangle 0,0,18,18,4.5 | Fill Color 0,0,0,1 | StrokeWidth 1.8 | Stroke Color %s", COL_YELLOW))
        SKIN:Bang("!SetOption", chkName, "Shape2",
          "Rectangle 0,0,1,1 | Fill Color 0,0,0,0 | StrokeWidth 0")
        SKIN:Bang("!SetOption", chkName, "Shape3",
          "Rectangle 0,0,1,1 | Fill Color 0,0,0,0 | StrokeWidth 0")
      end

      -- Time label
      if showTime then
        SKIN:Bang("!SetOption", timeName, "Y", tostring(y + 5))
        SKIN:Bang("!SetOption", timeName, "Text", formatTimeSlot(task))
        SKIN:Bang("!SetOption", timeName, "FontColor", timeCol)
        SKIN:Bang("!SetOption", timeName, "StringEffect", effectStr)
        SKIN:Bang("!ShowMeter", timeName)
      else
        SKIN:Bang("!HideMeter", timeName)
      end

      -- Status badge
      if showBadge then
        local badgeY = showTime and (y + 5) or (y + math.floor((rowH - 12) / 2))
        local badgeX = showDelete and (widgetWidth - 36) or (widgetWidth - 12)
        SKIN:Bang("!SetOption", badgeName, "X", tostring(badgeX))
        SKIN:Bang("!SetOption", badgeName, "Y", tostring(badgeY))
        SKIN:Bang("!SetOption", badgeName, "Text", badgeText)
        SKIN:Bang("!SetOption", badgeName, "FontColor", badgeCol)
        SKIN:Bang("!SetOption", badgeName, "StringEffect", effectStr)
        SKIN:Bang("!ShowMeter", badgeName)
      else
        SKIN:Bang("!HideMeter", badgeName)
      end

      -- Topic text
      local textY = showTime and (y + 20) or (y + math.floor((rowH - 18) / 2))
      local rightReserve = 16
      if showDelete then rightReserve = rightReserve + 22 end
      if (not showTime) and showBadge and badgeText ~= "" then rightReserve = rightReserve + 38 end
      SKIN:Bang("!SetOption", textName, "Y", tostring(textY))
      SKIN:Bang("!SetOption", textName, "W", tostring(math.max(60, widgetWidth - 48 - rightReserve)))
      SKIN:Bang("!SetOption", textName, "Text", task.topic)
      SKIN:Bang("!SetOption", textName, "FontColor", topicCol)
      SKIN:Bang("!SetOption", textName, "InlineSetting", strike)
      SKIN:Bang("!SetOption", textName, "StringEffect", effectStr)

      -- Delete x
      if showDelete then
        local delY = y + math.floor((rowH - 20) / 2)
        SKIN:Bang("!SetOption", delName, "Y", tostring(delY))
        SKIN:Bang("!SetOption", delName, "StringEffect", effectStr)
        SKIN:Bang("!ShowMeter", delName)
      else
        SKIN:Bang("!HideMeter", delName)
      end

      SKIN:Bang("!ShowMeter", bgName)
      SKIN:Bang("!ShowMeter", chkName)
      SKIN:Bang("!ShowMeter", textName)
    else
      SKIN:Bang("!HideMeter", bgName)
      SKIN:Bang("!HideMeter", chkName)
      SKIN:Bang("!HideMeter", timeName)
      SKIN:Bang("!HideMeter", badgeName)
      SKIN:Bang("!HideMeter", textName)
      SKIN:Bang("!HideMeter", delName)
    end
  end

  SKIN:Bang("!UpdateMeter", "*")
  SKIN:Bang("!Redraw")
end

-- Public Rainmeter lifecycle hooks
function Initialize()
  taskFile = SELF:GetOption("TaskListFile", SKIN:GetVariable("CURRENTPATH") .. "tasks.txt")
  stateFile = SELF:GetOption("StateFile", SKIN:GetVariable("@") .. "state.txt")

  autoDailyReset = (tostring(SKIN:GetVariable("AutoDailyReset", "1")) ~= "0")
  widgetWidth = tonumber(SKIN:GetVariable("Width", "340")) or 340
  maxVisible = tonumber(SKIN:GetVariable("MaxVisible", "10")) or 10
  if maxVisible < 1 then maxVisible = 1 end
  if maxVisible > SLOT_COUNT then maxVisible = SLOT_COUNT end
  bgOpacity = tonumber(SKIN:GetVariable("BgOpacity", "0")) or 0
  if bgOpacity < 0 then bgOpacity = 0 end
  if bgOpacity > 255 then bgOpacity = 255 end
  showTime = (tostring(SKIN:GetVariable("ShowTime", "1")) ~= "0")
  showBadge = (tostring(SKIN:GetVariable("ShowBadge", "1")) ~= "0")
  showDelete = (tostring(SKIN:GetVariable("ShowDelete", "1")) ~= "0")
  showShadow = (tostring(SKIN:GetVariable("ShowShadow", "1")) ~= "0")
  textColor = SKIN:GetVariable("TextColor", "248,250,252,255")

  loadTasks()
  lastDateKey = getTodayKey()
  checkDailyReset(lastDateKey)
  lastMinuteKey = os.date("%Y-%m-%d %H:%M")
  render()
end

function Update()
  local changed = false
  local todayKey = getTodayKey()
  local minuteKey = os.date("%Y-%m-%d %H:%M")

  if todayKey ~= lastDateKey then
    lastDateKey = todayKey
    if checkDailyReset(todayKey) then
      changed = true
    end
  end

  if minuteKey ~= lastMinuteKey then
    lastMinuteKey = minuteKey
    changed = true
  end

  pollCounter = pollCounter + 1
  if pollCounter >= 5 then
    pollCounter = 0
    local raw = readFile(taskFile)
    if raw and raw ~= lastFileRaw then
      loadTasks()
      changed = true
    end
  end

  if changed then
    render()
  end
  return #tasks
end

-- Public commands invoked by meters / UI / context menu
function ToggleSlot(slot)
  local idx = scrollOffset + tonumber(slot)
  if not idx or not tasks[idx] then return end
  tasks[idx].done = not tasks[idx].done
  saveTasks()
  render()
end

function DeleteSlot(slot)
  local idx = scrollOffset + tonumber(slot)
  if not idx or not tasks[idx] then return end
  table.remove(tasks, idx)
  clampScroll()
  saveTasks()
  render()
end

function ResetAll()
  for _, t in ipairs(tasks) do
    t.done = false
  end
  saveTasks()
  writeStateDate(getTodayKey())
  render()
end

function Scroll(delta)
  local d = tonumber(delta) or 0
  if #tasks <= maxVisible then return end
  scrollOffset = scrollOffset + d
  clampScroll()
  render()
end

function ReloadTasks()
  loadTasks()
  render()
end

-- Save helpers invoked by AddGoalUI.ps1 and SettingsUI.ps1 via Rainmeter.exe.
-- Keeps writes inside Rainmeter's own process so Windows Controlled Folder Access works cleanly.
local function getTempDir()
  local t = os.getenv("TEMP") or os.getenv("TMP") or ""
  if t ~= "" and t:sub(-1) ~= "\\" and t:sub(-1) ~= "/" then
    t = t .. "\\"
  end
  return t
end

function AddTaskFromTemp()
  local tmp = getTempDir() .. "desktopgoals_newtask.txt"
  local raw = readFile(tmp)
  if not raw then return end
  os.remove(tmp)
  local line = raw:match("^[^\r\n]+")
  if not line then return end
  local parsed = parseTaskLine(line)
  if parsed and parsed.topic ~= "" then
    tasks[#tasks + 1] = parsed
    sortTasks()
    saveTasks()
    render()
  end
end

function ApplyAllFromTemp()
  local td = getTempDir()
  local tmpTasks = td .. "desktopgoals_tasks.txt"
  local tmpSettings = td .. "desktopgoals_settings.inc"
  local wroteSettings = false

  local newTasks = readFile(tmpTasks)
  if newTasks then
    writeFile(taskFile, newTasks)
    lastFileRaw = newTasks
    os.remove(tmpTasks)
  end

  local newSettings = readFile(tmpSettings)
  if newSettings then
    local settingsPath = SKIN:GetVariable("@") .. "settings.inc"
    writeFile(settingsPath, newSettings)
    os.remove(tmpSettings)
    wroteSettings = true
  end

  if wroteSettings then
    SKIN:Bang("!Refresh")
  elseif newTasks then
    loadTasks()
    render()
  end
end
