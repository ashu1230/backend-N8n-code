# N8N Startup Script for PowerShell
Write-Host "Starting N8N with CORS configuration..." -ForegroundColor Green
Write-Host ""

# Load environment variables from n8n.env file
Get-Content "n8n.env" | ForEach-Object {
    if ($_ -match "^([^#][^=]+)=(.*)$") {
        $name = $matches[1].Trim()
        $value = $matches[2].Trim()
        Set-Item -Path "env:$name" -Value $value
        Write-Host "Set $name = $value" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "Starting N8N..." -ForegroundColor Cyan
Write-Host "Access at: http://localhost:5678" -ForegroundColor Cyan
Write-Host ""

# Start N8N with CORS configuration
n8n start --cors-origin="http://localhost:8080" --cors-credentials=true
