@echo off
setlocal enabledelayedexpansion

rem ---------------------------------------------------------------------------
rem PhunInteriors deploy.
rem
rem v1 spelled every copy step out inline in .vscode/settings.json. With six
rem mods that would be sixty-odd entries, so the whole pipeline lives here and
rem settings.json just calls this on save.
rem
rem Deploys to:
rem   %USERPROFILE%\Zomboid\mods\<Mod>              - playable
rem   %USERPROFILE%\Zomboid\mods\<Mod>Test          - test-id variant
rem   %USERPROFILE%\Zomboid\Workshop\PhunInteriors     - upload staging
rem   %USERPROFILE%\Zomboid\Workshop\PhunInteriorsTest - test upload staging
rem   %USERPROFILE%\Zomboid\Workshop\PhunInteriorsRealUSA - Real USA compat
rem                                                   upload staging
rem ---------------------------------------------------------------------------

rem PhunInteriorsRealUSA is the Real USA copy of the map as a mod of its own,
rem enabled only in a Real USA world (see shared/PhunInteriors/site.lua). Its
rem tracked source is a mod.info and art; the map is generated below.
rem
rem It is a Workshop item of its OWN, so nobody without Real USA downloads a
rem second copy of the map. MODS is every mod built into Zomboid\mods (the
rem test variant of the compat mod included, so it can be tried against the
rem dev main mod locally); WSMODS is what the main item uploads. The compat
rem item has no dev Workshop item.
set MODS=PhunInteriors PhunInteriorsRealUSA
set WSMODS=PhunInteriors

rem This file lives in scripts, one below the repo root, and every path
rem below is relative to the root.
for %%I in ("%~dp0..") do set "SRC=%%~fI\"
set MODDIR=%USERPROFILE%\Zomboid\mods
set WS=%USERPROFILE%\Zomboid\Workshop\PhunInteriors
set WSTEST=%USERPROFILE%\Zomboid\Workshop\PhunInteriorsTest
set WSRUSA=%USERPROFILE%\Zomboid\Workshop\PhunInteriorsRealUSA

echo [PhunInteriors] Deploying to %MODDIR%

rem --- Live mods -------------------------------------------------------------
rem xclude applies HERE, and this is the only line where it can. The Workshop
rem staging copies below pass it too, but they then throw their Contents folder
rem away and take it from %MODDIR%, so a file not filtered on this line ships
rem in all four trees. That is how phuninteriors.tiles.txt kept arriving after
rem being added to the list.
rem
rem xcopy matches each entry as a SUBSTRING of the whole source path, so keep
rem them specific: "phuninteriors.tiles.txt" is safe, and a bare
rem "phuninteriors.tiles" would take the real tiledefs with it.
for %%M in (%MODS%) do (
    rmdir /S /Q "%MODDIR%\%%M" 2>nul
    xcopy "%SRC%Contents\mods\%%M" "%MODDIR%\%%M" /Y /I /E /F /Q /EXCLUDE:%SRC%xclude >nul
    if errorlevel 1 echo [PhunInteriors] FAILED copying %%M
)

rem --- Real USA map ----------------------------------------------------------
rem Generated from the real map on every deploy, never tracked or hand edited:
rem the same lotpacks renamed to cells clear of Real USA, by scripts/rusamap.pl,
rem which reads the shift out of site.lua. Built here, before the test and
rem Workshop copies, because both take their Contents from %MODDIR%.
rem
rem No perl, or a failed run, removes the sub-mod from this deploy rather than
rem leaving it without a map: a Real USA mod with no map would upload and
rem refuse every room on every Real USA server that took it.
rem
rem perl ships with Git but only Git Bash puts it on PATH; runonsave gets the
rem Windows one. Same search as map.cmd.
set PERL=
for /f "delims=" %%P in ('where perl 2^>nul') do if not defined PERL set PERL=%%P
if not defined PERL if exist "%ProgramFiles%\Git\usr\bin\perl.exe" set PERL=%ProgramFiles%\Git\usr\bin\perl.exe
if not defined HOME set HOME=%USERPROFILE%
set RUSA_OK=
if defined PERL (
    "!PERL!" "%SRC%scripts\rusamap.pl" "%SRC%Contents\mods\PhunInteriors\common\media\maps\phuninteriors" "%MODDIR%\PhunInteriorsRealUSA\common\media\maps\phuninteriors_rusa" >nul
    if not errorlevel 1 set RUSA_OK=1
)
if not defined RUSA_OK (
    echo [PhunInteriors] *** Real USA map NOT generated -- PhunInteriorsRealUSA left out of this deploy ***
    rmdir /S /Q "%MODDIR%\PhunInteriorsRealUSA" 2>nul
)

