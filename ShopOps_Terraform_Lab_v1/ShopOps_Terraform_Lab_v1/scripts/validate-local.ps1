$ErrorActionPreference = "Stop"

$terraform = Get-Command terraform -ErrorAction SilentlyContinue
if (-not $terraform) {
    throw "Terraform CLI was not found in PATH. Install/verify Terraform before running validation."
}

$root = Split-Path -Parent $PSScriptRoot
$folders = @("bootstrap", "infra")

foreach ($folder in $folders) {
    Write-Host "`n=== Validating $folder ===" -ForegroundColor Cyan
    Push-Location (Join-Path $root $folder)
    try {
        terraform fmt -recursive
        terraform init -backend=false
        terraform validate
        if ($LASTEXITCODE -ne 0) {
            throw "Terraform validation failed in $folder."
        }
    }
    finally {
        Pop-Location
    }
}

Write-Host "`nLocal formatting and validation completed. No AWS resources were created." -ForegroundColor Green
