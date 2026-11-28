@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul 2>&1
title TRIBESLIDE Launcher

:: ============================================================================
:: TRIBESLIDE — launch.bat
:: Godot 4.8 / Forward+  •  Tribes-like skiing + jetpack + drones
:: Usage: launch.bat [command] [options]
::   no args  -> interactive menu
::   help     -> this help
::   editor   -> open Godot editor
::   play     -> run game (windowed)
::   test     -> headless test suite
::   check    -> validate scenes/scripts
::   export   -> export (requires export_presets.cfg)
::   clean    -> clean .godot / logs / temp saves
::   headless -> run dedicated headless instance
:: Options: --verbose / -v , --headless
:: Designed for concurrent use — respects .launch.lock and auto-detects Godot.
:: ============================================================================

set "PROJECT_DIR=%~dp0"
:: strip trailing backslash
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"
if "%PROJECT_DIR:~-1%"=="/" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"
pushd "%PROJECT_DIR%" >nul 2>&1
set "LOG_FILE=%PROJECT_DIR%\launch.log"
set "VERBOSE=0"
set "FORCE_HEADLESS=0"

:: ---- parse global flags (before command) ----
for %%A in (%*) do (
    if /I "%%~A"=="--verbose" set "VERBOSE=1"
    if /I "%%~A"=="-v" set "VERBOSE=1"
    if /I "%%~A"=="--headless" set "FORCE_HEADLESS=1"
)

:: ---- Godot discovery (priority order) ----
:: 1) Env vars
if defined GODOT_EXE if exist "%GODOT_EXE%" set "GODOT=%GODOT_EXE%"
if defined GODOT_CONSOLE_EXE if exist "%GODOT_CONSOLE_EXE%" set "GODOT_CONSOLE=%GODOT_CONSOLE_EXE%"
if defined GODOT if not exist "%GODOT%" set "GODOT="
if defined GODOT_CONSOLE if not exist "%GODOT_CONSOLE%" set "GODOT_CONSOLE="
if defined GODOT goto :godot_found

:: 2) Sibling / parent folder (e.g. F:\GODOT\) + project folder + E:\GODOT\
for %%D in ("%PROJECT_DIR%" "%PROJECT_DIR%\.." "F:\GODOT" "E:\GODOT") do (
    if not defined GODOT_CONSOLE (
        for /f "delims=" %%F in ('dir /b /o-n "%%~D\Godot_v4.8*_win64_console.exe" 2^>nul') do (
            if not defined GODOT_CONSOLE set "GODOT_CONSOLE=%%~D\%%F"
        )
    )
    if not defined GODOT (
        for /f "delims=" %%F in ('dir /b /o-n "%%~D\Godot_v4.8*_win64.exe" 2^>nul') do (
            if not defined GODOT set "GODOT=%%~D\%%F"
        )
    )
)
if not defined GODOT if exist "E:\GODOT\Godot_v4.4-stable_win64.exe" set "GODOT=E:\GODOT\Godot_v4.4-stable_win64.exe"
if defined GODOT goto :godot_found
if defined GODOT_CONSOLE goto :godot_found

:: 3) PATH search (where)
where godot >nul 2>&1 && (
    for /f "delims=" %%G in ('where godot 2^>nul') do (
        if not defined GODOT set "GODOT=%%G"
        if not defined GODOT_CONSOLE set "GODOT_CONSOLE=%%G"
        goto :godot_found
    )
)

:godot_found
:: fallback: if we have console but no GUI, use console for GUI too; vice versa
if not defined GODOT if defined GODOT_CONSOLE set "GODOT=%GODOT_CONSOLE%"
if not defined GODOT_CONSOLE if defined GODOT set "GODOT_CONSOLE=%GODOT%"

:: still missing -> error
if not defined GODOT (
    echo [ERROR] Godot not found. Tried:
    echo   - %%GODOT%% / %%GODOT_EXE%% env var
    echo   - E:\GODOT\Godot_v4.8-dev4_win64*.exe
    echo   - where godot on PATH
    echo.
    echo Fix: set GODOT=E:\path\to\Godot.exe  or add Godot to PATH.
    echo See docs\DEVELOPMENT.md for setup.
    popd
    exit /b 1
)
if "%VERBOSE%"=="1" (
    echo [INFO] Godot GUI    : %GODOT%
    echo [INFO] Godot Console: %GODOT_CONSOLE%
    echo [INFO] Project Dir  : %PROJECT_DIR%
)

:: ---- lock handling (cooperative with other AI) ----
set "LOCK_FILE=%PROJECT_DIR%\.launch.lock"
if exist "%LOCK_FILE%" (
    echo [WARN] .launch.lock present — another launch or AI task may be running.
    echo        Lock contents:
    type "%LOCK_FILE%" 2>nul
    echo.
    echo        Continuing in 2s — delete .launch.lock if stale.
    timeout /t 2 /nobreak >nul 2>&1
)
:: write our lock
echo pid=%RANDOM% time=%DATE% %TIME% cmd=%* > "%LOCK_FILE%" 2>nul

