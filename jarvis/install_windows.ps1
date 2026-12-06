# Installs JARVIS for the current Windows user: a private Python environment in this folder,
# plus Desktop and Start menu shortcuts that open the JARVIS window.
# Run it by double-clicking "Install JARVIS.bat".

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $here

function Find-Python {
    foreach ($cmd in @(@("py", "-3.12"), @("py", "-3.13"), @("py", "-3"), @("python"))) {
        try {
            $exe = $cmd[0]
            $args_ = @($cmd | Select-Object -Skip 1)
            $ver = & $exe @args_ -c "import sys; print('%d.%d' % sys.version_info[:2])" 2>$null
            if ($LASTEXITCODE -eq 0 -and $ver -and [version]$ver -ge [version]"3.10") {
                return ,$cmd
            }
        } catch { }
    }
    return $null
}

Write-Host "JARVIS installer" -ForegroundColor Cyan

$python = Find-Python
if (-not $python) {
    Write-Host "Python 3.10 or later was not found. Installing Python 3.12 with winget..." -ForegroundColor Yellow
    winget install -e --id Python.Python.3.12 --accept-source-agreements --accept-package-agreements
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
    $python = Find-Python
    if (-not $python) {
        Write-Host "Python is installed but not found yet. Close this window and double-click the installer again." -ForegroundColor Red
        Read-Host "Press Enter to close"
        exit 1
    }
}
Write-Host "Using Python: $($python -join ' ')"

if (-not (Test-Path ".venv\Scripts\python.exe")) {
    Write-Host "Creating JARVIS's Python environment..."
    $exe = $python[0]; $rest = @($python | Select-Object -Skip 1)
    & $exe @rest -m venv .venv
    if ($LASTEXITCODE -ne 0) { throw "Could not create the Python environment." }
}

Write-Host "Installing what JARVIS needs (this can take a minute)..."
& ".venv\Scripts\python.exe" -m pip install --upgrade pip --quiet
& ".venv\Scripts\python.exe" -m pip install -r requirements.txt --quiet
if ($LASTEXITCODE -ne 0) {
    Write-Host "Install failed. If this folder is in OneDrive, pause OneDrive syncing and run the installer again." -ForegroundColor Red
    Read-Host "Press Enter to close"
    exit 1
}

Write-Host "Creating shortcuts..."
$pythonw = Join-Path $here ".venv\Scripts\pythonw.exe"
$icon = Join-Path $here "jarvis\jarvis.ico"
$shell = New-Object -ComObject WScript.Shell
$targets = @(
    [Environment]::GetFolderPath("Desktop"),
    (Join-Path ([Environment]::GetFolderPath("StartMenu")) "Programs")
)
foreach ($dir in $targets) {
    $lnk = $shell.CreateShortcut((Join-Path $dir "JARVIS.lnk"))
    $lnk.TargetPath = $pythonw
    $lnk.Arguments = "-m jarvis.gui"
    $lnk.WorkingDirectory = $here
    $lnk.IconLocation = $icon
    $lnk.Description = "JARVIS computer assistant"
    $lnk.Save()
}

Write-Host ""
Write-Host "Done. Open JARVIS from the desktop icon or the Start menu." -ForegroundColor Green
Write-Host "The first time, it asks which AI to use (Google Gemini has a free tier) and for that service's API key."
Read-Host "Press Enter to close"
