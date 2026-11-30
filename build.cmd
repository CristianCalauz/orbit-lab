@echo off
setlocal
set "orbit_toolchain=%~dp0.toolchain\opam-root"
if exist "%orbit_toolchain%\orbit\bin\dune.exe" set "PATH=%orbit_toolchain%\orbit\bin;%orbit_toolchain%\.cygwin\root\bin;%PATH%"

dune build --root "%~dp0." --profile release @runtest web/main.bc.js
if errorlevel 1 exit /b %errorlevel%

copy /y "%~dp0_build\default\web\main.bc.js" "%~dp0dist\orbit.js" > nul
exit /b %errorlevel%
