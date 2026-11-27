@echo off
title RUÍDO — Vídeo Experimental Interativo
cd /d "%~dp0"
echo Iniciando servidor local para o projeto RUÍDO...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0server.ps1"
pause
