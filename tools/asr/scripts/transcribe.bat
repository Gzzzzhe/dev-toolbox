@echo off
setlocal EnableExtensions
rem Resolve toolkit root (this script lives in <root>\scripts)
set "ASR_HOME=%~dp0.."
for %%I in ("%ASR_HOME%") do set "ASR_HOME=%%~fI"

if "%~1"=="" goto usage
if not exist "%~1" (
  echo [ERROR] Input file not found: %~1
  exit /b 1
)

set "INPUT=%~f1"
set "MODEL=%ASR_HOME%\models\ggml-small.bin"
set "LANG=%~2"
if "%LANG%"=="" set "LANG=zh"
set "THREADS=%NUMBER_OF_PROCESSORS%"
if "%THREADS%"=="" set "THREADS=4"

if not exist "%MODEL%" (
  echo [ERROR] Model not found: %MODEL%
  exit /b 1
)
if not exist "%ASR_HOME%\bin\whisper-cli.exe" (
  echo [ERROR] whisper-cli.exe not found in %ASR_HOME%\bin
  exit /b 1
)
if not exist "%ASR_HOME%\bin\ffmpeg.exe" (
  echo [ERROR] ffmpeg.exe not found in %ASR_HOME%\bin
  exit /b 1
)

set "OUT=%~dpn1"
set "WAV=%TEMP%\asr_%~n1_%RANDOM%.wav"
set "RC=0"

echo [1/2] Converting to 16 kHz mono wav...
"%ASR_HOME%\bin\ffmpeg.exe" -hide_banner -loglevel error -y -i "%INPUT%" -ar 16000 -ac 1 -c:a pcm_s16le "%WAV%"
if errorlevel 1 (
  echo [ERROR] ffmpeg conversion failed.
  set "RC=1"
  goto cleanup
)

echo [2/2] Transcribing (model=small, lang=%LANG%, threads=%THREADS%)...
if "%~3"=="" (
  "%ASR_HOME%\bin\whisper-cli.exe" -m "%MODEL%" -f "%WAV%" -l %LANG% -t %THREADS% -bs 5 -otxt -osrt -of "%OUT%"
) else (
  "%ASR_HOME%\bin\whisper-cli.exe" -m "%MODEL%" -f "%WAV%" -l %LANG% -t %THREADS% -bs 5 -otxt -osrt -of "%OUT%" --prompt "%~3"
)
set "RC=%ERRORLEVEL%"

:cleanup
if exist "%WAV%" del "%WAV%" >nul 2>nul
if not "%RC%"=="0" (
  echo [ERROR] Transcription failed, exit code %RC%
  exit /b %RC%
)
echo [OK] Output written to:
echo      "%OUT%.txt"
echo      "%OUT%.srt"
exit /b 0

:usage
echo Usage: transcribe.bat "input_file" [language] ["prompt"]
echo.
echo   input_file : audio or video file (m4a, mp3, wav, mp4, mkv, ...)
echo   language   : Whisper language code, default zh (use en, ja, auto, ...)
echo   prompt     : optional hint text, helps with technical terms
echo.
echo Examples:
echo   transcribe.bat "D:\video\audio.m4a"
echo   transcribe.bat "D:\video\audio.m4a" zh "WSL, Linux, Docker tutorial"
exit /b 1
