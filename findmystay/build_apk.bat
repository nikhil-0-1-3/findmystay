@echo off
cd /d "%~dp0"
if not exist pubspec.yaml (echo Put this file in the folder that has pubspec.yaml & pause & exit /b 1)
set "RES=android\app\src\main\res"
set "BAK=%~dp0..\apk-backup"
if not exist "%BAK%" mkdir "%BAK%"

rem restore the complete styles.xml from the copy
if exist "%RES%\values\styles - Copy.xml" (
  copy /y "%RES%\values\styles.xml" "%BAK%\styles-old.xml" >nul
  move /y "%RES%\values\styles - Copy.xml" "%RES%\values\styles.xml" >nul
)
rem duplicate icons: keep the .png logo
for %%d in (mdpi hdpi xhdpi xxhdpi xxxhdpi) do (
  if exist "%RES%\mipmap-%%d\ic_launcher.png" if exist "%RES%\mipmap-%%d\ic_launcher.xml" move /y "%RES%\mipmap-%%d\ic_launcher.xml" "%BAK%\%%d-ic_launcher.xml" >nul
)
move /y "%RES%\drawable\*laptop*.xml" "%BAK%" >nul 2>nul
move /y "%RES%\drawable-v21\*laptop*.xml" "%BAK%\" >nul 2>nul
move /y "android\app\src\main\java\io\flutter\plugins\* - Copy.java" "%BAK%" >nul 2>nul
if exist "android\app\src\main\kotlin\com\example" rmdir /s /q "android\app\src\main\kotlin\com\example"
if exist "android\app\.cxx" rmdir /s /q "android\app\.cxx"

set "PUB_CACHE=C:\pubcache"
call flutter clean
call flutter pub get || goto :fail
call flutter build apk --release --dart-define=API_BASE_URL=https://findmystay-api.onrender.com || goto :fail
echo.
echo APK ready: %~dp0build\app\outputs\flutter-apk\app-release.apk
explorer "build\app\outputs\flutter-apk"
pause
exit /b 0
:fail
echo.
echo Build failed. Send the lines under "What went wrong".
pause
