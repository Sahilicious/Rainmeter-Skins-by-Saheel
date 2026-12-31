function Initialize()
   optionsPath = SKIN:GetVariable('CURRENTPATH') .. 'Options\\options.inc'
   setHours = tonumber(SKIN:GetVariable('TimerSetHours')) or 0
   setMinutes = tonumber(SKIN:GetVariable('TimerSetMinutes')) or 5
   setSeconds = tonumber(SKIN:GetVariable('TimerSetSeconds')) or 0
   remaining = tonumber(SKIN:GetVariable('TimerRemaining')) or (setHours * 3600 + setMinutes * 60 + setSeconds)
   endEpoch = tonumber(SKIN:GetVariable('TimerEndEpoch')) or 0
   running = tonumber(SKIN:GetVariable('TimerRunning')) or 0
   loopTimer = tonumber(SKIN:GetVariable('TimerLoop')) or 0

   skinClamp = tonumber(SKIN:GetVariable('SkinClampOn')) or 0
   labelsOn = tonumber(SKIN:GetVariable('LabelsOn')) or 1
   tttOn = tonumber(SKIN:GetVariable('TTTOn')) or 1
   endMessageOn = tonumber(SKIN:GetVariable('EndMessageOn')) or 1
   customMessage = SKIN:GetVariable('CustomMessage') or "Time's Up!"
   showDesktopOnZero = tonumber(SKIN:GetVariable('ShowDesktopOnZero')) or 0
   shutdownOnZero = tonumber(SKIN:GetVariable('ShutdownOnZero')) or 0
   usePlayer = tonumber(SKIN:GetVariable('UsePlayer')) or 0
   urlInput = SKIN:GetVariable('URLinput') or ''
   execFile = SKIN:GetVariable('ExecFile') or ''
   player = SKIN:GetVariable('Player') or ''

   lastBeepSec = -1
   finished = 0

   if running == 1 and endEpoch > 0 then
      local r = endEpoch - os.time()
      if r <= 0 then
         remaining = 0
         running = 0
         finished = 1
      else
         remaining = r
      end
   end

   UpdateOverlayControls()
end

function Pad2(n)
   if n < 10 then
      return '0' .. tostring(n)
   end
   return tostring(n)
end

function PresetTotal()
   return (setHours * 3600) + (setMinutes * 60) + setSeconds
end

function ClampPreset()
   if setHours < 0 then setHours = 99 elseif setHours > 99 then setHours = 0 end
   if setMinutes < 0 then setMinutes = 59 elseif setMinutes > 59 then setMinutes = 0 end
   if setSeconds < 0 then setSeconds = 59 elseif setSeconds > 59 then setSeconds = 0 end
end

function SaveState()
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerSetHours', tostring(setHours), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerSetMinutes', tostring(setMinutes), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerSetSeconds', tostring(setSeconds), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerRemaining', tostring(math.max(0, math.floor(remaining))), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerEndEpoch', tostring(endEpoch), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerRunning', tostring(running), optionsPath)
   SKIN:Bang('!WriteKeyValue', 'Variables', 'TimerLoop', tostring(loopTimer), optionsPath)
end

function UpdateOverlayControls()
   SKIN:Bang('!SetOption', 'HourSetLabel', 'Text', Pad2(setHours))
   SKIN:Bang('!SetOption', 'MinuteSetLabel', 'Text', Pad2(setMinutes))
   SKIN:Bang('!SetOption', 'SecondSetLabel', 'Text', Pad2(setSeconds))

   SKIN:Bang('!SetVariable', 'TimerSetHours', tostring(setHours))
   SKIN:Bang('!SetVariable', 'TimerSetMinutes', tostring(setMinutes))
   SKIN:Bang('!SetVariable', 'TimerSetSeconds', tostring(setSeconds))

   if loopTimer == 1 then
      SKIN:Bang('!SetOption', 'LoopCheckBox', 'ImageName', '#@#Images\\boxchecked.png')
   else
      SKIN:Bang('!SetOption', 'LoopCheckBox', 'ImageName', '#@#Images\\boxunchecked.png')
   end

   if running == 1 then
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'PAUSE')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'RUNNING')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '80,255,80,255')
   elseif finished == 1 and remaining <= 0 then
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'START')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'FINISHED')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '255,100,100,255')
   elseif remaining > 0 and remaining < PresetTotal() then
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'RESUME')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'PAUSED')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '255,200,80,255')
   else
      SKIN:Bang('!SetOption', 'StartPauseButton', 'Text', 'START')
      SKIN:Bang('!SetOption', 'StatusLabel', 'Text', 'READY')
      SKIN:Bang('!SetOption', 'StatusLabel', 'FontColor', '#TimerSetColor2#')
   end
