' Silent launcher for Desktop Goals PowerShell GUIs (zero console flash)
If WScript.Arguments.Count >= 1 Then
    Dim shell, scriptPath, cmd
    Set shell = CreateObject("WScript.Shell")
    scriptPath = WScript.Arguments(0)
    cmd = "powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & scriptPath & """"
    shell.Run cmd, 0, False
End If
