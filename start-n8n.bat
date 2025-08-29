@echo off
echo Starting N8N with CORS configuration...
echo.

REM Load environment variables from n8n.env file
for /f "tokens=1,* delims==" %%a in (n8n.env) do (
    if not "%%a"=="" if not "%%a:~0,1"=="#" (
        set "%%a=%%b"
    )
)

REM Start N8N with CORS configuration
n8n start --cors-origin="http://localhost:8080" --cors-credentials=true

pause
