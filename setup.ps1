# =====================================================================
# DataCo Supply Chain ADA Pipeline — one-command setup (Windows)
#
# Quick start (after cloning and placing the dataset in data\):
#     .\setup.ps1 setup
#
# Run `.\setup.ps1 help` for the full list of actions.
# macOS / Linux users: see Makefile instead.
# =====================================================================

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('help', 'setup', 'db-up', 'db-down', 'etl', 'sql', 'reset', 'clean')]
    [string]$Action = 'help'
)

$ErrorActionPreference = 'Stop'

$Dataset      = 'data\DataCoSupplyChainDataset.csv'
$VenvDir      = '.venv'
$VenvPython   = Join-Path $VenvDir 'Scripts\python.exe'
$VenvPip      = Join-Path $VenvDir 'Scripts\pip.exe'
$DbContainer  = 'dataco-pg'

# ---------- helpers ----------

function Show-Help {
    @"
DataCo Supply Chain ADA Pipeline — Windows setup script

Usage:
    .\setup.ps1 <action>

Actions:
    setup     Full end-to-end setup (db + Python ETL + SQL views)
    db-up     Start the PostgreSQL container and wait for readiness
    db-down   Stop the PostgreSQL container (data volume preserved)
    etl       Run the Python ETL into orders_raw
    sql       Build fact_orders and the 5 analytical views
    reset     Drop the database volume and re-run setup
    clean     Remove the virtualenv and stop containers
    help      Show this message

Quick start:
    .\setup.ps1 setup
"@ | Write-Host
}

function Test-Tools {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw "docker not found. Install Docker Desktop and restart your shell."
    }
    if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
        throw "python not found. Install Python 3.10+ from python.org and tick 'Add to PATH'."
    }
    Write-Host "Tools OK." -ForegroundColor Green
}

function Test-Dataset {
    if (-not (Test-Path $Dataset)) {
        Write-Host "ERROR: $Dataset not found." -ForegroundColor Red
        Write-Host "Download from https://www.kaggle.com/datasets/shashwatwork/dataco-smart-supply-chain-for-big-data-analysis"
        Write-Host "and place DataCoSupplyChainDataset.csv in the data\ folder."
        throw "Dataset missing"
    }
    Write-Host "Dataset found." -ForegroundColor Green
}

function Start-Db {
    Test-Tools
    docker compose up -d
    Write-Host "Waiting for Postgres to accept connections..." -ForegroundColor Yellow
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        docker exec $DbContainer pg_isready -U dataco -d supply_chain *> $null
        if ($LASTEXITCODE -eq 0) { $ready = $true; break }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) { throw "Postgres did not become ready in 30s." }
    Write-Host "Postgres ready." -ForegroundColor Green
}

function Stop-Db {
    docker compose down
}

function Install-Venv {
    if (-not (Test-Path $VenvPython)) {
        Write-Host "Creating virtualenv in $VenvDir..." -ForegroundColor Yellow
        python -m venv $VenvDir
        & $VenvPip install --upgrade pip
        & $VenvPip install -r python\requirements.txt
    } else {
        Write-Host "Virtualenv already present." -ForegroundColor Green
    }
}

function Invoke-Etl {
    Test-Dataset
    Start-Db
    Install-Venv
    Write-Host "Running ETL (this can take ~30-60 seconds)..." -ForegroundColor Yellow
    & $VenvPython python\etl.py
}

function Invoke-Sql {
    # cmd redirection is more reliable than PowerShell pipes for binary-safe psql input
    Write-Host "Creating fact_orders..." -ForegroundColor Yellow
    cmd /c "docker exec -i $DbContainer psql -U dataco -d supply_chain < sql\01_create_table.sql"
    if ($LASTEXITCODE -ne 0) { throw "01_create_table.sql failed." }

    Write-Host "Creating views..." -ForegroundColor Yellow
    cmd /c "docker exec -i $DbContainer psql -U dataco -d supply_chain < sql\02_create_views.sql"
    if ($LASTEXITCODE -ne 0) { throw "02_create_views.sql failed." }

    Write-Host "Verifying views..." -ForegroundColor Yellow
    docker exec -i $DbContainer psql -U dataco -d supply_chain -c "\dv"
}

function Invoke-Setup {
    Invoke-Etl
    Invoke-Sql
    Write-Host ""
    Write-Host "================================================================" -ForegroundColor Green
    Write-Host " Setup complete." -ForegroundColor Green
    Write-Host " Open powerbi\Dashboard.pbix in Power BI Desktop and refresh." -ForegroundColor Green
    Write-Host "================================================================" -ForegroundColor Green
}

function Invoke-Reset {
    docker compose down -v
    Invoke-Setup
}

function Invoke-Clean {
    if (Test-Path $VenvDir) {
        Write-Host "Removing $VenvDir..." -ForegroundColor Yellow
        Remove-Item -Recurse -Force $VenvDir
    }
    docker compose down
}

# ---------- dispatch ----------

switch ($Action) {
    'help'    { Show-Help }
    'setup'   { Invoke-Setup }
    'db-up'   { Start-Db }
    'db-down' { Stop-Db }
    'etl'     { Invoke-Etl }
    'sql'     { Invoke-Sql }
    'reset'   { Invoke-Reset }
    'clean'   { Invoke-Clean }
}
