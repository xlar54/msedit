@echo off
setlocal
REM MEGA65 build: (optional) build assets, assemble with 64tass, write the D81 with c1541.
REM Rename PROJECT for a new project. The game must be the first file on the disk
REM (Xemu -autoload RUNs the first file). AUTOBOOT.C65, which a real MEGA65 starts from the
REM mounted disk, is a one-line BASIC program that RUNs it (src\autoboot.asm).
set PROJECT=MSEdit
REM The name on the disk: lower case here is what shows as upper case on the MEGA65
set DISKNAME=msedit
if not exist target mkdir target
REM c1541 writes its settings under the user profile: keep them inside target\
if not exist target\userprofile\AppData\Roaming mkdir target\userprofile\AppData\Roaming
set "USERPROFILE=%CD%\target\userprofile"
set "APPDATA=%USERPROFILE%\AppData\Roaming"

del target\*.d81 2>nul
del target\*.lst 2>nul
del target\*.lbl 2>nul
del target\%PROJECT% 2>nul

REM Assets: src\assets (PNG sheets, asm tables) -> src\gen\*, target\assets\*. Uncomment when
REM the project has src\assets (tools\build_assets.py is a starting point):
REM python tools\build_assets.py
REM if errorlevel 1 exit /b 1

.\64tass.exe --cbm-prg -C -I src src\main.asm -l target\%PROJECT%.lbl -L target\%PROJECT%.lst -o target\%PROJECT%
if errorlevel 1 exit /b 1
REM Plugins: each src\plugins\NAME.asm is NAME.MSP on the disk (src\plugin\msedit_api.inc)
for %%f in (src\plugins\*.asm) do (
    .\64tass.exe --cbm-prg -C -I src %%f -o target\%%~nf.msp >nul
    if errorlevel 1 (echo failed building %%f & exit /b 1)
)
REM The help text is a file of its own, loaded into bank 1 at boot
.\64tass.exe --nostart -C -I src src\edit\edit_help.asm -o target\%DISKNAME%.hlp
if errorlevel 1 exit /b 1
.\64tass.exe --cbm-prg -C src\autoboot.asm -o target\autoboot.prg >nul
if errorlevel 1 exit /b 1

cd target
..\c1541.exe -format "%DISKNAME%,01" d81 %PROJECT%.d81 >nul
if errorlevel 1 (cd .. & exit /b 1)
..\c1541.exe -attach %PROJECT%.d81 -write %PROJECT% %DISKNAME% >nul
if errorlevel 1 (cd .. & exit /b 1)
..\c1541.exe -attach %PROJECT%.d81 -write autoboot.prg autoboot.c65 >nul
if errorlevel 1 (cd .. & exit /b 1)
..\c1541.exe -attach %PROJECT%.d81 -write %DISKNAME%.hlp %DISKNAME%.hlp >nul
if errorlevel 1 (cd .. & exit /b 1)
for %%f in (*.msp) do (
    ..\c1541.exe -attach %PROJECT%.d81 -write %%f %%f >nul
    if errorlevel 1 (echo failed writing %%f & cd .. & exit /b 1)
)
REM A document to try the editor on
..\c1541.exe -attach %PROJECT%.d81 -write ..\src\assets\mega65.seq mega65.txt,s >nul
if errorlevel 1 (cd .. & exit /b 1)
REM asset files listed by tools\build_assets.py (written lower case = PETSCII upper case)
if exist assets\files.txt for /f %%f in (assets\files.txt) do (
    ..\c1541.exe -attach %PROJECT%.d81 -write assets\%%f %%f >nul
    if errorlevel 1 (echo failed writing %%f & cd .. & exit /b 1)
)
cd ..

REM keep only the D81, the listing and the labels (the Xemu test harness reads them)
for %%f in (target\*) do (
    if /i not "%%~xf"==".d81" if /i not "%%~xf"==".lst" if /i not "%%~xf"==".lbl" del "%%f"
)
for /d %%d in (target\*) do rmdir /s /q "%%d"

echo Built target\%PROJECT%.d81
