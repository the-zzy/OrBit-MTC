@echo off
rem SN batch query MES and fill back to Excel - GUI launcher
cd /d "%~dp0..\..\..\.."
".venv\Scripts\python.exe" -I "tasks\zongzhuang-mes-prod\dev\sn-batch-query-excel\sn_batch_query.py" --gui
if errorlevel 1 pause
