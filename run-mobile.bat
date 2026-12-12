@echo off
set "PATH=C:\src\flutter\bin;%PATH%"
cd /d "%~dp0mobile_app"
flutter run -d chrome
pause
