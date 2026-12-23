@echo off
cd /d "%~dp0"
del /q "android\app\src\main\res\drawable\*-LAPTOP-*.xml" "android\app\src\main\res\drawable-v21\*-LAPTOP-*.xml" 2>nul
rmdir /s /q "android\app\src\main\kotlin\com\example" 2>nul
rmdir /s /q "android\app\.cxx" 2>nul
call flutter clean
call flutter pub get
call flutter build apk --release
pause
