@echo off
rem Packer's NTLM transport does not encrypt WinRM messages over HTTP, so the
rem service must accept unencrypted traffic for the build. enable-iis.ps1
rem disables the WinRM service, so it does not run in the finished VM.
powershell.exe -NoProfile -Command "$ErrorActionPreference = 'Stop'; Enable-PSRemoting -SkipNetworkProfileCheck -Force; Set-Item -Path WSMan:\localhost\Service\AllowUnencrypted -Value $true"
exit /b %ERRORLEVEL%