rem --- Test-id variants ------------------------------------------------------
rem Copy the live mod, then overlay Tests\root\<Mod> which swaps in a mod.info
rem carrying the *test ids. Lets both versions sit side by side in one install.
rem
rem Neither copy here takes /EXCLUDE. The first does not need it, because
rem %MODDIR%\<Mod> was already filtered above. The second must not have it: its
rem source path contains "Tests", which is an xclude entry, so the substring
rem match would hit every file and the overlay would copy nothing at all.
rem A mod left out above has no live copy, and the overlay alone would make a
rem test mod that is nothing but a mod.info, so it is skipped here too.
for %%M in (%MODS%) do (
    rmdir /S /Q "%MODDIR%\%%MTest" 2>nul
    if exist "%MODDIR%\%%M" (
        xcopy "%MODDIR%\%%M" "%MODDIR%\%%MTest" /Y /I /E /F /Q >nul
        if exist "%SRC%Tests\root\%%M" (
            xcopy "%SRC%Tests\root\%%M" "%MODDIR%\%%MTest" /Y /I /E /F /Q >nul
        )
    )
)

rem --- Workshop staging, live ------------------------------------------------
rem media\maps ships. It used to be stripped from both staging trees
rem because the lotpacks were the reference mod's map and could not be
rem redistributed. Cells 87,46 and 88,46 are ours now, and the rooms do not
rem exist without them, so a Workshop build that drops them has no rooms.
rmdir /S /Q "%WS%" 2>nul
xcopy "%SRC%" "%WS%" /Y /I /E /F /Q /EXCLUDE:%SRC%xclude >nul
rmdir /S /Q "%WS%\Tests" 2>nul
rmdir /S /Q "%WS%\scripts" 2>nul
rmdir /S /Q "%WS%\RealUSA" 2>nul
rmdir /S /Q "%WS%\Contents" 2>nul
for %%M in (%WSMODS%) do (
    if exist "%MODDIR%\%%M" xcopy "%MODDIR%\%%M" "%WS%\Contents\mods\%%M" /Y /I /E /F /Q >nul
)

rem --- Workshop staging, test ------------------------------------------------
rem Same mod folder names as live, but each carries the test mod.info, and the
rem workshop.txt / preview.png come from Tests\.
rmdir /S /Q "%WSTEST%" 2>nul
xcopy "%SRC%" "%WSTEST%" /Y /I /E /F /Q /EXCLUDE:%SRC%xclude >nul
rmdir /S /Q "%WSTEST%\Tests" 2>nul
rmdir /S /Q "%WSTEST%\scripts" 2>nul
rmdir /S /Q "%WSTEST%\RealUSA" 2>nul
rmdir /S /Q "%WSTEST%\Contents" 2>nul
for %%M in (%WSMODS%) do (
    if exist "%MODDIR%\%%MTest" xcopy "%MODDIR%\%%MTest" "%WSTEST%\Contents\mods\%%M" /Y /I /E /F /Q >nul
)
copy /Y "%SRC%Tests\workshop.txt" "%WSTEST%\workshop.txt" >nul
if exist "%SRC%Tests\preview.png" copy /Y "%SRC%Tests\preview.png" "%WSTEST%\preview.png" >nul

rem --- Workshop staging, Real USA compat --------------------------------------
rem Its own item: only the compat mod, with workshop.txt and preview.png from
rem RealUSA\ at the repo root. Nothing else from the repo goes in it -- it is a
rem map and a mod.info, and the docs it points at live with the main mod.
rem Skipped, and the old staging cleared, when the map was not generated, so a
rem stale or mapless tree cannot be uploaded.
rmdir /S /Q "%WSRUSA%" 2>nul
if exist "%MODDIR%\PhunInteriorsRealUSA" (
    xcopy "%MODDIR%\PhunInteriorsRealUSA" "%WSRUSA%\Contents\mods\PhunInteriorsRealUSA" /Y /I /E /F /Q >nul
    copy /Y "%SRC%RealUSA\workshop.txt" "%WSRUSA%\workshop.txt" >nul
    if exist "%SRC%RealUSA\preview.png" copy /Y "%SRC%RealUSA\preview.png" "%WSRUSA%\preview.png" >nul
)

echo [PhunInteriors] Done.
endlocal
