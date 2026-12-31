function Initialize()
   optionsPath = SKIN:GetVariable('CURRENTPATH') .. 'Options\\options.inc'
   clock24 = tonumber(SKIN:GetVariable('Clock24Hour')) or 1
   showSeconds = tonumber(SKIN:GetVariable('ClockShowSeconds')) or 1
   showAMPM = tonumber(SKIN:GetVariable('ClockShowAMPM')) or 1
   showDate = tonumber(SKIN:GetVariable('ClockShowDate')) or 1
   dateFormat = tonumber(SKIN:GetVariable('ClockDateFormat')) or 1
   labelsOn = tonumber(SKIN:GetVariable('LabelsOn')) or 1
   tttOn = tonumber(SKIN:GetVariable('TTTOn')) or 1
   lastDateText = ''
   lastFormatLabel = ''
   UpdateOverlayControls()
end

function Pad2(n)
   if n < 10 then
      return '0' .. tostring(n)
   end
   return tostring(n)
end

function FormatDateString(t)
   local days = {'SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'}
   local months = {'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'}
   if dateFormat == 2 then
      return Pad2(t.day) .. '/' .. Pad2(t.month) .. '/' .. tostring(t.year)
   elseif dateFormat == 3 then
      return Pad2(t.month) .. '/' .. Pad2(t.day) .. '/' .. tostring(t.year)
   else
      return days[t.wday] .. ', ' .. Pad2(t.day) .. ' ' .. months[t.month] .. ' ' .. tostring(t.year)
   end
end

function DateFormatName()
   if dateFormat == 2 then
      return 'DD/MM/YYYY'
   elseif dateFormat == 3 then
      return 'MM/DD/YYYY'
   else
      return 'DAY, DD MMM YYYY'
   end
end

function UpdateOverlayControls()
   if clock24 == 1 then
      SKIN:Bang('!SetOption', 'Mode24Button', 'FontColor', '50,255,50,255')
      SKIN:Bang('!SetOption', 'Mode12Button', 'FontColor', '200,50,50,120')
   else
      SKIN:Bang('!SetOption', 'Mode24Button', 'FontColor', '50,200,50,120')
      SKIN:Bang('!SetOption', 'Mode12Button', 'FontColor', '50,255,50,255')
   end

   if showSeconds == 1 then
      SKIN:Bang('!SetOption', 'SecCheckBox', 'ImageName', '#@#Images\\boxchecked.png')
   else
      SKIN:Bang('!SetOption', 'SecCheckBox', 'ImageName', '#@#Images\\boxunchecked.png')
   end

   if showAMPM == 1 then
      SKIN:Bang('!SetOption', 'AMPMCheckBox', 'ImageName', '#@#Images\\boxchecked.png')
   else
      SKIN:Bang('!SetOption', 'AMPMCheckBox', 'ImageName', '#@#Images\\boxunchecked.png')
   end

   if showDate == 1 then
      SKIN:Bang('!SetOption', 'DateCheckBox', 'ImageName', '#@#Images\\boxchecked.png')
   else
      SKIN:Bang('!SetOption', 'DateCheckBox', 'ImageName', '#@#Images\\boxunchecked.png')
   end

   SKIN:Bang('!SetOption', 'DateFmtValue', 'Text', DateFormatName())
end

function Set24Hour(val)
   clock24 = tonumber(val) or 1
   SKIN:Bang('!WriteKeyValue', 'Variables', 'Clock24Hour', tostring(clock24), optionsPath)
   SKIN:Bang('!SetVariable', 'Clock24Hour', tostring(clock24))
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function ToggleSeconds()
   if showSeconds == 1 then showSeconds = 0 else showSeconds = 1 end
   SKIN:Bang('!WriteKeyValue', 'Variables', 'ClockShowSeconds', tostring(showSeconds), optionsPath)
   SKIN:Bang('!SetVariable', 'ClockShowSeconds', tostring(showSeconds))
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function ToggleAMPM()
   if showAMPM == 1 then showAMPM = 0 else showAMPM = 1 end
   SKIN:Bang('!WriteKeyValue', 'Variables', 'ClockShowAMPM', tostring(showAMPM), optionsPath)
   SKIN:Bang('!SetVariable', 'ClockShowAMPM', tostring(showAMPM))
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function ToggleDate()
   if showDate == 1 then showDate = 0 else showDate = 1 end
   SKIN:Bang('!WriteKeyValue', 'Variables', 'ClockShowDate', tostring(showDate), optionsPath)
   SKIN:Bang('!SetVariable', 'ClockShowDate', tostring(showDate))
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function CycleDateFormat()
   dateFormat = dateFormat + 1
   if dateFormat > 3 then dateFormat = 1 end
   SKIN:Bang('!WriteKeyValue', 'Variables', 'ClockDateFormat', tostring(dateFormat), optionsPath)
   SKIN:Bang('!SetVariable', 'ClockDateFormat', tostring(dateFormat))
   UpdateOverlayControls()
   Update()
   SKIN:Bang('!Update')
   SKIN:Bang('!Redraw')