end

function AdjustUnit(unit, delta)
   if unit == 'h' then
      setHours = setHours + delta
   elseif unit == 'm' then
      setMinutes = setMinutes + delta
   elseif unit == 's' then
      setSeconds = setSeconds + delta
   end
   ClampPreset()
   if running == 0 then
      remaining = PresetTotal()
      finished = 0
   end
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function SetUnit(unit, val)
   local n = tonumber(val)
   if not n then return end
   n = math.floor(math.max(0, n))
   if unit == 'h' then
      setHours = math.min(99, n)
   elseif unit == 'm' then
      setMinutes = math.min(59, n)
   elseif unit == 's' then
      setSeconds = math.min(59, n)
   end
   if running == 0 then
      remaining = PresetTotal()
      finished = 0
   end
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function AddMinutesPreset(mins)
   local total = PresetTotal() + (mins * 60)
   if total > 99 * 3600 + 59 * 60 + 59 then
      total = 99 * 3600 + 59 * 60 + 59
   end
   setHours = math.floor(total / 3600)
   setMinutes = math.floor((total % 3600) / 60)
   setSeconds = total % 60
   if running == 1 then
      endEpoch = endEpoch + (mins * 60)
      remaining = endEpoch - os.time()
   else
      remaining = total
      finished = 0
   end
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function ToggleLoop()
   if loopTimer == 1 then loopTimer = 0 else loopTimer = 1 end
   SaveState()
   UpdateOverlayControls()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function StartOrPause()
   if running == 1 then
      remaining = math.max(0, endEpoch - os.time())
      running = 0
      endEpoch = 0
   else
      if remaining <= 0 then
         remaining = PresetTotal()
      end
      if remaining <= 0 then
         return
      end
      endEpoch = os.time() + remaining
      running = 1
      finished = 0
      lastBeepSec = -1
   end
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function Reset()
   running = 0
   endEpoch = 0
   remaining = PresetTotal()
   finished = 0
   lastBeepSec = -1
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function ClearToZero()
   running = 0
   endEpoch = 0
   setHours = 0
   setMinutes = 0
   setSeconds = 0
   remaining = 0
   finished = 0
   lastBeepSec = -1
   SaveState()
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function TriggerZeroEvents()
   SKIN:Bang('[Play "#TZeroSound#"]')
   if urlInput ~= '' then
      SKIN:Bang('"' .. urlInput .. '"')
   end
   if showDesktopOnZero == 1 then
      SKIN:Bang('[Shell:::{3080F90D-D7AD-11D9-BD98-0000947B0257}]')
   end
   if shutdownOnZero == 1 then
      SKIN:Bang('[shutdown.exe /s /c "Timer has reached zero. The computer is shutting down!"]')
   end
   if execFile ~= '' then
      if usePlayer == 1 and player ~= '' then
         SKIN:Bang('"' .. player .. '" ' .. execFile)
      else
         SKIN:Bang('"' .. execFile .. '"')
      end
   end
end