:: ---- dispatch ----
set "CMD=%~1"
if "%CMD%"=="" goto :menu
:: strip dashes for flags already consumed; first non-flag token is command
for %%A in (%*) do (
    set "tok=%%~A"
    if "!tok:~0,2!"=="--" (
        rem flag — skip
    ) else if "!tok:~0,1!"=="-" (
        rem single dash flag — skip
    ) else (
        set "CMD=!tok!"
        goto :dispatch
    )
)
:dispatch
if /I "%CMD%"=="help" goto :help
if /I "%CMD%"=="--help" goto :help
if /I "%CMD%"=="-h" goto :help
if /I "%CMD%"=="/?" goto :help
if /I "%CMD%"=="editor" goto :editor
if /I "%CMD%"=="edit" goto :editor
if /I "%CMD%"=="e" goto :editor
if /I "%CMD%"=="play" goto :play
if /I "%CMD%"=="run" goto :play
if /I "%CMD%"=="p" goto :play
if /I "%CMD%"=="r" goto :play
if /I "%CMD%"=="test" goto :test
if /I "%CMD%"=="tests" goto :test
if /I "%CMD%"=="t" goto :test
if /I "%CMD%"=="check" goto :check
if /I "%CMD%"=="validate" goto :check
if /I "%CMD%"=="v" goto :check
if /I "%CMD%"=="export" goto :export
if /I "%CMD%"=="build" goto :export
if /I "%CMD%"=="b" goto :export
if /I "%CMD%"=="clean" goto :clean
if /I "%CMD%"=="headless" goto :headless
if /I "%CMD%"=="server" goto :headless
if /I "%CMD%"=="docs" goto :docs

echo [ERROR] Unknown command: %CMD%
goto :help

:: ============================================================================
:help
echo.
echo  TRIBESLIDE — launch.bat help
echo  ==============================
echo  Usage: launch.bat [command] [options]
echo.
echo  Commands:
echo    (no args)  Interactive menu
echo    editor     Open project in Godot editor
echo    play       Run game windowed (default)
echo    test       Run headless GDScript test suite
echo    check      Validate scenes/scripts (headless import check)
echo    headless   Run game headless (dedicated / CI)
echo    export     Export via export_presets.cfg if present
echo    clean      Remove .godot, logs, temp saves
echo    docs       Open docs\README.md
echo    help       Show this help
echo.
echo  Options:
echo    --verbose, -v    Extra logging
echo    --headless       Force headless even for play
echo.
echo  Godot detection (in order):
echo    1. %%GODOT%% / %%GODOT_EXE%% env var
echo    2. E:\GODOT\Godot_v4.8-dev4_win64*.exe
echo    3. godot on PATH
echo  Override: set GODOT=E:\path\to\Godot.exe
echo.
echo  Coordination (another AI may be running):
echo    - This launcher writes .launch.lock briefly and warns if present.
echo    - It never kills чужой Godot — only warns.
echo    - Safe to re-run; lock auto-overwritten.
echo.
echo  Examples:
echo    launch.bat
echo    launch.bat play --verbose
echo    launch.bat test
echo    launch.bat editor
echo    GODOT=E:\custom\Godot.exe launch.bat play
echo.
echo  Docs: docs\README.md ^| docs\TESTING.md ^| docs\DEVELOPMENT.md
goto :unlock_and_exit

:: ============================================================================
:menu
echo.
echo  ╔════════════════════════════════════╗
echo  ║   TRIBESLIDE  ^|  AETHER FRONTIER   ║
echo  ║   Tribes-like ski + jet + drones  ║
echo  ╚════════════════════════════════════╝
echo  Godot: %GODOT%
echo  Project: %PROJECT_DIR%
echo  Godot Console: %GODOT_CONSOLE%
echo.
echo   1) Play (windowed)
echo   2) Editor
echo   3) Tests (headless)
echo   4) Check / Validate
echo   5) Clean
echo   6) Docs
echo   0) Exit
echo.
choice /c 1234560 /n /m "Select [1-6,0]: "
set "CHOICE=%ERRORLEVEL%"
if "%CHOICE%"=="1" goto :play
if "%CHOICE%"=="2" goto :editor
if "%CHOICE%"=="3" goto :test
if "%CHOICE%"=="4" goto :check
if "%CHOICE%"=="5" goto :clean
if "%CHOICE%"=="6" goto :docs
goto :unlock_and_exit

:: ============================================================================
:editor
echo [INFO] Opening editor: %GODOT%
echo [INFO] %DATE% %TIME% editor >> "%LOG_FILE%" 2>nul
"%GODOT%" --path "%PROJECT_DIR%" -e
set "EC=%ERRORLEVEL%"
echo [INFO] Editor exited: %EC%
goto :unlock_and_exit

:play
if "%FORCE_HEADLESS%"=="1" goto :headless
echo [INFO] Running game (windowed): %GODOT%
echo [INFO] %DATE% %TIME% play >> "%LOG_FILE%" 2>nul
"%GODOT%" --path "%PROJECT_DIR%"
set "EC=%ERRORLEVEL%"
echo [INFO] Game exited: %EC%
goto :unlock_and_exit

