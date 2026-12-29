' GulOS FOR WINDOWS Toolkit - Silent NoConsole Launcher (pure ASCII)
' Launches WPF GUI elevated via UAC with zero cmd.exe flash.
Option Explicit
Dim fso, scriptDir, guiPath, shellApp, psArgs
Set fso = CreateObject("Scripting.FileSystemObject")
scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
guiPath = fso.BuildPath(scriptDir, "GulOS-Toolkit-GUI.ps1")
psArgs = "-STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & guiPath & """"
Set shellApp = CreateObject("Shell.Application")
shellApp.ShellExecute "powershell.exe", psArgs, scriptDir, "runas", 0
