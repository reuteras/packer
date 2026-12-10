@echo off
rem Packer's NTLM transport does not encrypt WinRM messages over HTTP, so the
rem service must accept unencrypted traffic for the build. enable-iis.ps1
rem disables the WinRM service, so it does not run in the finished VM.
rem Block the WinRM port until the service is configured. Otherwise Packer can
rem connect while Enable-PSRemoting restarts the service, and its next command fails.
netsh.exe advfirewall firewall add rule name="Packer WinRM setup" dir=in action=block protocol=TCP localport=5985 >nul
powershell.exe -NoProfile -Command "$ErrorActionPreference = 'Stop'; Enable-PSRemoting -SkipNetworkProfileCheck -Force; Set-Item -Path WSMan:\localhost\Service\AllowUnencrypted -Value $true; Restart-Service -Name WinRM"
set RESULT=%ERRORLEVEL%
netsh.exe advfirewall firewall delete rule name="Packer WinRM setup" >nul
exit /b %RESULT%
