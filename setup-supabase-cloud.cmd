@echo off
setlocal
cd /d "%~dp0"

echo ==========================================================
echo   OpenRide - setup Supabase Cloud
echo   Progetto: gaplwsuulwdledakwjer
echo ==========================================================
echo.

echo [1/4] Login Supabase (si apre il browser: autorizza la CLI)
call pnpm.cmd exec supabase login
if errorlevel 1 goto error

echo.
echo [2/4] Collegamento al progetto
call pnpm.cmd exec supabase link --workdir infra --project-ref gaplwsuulwdledakwjer
if errorlevel 1 goto error

echo.
echo [3/4] Applico lo schema al database
echo       Quando richiesto, incolla la DATABASE PASSWORD scelta alla creazione del progetto.
call pnpm.cmd exec supabase db push --workdir infra
if errorlevel 1 goto error

echo.
echo [4/4] Deploy delle edge functions
call pnpm.cmd exec supabase functions deploy --workdir infra
if errorlevel 1 goto error

echo.
echo ==========================================================
echo   FATTO.
echo   Prossimo passo: apri Supabase -^> SQL Editor e incolla
echo   il contenuto di  infra\supabase\trial_seed.sql
echo ==========================================================
goto end

:error
echo.
echo ==========================================================
echo   ERRORE. Leggi il messaggio sopra.
echo   Lo script si puo' rilanciare: le operazioni sono idempotenti.
echo ==========================================================

:end
echo.
pause
