function Initialize()
   optionsPath = SKIN:GetVariable('CURRENTPATH') .. 'Options\\options.inc'
   showTenths = tonumber(SKIN:GetVariable('StopwatchShowTenths')) or 1
   running = tonumber(SKIN:GetVariable('StopwatchRunning')) or 0
   accumulatedMs = tonumber(SKIN:GetVariable('StopwatchAccumulatedMs')) or 0
   startEpoch = tonumber(SKIN:GetVariable('StopwatchStartEpoch')) or 0
   lap1 = SKIN:GetVariable('StopwatchLap1') or ''
   lap2 = SKIN:GetVariable('StopwatchLap2') or ''
   lap3 = SKIN:GetVariable('StopwatchLap3') or ''
   lapCount = tonumber(SKIN:GetVariable('StopwatchLapCount')) or 0

   skinClamp = tonumber(SKIN:GetVariable('SkinClampOn')) or 0
   labelsOn = tonumber(SKIN:GetVariable('LabelsOn')) or 1
   tttOn = tonumber(SKIN:GetVariable('TTTOn')) or 1

   UPDATE_MS = 100
   local now = os.time()
   if running == 1 and startEpoch > 0 then
      local deltaSec = math.max(0, now - startEpoch)
      totalMs = accumulatedMs + deltaSec * 1000
      lastTickSec = now
   else
      running = 0
      totalMs = accumulatedMs
      lastTickSec = now
   end

   UpdateOverlayControls()
end

function Pad2(n)
   if n < 10 then
      return '0' .. tostring(n)
   end
   return tostring(n)
end

function FormatMs(ms)
   if ms < 0 then ms = 0 end
   local totalSec = math.floor(ms / 1000)
   local tenths = math.floor((ms % 1000) / 100)
   local hours = math.floor(totalSec / 3600)
   local mins = math.floor((totalSec % 3600) / 60)
   local secs = totalSec % 60
   if showTenths == 1 then
      return Pad2(hours) .. ':' .. Pad2(mins) .. ':' .. Pad2(secs) .. '.' .. tostring(tenths)
   else
      return Pad2(hours) .. ':' .. Pad2(mins) .. ':' .. Pad2(secs)
   end
end

function SaveState()
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchRunning', tostring(running), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchAccumulatedMs', tostring(math.floor(accumulatedMs)), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchStartEpoch', tostring(startEpoch), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchLap1', lap1, optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchLap2', lap2, optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchLap3', lap3, optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchLapCount', tostring(lapCount), optionsPath)
end

function UpdateOverlayControls()
   if running == 1 then
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'PAUSE')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'RUNNING')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '80,255,80,255')
   elseif totalMs > 0 then
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'RESUME')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'PAUSED')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '255,200,80,255')
   else
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'START')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'READY')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '#TimerSetColor2#')
   end

   if showTenths == 1 then
      SKIN:Bang('!SetOption', 'TenthsCheckBox', 'ImageName', '#@#Images\\boxchecked.png')
   else
      SKIN:Bang('!SetOption', 'TenthsCheckBox', 'ImageName', '#@#Images\\boxunchecked.png')
   end

   SKIN:Bang('!SetOption', 'LapLine1', 'Text', lap1)
   SKIN:Bang('!SetOption', 'LapLine2', 'Text', lap2)
   SKIN:Bang('!SetOption', 'LapLine3', 'Text', lap3)
   SKIN:Bang('!SetOption', 'OverlayReadout', 'Text', FormatMs(totalMs))
end

