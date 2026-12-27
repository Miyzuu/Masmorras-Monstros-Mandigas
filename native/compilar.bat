@echo off
rem Compila bin\base_visual.dll com o MSVC Build Tools 2022. Feche o Godot antes.
call "%ProgramFiles(x86)%\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
cd /d "%~dp0"
if not exist obj mkdir obj
cl /nologo /std:c++17 /O2 /fp:fast /EHsc /MT /W3 /utf-8 /LD base_visual.cpp /Foobj\ /Fe..\bin\base_visual.dll /link /IMPLIB:obj\base_visual.lib
