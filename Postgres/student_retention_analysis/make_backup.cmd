@echo off
REM 简单包装：调用 PowerShell 脚本执行 Docker 流程
SET script_dir=%~dp0
powershell -ExecutionPolicy Bypass -NoProfile -File "%script_dir%make_backup.ps1" %*
IF %ERRORLEVEL% NEQ 0 (
    echo 错误：备份脚本执行失败，返回代码 %ERRORLEVEL%
    exit /b %ERRORLEVEL%
)
exit /b 0