function Toggle()
   local now = os.time()
   if running == 1 then
      running = 0
      accumulatedMs = totalMs
      startEpoch = 0
   else
      running = 1
      accumulatedMs = totalMs
      startEpoch = now
      lastTickSec = now
   end
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function Reset()
   running = 0
   accumulatedMs = 0
   totalMs = 0
   startEpoch = 0
   lap1 = ''
   lap2 = ''
   lap3 = ''
   lapCount = 0
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function Lap()
   if totalMs <= 0 then
      return
   end
   lapCount = lapCount + 1
   local entry = 'LAP ' .. tostring(lapCount) .. ':  ' .. FormatMs(totalMs)
   lap3 = lap2
   lap2 = lap1
   lap1 = entry
   SaveState()
   UpdateOverlayControls()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function ToggleTenths()
   if showTenths == 1 then showTenths = 0 else showTenths = 1 end
   SKIN:Bang('!WriteKeyValue', 'Variables', 'StopwatchShowTenths', tostring(showTenths), optionsPath)
   SKIN:Bang('!SetVariable', 'StopwatchShowTenths', tostring(showTenths))
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function Update()
   local now = os.time()
   if running == 1 then
      totalMs = totalMs + UPDATE_MS
      local minWallMs = accumulatedMs + math.max(0, (now - startEpoch) - 1) * 1000
      local maxWallMs = accumulatedMs + ((now - startEpoch) + 1) * 1000 - 100
      if totalMs < minWallMs then
         totalMs = minWallMs
      elseif totalMs > maxWallMs then
         totalMs = maxWallMs
      end
      lastTickSec = now
   end

   local totalSec = math.floor(totalMs / 1000)
   local tenths = math.floor((totalMs % 1000) / 100)
   local hours = math.floor(totalSec / 3600)
   local mins = math.floor((totalSec % 3600) / 60)
   local secs = totalSec % 60

   local hideDisplay = tonumber(SKIN:GetVariable('HideDisplay')) or 0

   if hideDisplay == 0 then
      local hideHours = (skinClamp == 1 and hours <= 0)
      if hideHours then
         SKIN:Bang('!HideMeter', 'Hours')
         SKIN:Bang('!HideMeter', 'LineHours')
         SKIN:Bang('!HideMeter', 'HoursLabel')
      else
         SKIN:Bang('!ShowMeter', 'Hours')
         SKIN:Bang('!SetOption', 'Hours', 'Text', Pad2(hours))
         SKIN:Bang('!ShowMeter', 'LineHours')
         if labelsOn == 1 then
            SKIN:Bang('!ShowMeter', 'HoursLabel')
         else
            SKIN:Bang('!HideMeter', 'HoursLabel')
         end
      end

      SKIN:Bang('!ShowMeter', 'Minutes')
      SKIN:Bang('!SetOption', 'Minutes', 'Text', Pad2(mins))
      SKIN:Bang('!ShowMeter', 'LineMinutes')

      SKIN:Bang('!ShowMeter', 'Seconds')
      SKIN:Bang('!SetOption', 'Seconds', 'Text', Pad2(secs))

      if showTenths == 1 then
         SKIN:Bang('!ShowMeter', 'TenthsDot')
         SKIN:Bang('!ShowMeter', 'Tenths')
         SKIN:Bang('!SetOption', 'Tenths', 'Text', tostring(tenths))
      else
         SKIN:Bang('!HideMeter', 'TenthsDot')
         SKIN:Bang('!HideMeter', 'Tenths')
         SKIN:Bang('!SetOption', 'Tenths', 'Text', '')
      end

      if labelsOn == 1 then
         SKIN:Bang('!ShowMeter', 'MinutesLabel')
         SKIN:Bang('!ShowMeter', 'SecondsLabel')
         if showTenths == 1 then
            SKIN:Bang('!ShowMeter', 'TenthsLabel')
         else
            SKIN:Bang('!HideMeter', 'TenthsLabel')
         end
      else
         SKIN:Bang('!HideMeter', 'MinutesLabel')
         SKIN:Bang('!HideMeter', 'SecondsLabel')
         SKIN:Bang('!HideMeter', 'TenthsLabel')
      end
   else
      SKIN:Bang('!HideMeter', 'Hours')
      SKIN:Bang('!HideMeter', 'LineHours')
      SKIN:Bang('!HideMeter', 'Minutes')
      SKIN:Bang('!HideMeter', 'LineMinutes')
      SKIN:Bang('!HideMeter', 'Seconds')
      SKIN:Bang('!HideMeter', 'TenthsDot')
      SKIN:Bang('!HideMeter', 'Tenths')
      SKIN:Bang('!HideMeter', 'HoursLabel')
      SKIN:Bang('!HideMeter', 'MinutesLabel')
      SKIN:Bang('!HideMeter', 'SecondsLabel')
      SKIN:Bang('!HideMeter', 'TenthsLabel')
      SKIN:Bang('!SetOption', 'OverlayReadout', 'Text', FormatMs(totalMs))
   end

   if tttOn == 1 then
      local state = (running == 1) and 'Running' or ((totalMs > 0) and 'Paused' or 'Ready')
      local tip = 'Mode: Stopwatch (' .. state .. ')#CRLF#Left-click: Controls & Laps#CRLF#Middle-click: Start / Pause'
      if lap1 ~= '' then
         tip = tip .. '#CRLF#Last: ' .. lap1
      end
      SKIN:Bang('!SetOption', 'overlay', 'ToolTipText', tip)
   else
      SKIN:Bang('!SetOption', 'overlay', 'ToolTipText', '')
   end
end
