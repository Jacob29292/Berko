@echo off
rem Double-clique sur ce fichier pour lancer Navigx.
chcp 65001 >nul
cd /d "%~dp0"
title Navigx

where node >nul 2>nul
if errorlevel 1 goto pas_de_node

if not exist node_modules (
  echo Premiere fois : installation des morceaux de Navigx, 1 a 2 minutes...
  call npm install
  if errorlevel 1 goto echec_installation
)

if exist .env goto lancer
echo.
echo Navigx a besoin de ta cle API Anthropic (elle commence par sk-ant-).
echo Tu la trouves sur https://console.anthropic.com, dans "API keys".
echo.
set /p CLE=Colle ta cle ici (clic droit pour coller), puis appuie sur Entree : 
if "%CLE%"=="" goto lancer
> .env echo ANTHROPIC_API_KEY=%CLE%
set CLE=
echo Cle enregistree dans le fichier .env (il ne part jamais sur GitHub).

:lancer
echo.
echo La page de Navigx va s'ouvrir dans ton navigateur.
start "" cmd /c "timeout /t 4 >nul & start http://localhost:5317"
call npm start
pause
exit /b 0

:pas_de_node
echo.
echo Il manque Node.js, le programme qui fait rouler Navigx.
echo La page de telechargement va s'ouvrir : prends la version LTS, installe-la,
echo puis double-clique encore sur Lancer-Navigx.bat.
start "" https://nodejs.org/
pause
exit /b 1

:echec_installation
echo.
echo L'installation a echoue. Verifie ta connexion Internet et reessaie.
pause
exit /b 1
