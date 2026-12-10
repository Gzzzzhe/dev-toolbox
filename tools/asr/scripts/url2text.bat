@echo off
setlocal EnableExtensions
set "ASR_HOME=%~dp0.."
for %%I in ("%ASR_HOME%") do set "ASR_HOME=%%~fI"

if "%~1"=="" goto usage
if not exist "%ASR_HOME%\bin\yt-dlp.exe" (
  echo [ERROR] yt-dlp.exe not found in %ASR_HOME%\bin
  exit /b 1
)

set "LIST=%TEMP%\asr_yt_%RANDOM%.txt"
set "FILE="

echo [1/2] Downloading best audio to current directory...
"%ASR_HOME%\bin\yt-dlp.exe" --no-playlist -f "bestaudio/best" -o "%CD%\%%(title)s.%%(ext)s" --print after_move:filepath "%~1" > "%LIST%"
if errorlevel 1 (
  echo [ERROR] Download failed.
  del "%LIST%" >nul 2>nul
  exit /b 2
)

for /f "usebackq delims=" %%F in ("%LIST%") do if not defined FILE set "FILE=%%F"
del "%LIST%" >nul 2>nul
if not defined FILE (
  echo [ERROR] Could not resolve the downloaded file path.
  exit /b 3
)

echo [2/2] Downloaded: %FILE%
call "%~dp0transcribe.bat" "%FILE%" %~2
exit /b %ERRORLEVEL%

:usage
echo Usage: url2text.bat "video_url" [language]
echo.
echo   Downloads the best audio stream into the current directory,
echo   then calls transcribe.bat on it.
echo.
echo Example:
echo   url2text.bat "https://www.bilibili.com/video/BV1tW42197za/" zh
exit /b 1