end

function Update()
   local hideDisplay = tonumber(SKIN:GetVariable('HideDisplay')) or 0
   local t = os.date('*t')

   local h = t.hour
   local ampm = 'AM'
   if clock24 == 0 then
      if h >= 12 then
         ampm = 'PM'
      end
      h = h % 12
      if h == 0 then h = 12 end
   end

   local hStr = Pad2(h)
   local mStr = Pad2(t.min)
   local sStr = Pad2(t.sec)
   local dateStr = FormatDateString(t)

   if hideDisplay == 0 then
      SKIN:Bang('!ShowMeter', 'Hours')
      SKIN:Bang('!SetOption', 'Hours', 'Text', hStr)
      SKIN:Bang('!ShowMeter', 'LineHours')

      SKIN:Bang('!ShowMeter', 'Minutes')
      SKIN:Bang('!SetOption', 'Minutes', 'Text', mStr)

      if showSeconds == 1 then
         SKIN:Bang('!ShowMeter', 'LineMinutes')
         SKIN:Bang('!ShowMeter', 'Seconds')
         SKIN:Bang('!SetOption', 'Seconds', 'Text', sStr)
      else
         SKIN:Bang('!HideMeter', 'LineMinutes')
         SKIN:Bang('!HideMeter', 'Seconds')
         SKIN:Bang('!SetOption', 'Seconds', 'Text', '')
      end

      if clock24 == 0 and showAMPM == 1 then
         SKIN:Bang('!ShowMeter', 'AMPM')
         SKIN:Bang('!SetOption', 'AMPM', 'Text', ampm)
      else
         SKIN:Bang('!HideMeter', 'AMPM')
         SKIN:Bang('!SetOption', 'AMPM', 'Text', '')
      end

      if labelsOn == 1 then
         SKIN:Bang('!SetOption', 'HoursLabel', 'Text', 'HOURS')
         SKIN:Bang('!SetOption', 'MinutesLabel', 'Text', 'MINUTES')
         SKIN:Bang('!ShowMeter', 'HoursLabel')
         SKIN:Bang('!ShowMeter', 'MinutesLabel')
         if showSeconds == 1 then
            SKIN:Bang('!SetOption', 'SecondsLabel', 'Text', 'SECONDS')
            SKIN:Bang('!ShowMeter', 'SecondsLabel')
         else
            SKIN:Bang('!HideMeter', 'SecondsLabel')
            SKIN:Bang('!SetOption', 'SecondsLabel', 'Text', '')
         end
      else
         SKIN:Bang('!HideMeter', 'HoursLabel')
         SKIN:Bang('!HideMeter', 'MinutesLabel')
         SKIN:Bang('!HideMeter', 'SecondsLabel')
      end

      if showDate == 1 then
         local visW = SKIN:GetMeter('Hours'):GetW() + SKIN:GetMeter('LineHours'):GetW() + SKIN:GetMeter('Minutes'):GetW()
         if showSeconds == 1 then
            visW = visW + SKIN:GetMeter('LineMinutes'):GetW() + SKIN:GetMeter('Seconds'):GetW()
         end
         if clock24 == 0 and showAMPM == 1 then
            visW = visW + SKIN:GetMeter('AMPM'):GetW() + (6 * (tonumber(SKIN:GetVariable('Size')) or 1))
         end
         if visW < 20 then visW = 120 end
         SKIN:Bang('!ShowMeter', 'DateDisplay')
         SKIN:Bang('!SetOption', 'DateDisplay', 'Text', dateStr)
         SKIN:Bang('!SetOption', 'DateDisplay', 'X', tostring(math.floor(visW / 2)))
         SKIN:Bang('!SetVariable', 'CurrentSkinWidth', tostring(math.floor(visW)))
      else
         SKIN:Bang('!HideMeter', 'DateDisplay')
         SKIN:Bang('!SetOption', 'DateDisplay', 'Text', '')
      end
   else
      SKIN:Bang('!HideMeter', 'Hours')
      SKIN:Bang('!HideMeter', 'LineHours')
      SKIN:Bang('!HideMeter', 'Minutes')
      SKIN:Bang('!HideMeter', 'LineMinutes')
      SKIN:Bang('!HideMeter', 'Seconds')
      SKIN:Bang('!HideMeter', 'AMPM')
      SKIN:Bang('!HideMeter', 'HoursLabel')
      SKIN:Bang('!HideMeter', 'MinutesLabel')
      SKIN:Bang('!HideMeter', 'SecondsLabel')
      SKIN:Bang('!HideMeter', 'DateDisplay')
   end

   if tttOn == 1 then
      local modeText = (clock24 == 1) and '24-Hour' or '12-Hour'
      SKIN:Bang('!SetOption', 'overlay', 'ToolTipText',
         'Mode: Clock (' .. modeText .. ')#CRLF#Date: ' .. dateStr .. '#CRLF#Click: Clock settings')
   else
      SKIN:Bang('!SetOption', 'overlay', 'ToolTipText', '')
   end
end