function Update()
   local now = os.time()
   if running == 1 then
      remaining = endEpoch - now
      if remaining > 0 and remaining <= 10 and (remaining % 2 == 0) and remaining ~= lastBeepSec then
         lastBeepSec = remaining
         SKIN:Bang('[Play "#L10SSound#"]')
      end
      if remaining <= 0 then
         TriggerZeroEvents()
         local preset = PresetTotal()
         if loopTimer == 1 and preset > 0 then
            endEpoch = now + preset
            remaining = preset
            lastBeepSec = -1
            SaveState()
         else
            remaining = 0
            running = 0
            endEpoch = 0
            finished = 1
            SaveState()
            UpdateOverlayControls()
         end
      end
   end

   local hideDisplay = tonumber(SKIN:GetVariable('HideDisplay')) or 0

   if hideDisplay == 0 then
      if finished == 1 and remaining <= 0 and endMessageOn == 1 then
         SKIN:Bang('!HideMeter', 'Hours')
         SKIN:Bang('!HideMeter', 'LineHours')
         SKIN:Bang('!HideMeter', 'Minutes')
         SKIN:Bang('!HideMeter', 'LineMinutes')
         SKIN:Bang('!HideMeter', 'Seconds')
         SKIN:Bang('!HideMeter', 'HoursLabel')
         SKIN:Bang('!HideMeter', 'MinutesLabel')
         SKIN:Bang('!HideMeter', 'SecondsLabel')
         SKIN:Bang('!ShowMeter', 'EndMessage')
         SKIN:Bang('!SetOption', 'EndMessage', 'Text', customMessage)
      else
         SKIN:Bang('!HideMeter', 'EndMessage')
         local disp = math.max(0, math.floor(remaining))
         local h = math.floor(disp / 3600)
         local m = math.floor((disp % 3600) / 60)
         local s = disp % 60

         local hideHours = (skinClamp == 1 and h <= 0)
         if hideHours then
            SKIN:Bang('!HideMeter', 'Hours')
            SKIN:Bang('!HideMeter', 'LineHours')
            SKIN:Bang('!HideMeter', 'HoursLabel')
         else
            SKIN:Bang('!ShowMeter', 'Hours')
            SKIN:Bang('!SetOption', 'Hours', 'Text', Pad2(h))
            SKIN:Bang('!ShowMeter', 'LineHours')
            if labelsOn == 1 then
               SKIN:Bang('!ShowMeter', 'HoursLabel')
            else
               SKIN:Bang('!HideMeter', 'HoursLabel')
            end
         end

         SKIN:Bang('!ShowMeter', 'Minutes')
         SKIN:Bang('!SetOption', 'Minutes', 'Text', Pad2(m))
         SKIN:Bang('!ShowMeter', 'LineMinutes')

         SKIN:Bang('!ShowMeter', 'Seconds')
         SKIN:Bang('!SetOption', 'Seconds', 'Text', Pad2(s))

         if labelsOn == 1 then
            SKIN:Bang('!ShowMeter', 'MinutesLabel')
            SKIN:Bang('!ShowMeter', 'SecondsLabel')
         else
            SKIN:Bang('!HideMeter', 'MinutesLabel')
            SKIN:Bang('!HideMeter', 'SecondsLabel')
         end
      end
   else
      SKIN:Bang('!HideMeter', 'Hours')
      SKIN:Bang('!HideMeter', 'LineHours')
      SKIN:Bang('!HideMeter', 'Minutes')
      SKIN:Bang('!HideMeter', 'LineMinutes')
      SKIN:Bang('!HideMeter', 'Seconds')
      SKIN:Bang('!HideMeter', 'HoursLabel')
      SKIN:Bang('!HideMeter', 'MinutesLabel')
      SKIN:Bang('!HideMeter', 'SecondsLabel')
      SKIN:Bang('!HideMeter', 'EndMessage')
   end

   if tttOn == 1 then
      local state = (running == 1) and 'Running' or ((finished == 1) and 'Finished' or ((remaining > 0 and remaining < PresetTotal()) and 'Paused' or 'Ready'))
      SKIN:Bang('!SetOption', 'overlay', 'ToolTipText',
         'Mode: Timer (' .. state .. ')#CRLF#Preset: ' .. Pad2(setHours) .. ':' .. Pad2(setMinutes) .. ':' .. Pad2(setSeconds) .. '#CRLF#Left-click: Set & controls#CRLF#Middle-click: Start / Pause')
   else
      SKIN:Bang('!SetOption', 'overlay', 'ToolTipText', '')
   end
end
