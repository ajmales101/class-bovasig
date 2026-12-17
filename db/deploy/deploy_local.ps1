<#
.SYNOPSIS
    Deploys all BOVASIG database units into a local Oracle database and creates
    all referenced DB links (FCRPTPRD, PHUB, PHUB_BOVASIG_LINK) pointing to the
    same local database.

.EXAMPLE
    # Full fresh deployment (runs DBA setup as SYS first, then deploys as BOVASIG)
    .\deploy_local.ps1 -ConnectString "localhost:1521/FREEPDB1" -RunDbaSetup -DbaPass "Oracle123"

.EXAMPLE
    # Deploy into an already-created BOVASIG schema
    .\deploy_local.ps1 -ConnectString "localhost:1521/XEPDB1" -BovasigPass "bovasig123"
#>
[CmdletBinding()]
param(
    [string]$ConnectString = "localhost:1521/FREEPDB1",
    [string]$BovasigUser   = "BOVASIG",
    [string]$BovasigPass   = "bovasig123",
    [switch]$RunDbaSetup,
    [string]$DbaUser       = "SYS",
    [string]$DbaPass       = "",
    [switch]$DbaNotSysdba,
    [string]$ClientTool    = ""
)

$ErrorActionPreference = "Stop"
$DeployDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$LogsDir   = Join-Path $DeployDir "logs"
New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$LogFile   = Join-Path $LogsDir "deploy_$Timestamp.log"

# Auto-detect Oracle CLI client (sqlcl or sqlplus)
if ([string]::IsNullOrWhiteSpace($ClientTool)) {
    if (Get-Command sql -ErrorAction SilentlyContinue) {
        $ClientTool = "sql"
    } elseif (Get-Command sqlplus -ErrorAction SilentlyContinue) {
        $ClientTool = "sqlplus"
    } else {
        throw "Neither 'sql' (Oracle SQLcl) nor 'sqlplus' (Oracle SQL*Plus) was found in PATH. Install SQLcl/SQL*Plus or run @deploy_all.sql directly inside Oracle SQL Developer."
    }
}

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host " BOVASIG Local Oracle Deployment" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host " Client Tool     : $ClientTool"
Write-Host " Target DB       : $ConnectString"
Write-Host " Target Schema   : $BovasigUser"
Write-Host " Loopback Links  : FCRPTPRD, PHUB, PHUB_BOVASIG_LINK -> $ConnectString"
Write-Host " Log File        : $LogFile"
Write-Host "========================================================================" -ForegroundColor Cyan

Push-Location $DeployDir
try {
    if ($RunDbaSetup) {
        if ([string]::IsNullOrWhiteSpace($DbaPass)) {
            $sec = Read-Host "Enter password for DBA user $DbaUser" -AsSecureString
            $DbaPass = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
                [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
            )
        }
        $dbaConn = if ($DbaNotSysdba) {
            "$DbaUser/$DbaPass@$ConnectString"
        } else {
            "$DbaUser/$DbaPass@$ConnectString AS SYSDBA"
        }

        Write-Host "`n[Step 0] Running DBA setup (tablespace BOVASIG, user $BovasigUser, grants, GLOBAL_NAMES=FALSE)..." -ForegroundColor Yellow
        $dbaInput = @"
SET DEFINE ON
DEFINE BOVASIG_USER = '$BovasigUser'
DEFINE BOVASIG_PASS = '$BovasigPass'
DEFINE LOCAL_CONNECT_STRING = '$ConnectString'
@_dba_setup_core.sql
EXIT
"@
        $dbaInput | & $ClientTool -S $dbaConn | Tee-Object -FilePath $LogFile -Append
        if ($LASTEXITCODE -ne 0) {
            throw "DBA setup failed with exit code $LASTEXITCODE. See $LogFile"
        }
    }

    Write-Host "`n[Step 1-13] Deploying loopback DB links and all BOVASIG units as $BovasigUser..." -ForegroundColor Yellow
    $deployInput = @"
SET DEFINE ON
DEFINE BOVASIG_USER = '$BovasigUser'
DEFINE BOVASIG_PASS = '$BovasigPass'
DEFINE LOCAL_CONNECT_STRING = '$ConnectString'
@_deploy_core.sql
EXIT
"@
    $deployInput | & $ClientTool -S "$BovasigUser/$BovasigPass@$ConnectString" | Tee-Object -FilePath $LogFile -Append
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Oracle client exited with code $LASTEXITCODE. Review $LogFile for details."
    } else {
        Write-Host "`nDeployment finished! Full log saved to: $LogFile" -ForegroundColor Green
    }
} finally {
    Pop-Location
}
