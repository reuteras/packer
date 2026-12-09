@echo off
powershell.exe -NoProfile -Command "$ErrorActionPreference = 'Stop'; Enable-PSRemoting -SkipNetworkProfileCheck -Force"
exit /b %ERRORLEVEL%