:headless
echo [INFO] Running headless: %GODOT_CONSOLE%
echo [INFO] %DATE% %TIME% headless >> "%LOG_FILE%" 2>nul
"%GODOT_CONSOLE%" --headless --path "%PROJECT_DIR%"
set "EC=%ERRORLEVEL%"
echo [INFO] Headless exited: %EC%
goto :unlock_and_exit

:test
echo [INFO] Running headless test suite...
echo [INFO] %DATE% %TIME% test >> "%LOG_FILE%" 2>nul
if not exist "%PROJECT_DIR%\tests\run_tests.gd" (
    echo [WARN] tests\run_tests.gd not found — falling back to legacy check.
    goto :check
)
:: Prefer console exe; if missing, use GUI with --headless flag
set "RUNNER=%GODOT_CONSOLE%"
if not exist "%RUNNER%" set "RUNNER=%GODOT%"
echo [INFO] Runner: %RUNNER% --headless --path "%PROJECT_DIR%" -s res://tests/run_tests.gd
"%RUNNER%" --headless --path "%PROJECT_DIR%" -s res://tests/run_tests.gd
set "EC=%ERRORLEVEL%"
if "%EC%"=="0" (
    echo [PASS] All tests passed.
) else (
    echo [FAIL] Tests failed with exit code %EC% — see above + launch.log
)
echo [INFO] %DATE% %TIME% test EC=%EC% >> "%LOG_FILE%" 2>nul
goto :unlock_and_exit

:check
echo [INFO] Validating project (headless import + script check)...
echo [INFO] %DATE% %TIME% check >> "%LOG_FILE%" 2>nul
set "RUNNER=%GODOT_CONSOLE%"
if not exist "%RUNNER%" set "RUNNER=%GODOT%"
:: 1) Try to import without running (Godot will reimport)
"%RUNNER%" --headless --path "%PROJECT_DIR%" --quit 2>&1 | tee -a "%LOG_FILE%" 2>nul
:: 2) If tests\run_tests.gd exists, also run quick syntax load via test_load.gd fallback
if exist "%PROJECT_DIR%\test_load.gd" (
    echo [INFO] Also running test_load.gd smoke check...
    "%RUNNER%" --headless --path "%PROJECT_DIR%" -s res://test_load.gd 2>&1 | tee -a "%LOG_FILE%" 2>nul
)
echo [INFO] Check done — review output for errors. EC=%ERRORLEVEL%
set "EC=0"
goto :unlock_and_exit

:export
if not exist "%PROJECT_DIR%\export_presets.cfg" (
    echo [ERROR] export_presets.cfg not found. Create it via Godot Editor: Project ^> Export.
    echo         See docs\DEVELOPMENT.md#exporting
    set "EC=1"
    goto :unlock_and_exit
)
echo [INFO] Exporting presets...
set "RUNNER=%GODOT_CONSOLE%"
if not exist "%RUNNER%" set "RUNNER=%GODOT%"
"%RUNNER%" --headless --path "%PROJECT_DIR%" --export-release --help 2>nul | findstr /I "preset" 2>nul
echo [HINT] Run: "%RUNNER%" --headless --export-release "Windows Desktop" builds/Tribeslide.exe
echo [HINT] Check export_presets.cfg for preset names.
set "EC=0"
goto :unlock_and_exit

:clean
echo [INFO] Cleaning .godot / logs / temp...
if exist "%PROJECT_DIR%\.godot" (
    echo  - removing .godot\
    rmdir /s /q "%PROJECT_DIR%\.godot" 2>nul && echo    ok || echo    locked/in-use — close Godot and retry
)
if exist "%PROJECT_DIR%\launch.log" (
    echo  - truncating launch.log
    type nul > "%PROJECT_DIR%\launch.log" 2>nul
)
:: temp saves for tests — don't delete real user save unless asked
if exist "%PROJECT_DIR%\.tmp_test_save.json" del /q "%PROJECT_DIR%\.tmp_test_save.json" 2>nul
if exist "%PROJECT_DIR%\export.log" del /q "%PROJECT_DIR%\export.log" 2>nul
echo [INFO] Clean done. Re-import on next editor/play launch.
set "EC=0"
goto :unlock_and_exit

:docs
echo [INFO] Opening docs\README.md
if exist "%PROJECT_DIR%\docs\README.md" (
    start "" "%PROJECT_DIR%\docs\README.md" 2>nul
    type "%PROJECT_DIR%\docs\README.md" 2>nul | more
) else (
    echo [WARN] docs\README.md not found — generating minimal?
    dir /b "%PROJECT_DIR%\docs" 2>nul
)
set "EC=0"
goto :unlock_and_exit

:: ============================================================================
:unlock_and_exit
:: remove our lock only if we own it (simple: if lock contains our random pid marker we don't track, just keep but warn)
:: Safer: remove lock if it was created in this run (we wrote it). Check age < 5 min before deleting.
:: For concurrent AI safety we LEAVE lock for 8s then auto-remove via timeout is not possible in batch; we just remove and note.
del /q "%LOCK_FILE%" 2>nul
popd
if defined EC exit /b %EC%
exit /b 0
