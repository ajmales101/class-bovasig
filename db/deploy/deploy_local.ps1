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
    [string]$BovasigPass        = "bovasig123",
    [string]$FcubsSchema        = "FCUBS",
    [string]$BovsecuritySchema  = "BOVASIG",
    [switch]$RunDbaSetup,
    [switch]$RunFcubsGrants,
    [switch]$RunBovsecurityGrants,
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
    if ($RunDbaSetup -or $RunFcubsGrants -or $RunBovsecurityGrants) {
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

        if ($RunDbaSetup) {
            Write-Host "`n[Step 0a] Running DBA setup (tablespace BOVASIG, user $BovasigUser, grants, GLOBAL_NAMES=FALSE)..." -ForegroundColor Yellow
            $dbaInput = @"
SET DEFINE ON
DEFINE BOVASIG_USER = '$BovasigUser'
DEFINE BOVASIG_PASS = '$BovasigPass'
DEFINE FCUBS_SCHEMA = '$FcubsSchema'
DEFINE BOVSECURITY_SCHEMA = '$BovsecuritySchema'
DEFINE LOCAL_CONNECT_STRING = '$ConnectString'
@_dba_setup_core.sql
EXIT
"@
            $dbaInput | & $ClientTool -S $dbaConn | Tee-Object -FilePath $LogFile -Append
            if ($LASTEXITCODE -ne 0) {
                throw "DBA setup failed with exit code $LASTEXITCODE. See $LogFile"
            }
        }

        if ($RunDbaSetup -or $RunFcubsGrants) {
            Write-Host "`n[Step 0b] Granting $FcubsSchema objects (107 referenced objects) to $BovasigUser..." -ForegroundColor Yellow
            $grantInput = @"
SET DEFINE ON
DEFINE BOVASIG_USER = '$BovasigUser'
DEFINE FCUBS_SCHEMA = '$FcubsSchema'
@_fcubs_grants_core.sql
EXIT
"@
            $grantInput | & $ClientTool -S $dbaConn | Tee-Object -FilePath $LogFile -Append
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "FCUBS grants step exited with code $LASTEXITCODE. Review $LogFile."
            }
        }

        if ($RunDbaSetup -or $RunBovsecurityGrants) {
            Write-Host "`n[Step 0c] Granting $BovsecuritySchema objects (6 security tables, if separate schema) to $BovasigUser..." -ForegroundColor Yellow
            $secGrantInput = @"
SET DEFINE ON
DEFINE BOVASIG_USER = '$BovasigUser'
DEFINE BOVSECURITY_SCHEMA = '$BovsecuritySchema'
@_bovsecurity_grants_core.sql
EXIT
"@
            $secGrantInput | & $ClientTool -S $dbaConn | Tee-Object -FilePath $LogFile -Append
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "BOVSECURITY grants step exited with code $LASTEXITCODE. Review $LogFile."
            }
        }
    }

    Write-Host "`n[Step 1-14] Deploying loopback DB links, BOVASIG units, and BV_PARAMETRII seed as $BovasigUser..." -ForegroundColor Yellow
    $deployInput = @"
SET DEFINE ON
DEFINE BOVASIG_USER = '$BovasigUser'
DEFINE BOVASIG_PASS = '$BovasigPass'
DEFINE FCUBS_SCHEMA = '$FcubsSchema'
DEFINE BOVSECURITY_SCHEMA = '$BovsecuritySchema'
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
