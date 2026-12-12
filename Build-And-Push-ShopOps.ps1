[CmdletBinding()]
param(
    [string]$Tag = "v1"
)

$ErrorActionPreference = "Stop"
$AccountId = "797281815669"
$Region = "us-east-1"
$Registry = "$AccountId.dkr.ecr.$Region.amazonaws.com"
$Services = @("cart", "catalog", "checkout", "orders", "ui")

Write-Host "=== ShopOps: Docker Build and ECR Push ===" -ForegroundColor Cyan
Write-Host "Repository root: $PSScriptRoot"
Write-Host "Image tag: $Tag"

# Validate repository layout before doing anything.
foreach ($service in $Services) {
    $context = Join-Path $PSScriptRoot "src\$service"
    $dockerfile = Join-Path $context "Dockerfile"
    if (-not (Test-Path -LiteralPath $dockerfile -PathType Leaf)) {
        throw "Dockerfile not found: $dockerfile. Copy this script to the repository root."
    }
}

# Require local tools and a running Docker daemon.
foreach ($tool in @("aws", "docker")) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "Required command '$tool' was not found in PATH."
    }
}

$dockerVersion = & docker info --format "{{.ServerVersion}}"
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace(($dockerVersion | Out-String).Trim())) {
    throw "Docker Engine is not available. Start Docker Desktop and rerun this script."
}
Write-Host "Docker Engine: $dockerVersion" -ForegroundColor Green

# Verify that the active temporary credentials belong to the expected account.
$activeAccount = & aws sts get-caller-identity --query Account --output text
if ($LASTEXITCODE -ne 0) {
    throw "AWS identity check failed. Refresh AWS Academy CLI credentials."
}
$activeAccount = ($activeAccount | Out-String).Trim()
if ($activeAccount -ne $AccountId) {
    throw "Wrong AWS account. Expected $AccountId but found $activeAccount."
}
Write-Host "AWS account verified: $activeAccount" -ForegroundColor Green

# Verify all five ECR repositories exist.
$repositoryNames = $Services | ForEach-Object { "retail-$_" }
$existingRepositories = & aws ecr describe-repositories --region $Region --repository-names $repositoryNames --query "repositories[].repositoryName" --output text
if ($LASTEXITCODE -ne 0) {
    throw "Could not verify all five ECR repositories in $Region."
}
$existing = @($existingRepositories -split '\s+' | Where-Object { $_ })
$missing = @($repositoryNames | Where-Object { $_ -notin $existing })
if ($missing.Count -gt 0) {
    throw "Missing ECR repositories: $($missing -join ', ')"
}
Write-Host "All five ECR repositories exist." -ForegroundColor Green

# Authenticate Docker to the private ECR registry.
# Run the AWS-to-Docker pipe inside cmd.exe. Windows PowerShell can prepend
# a UTF-8 BOM when piping text to native executables, corrupting the ECR token
# and causing Docker login to fail with HTTP 400 Bad Request.
$loginCommand = "aws ecr get-login-password --region $Region | docker login --username AWS --password-stdin $Registry"
& cmd.exe /d /s /c $loginCommand
$loginExitCode = $LASTEXITCODE
if ($loginExitCode -ne 0) {
    throw "Docker login to ECR failed. Confirm AWS credentials and ecr:GetAuthorizationToken permission."
}
Write-Host "Authenticated to ECR: $Registry" -ForegroundColor Green

# Build and push the five application images. Each Dockerfile uses its own service directory as build context.
foreach ($service in $Services) {
    $repository = "retail-$service"
    $context = Join-Path $PSScriptRoot "src\$service"
    $dockerfile = Join-Path $context "Dockerfile"
    $image = "${Registry}/${repository}:${Tag}"

    Write-Host "`n=== BUILD $repository ===" -ForegroundColor Cyan
    & docker build --pull --file $dockerfile --tag $image $context
    if ($LASTEXITCODE -ne 0) {
        throw "Docker build failed for $repository. No later images were processed."
    }

    Write-Host "`n=== PUSH $repository ===" -ForegroundColor Cyan
    & docker push $image
    if ($LASTEXITCODE -ne 0) {
        throw "Docker push failed for $repository."
    }
    Write-Host "Pushed: $image" -ForegroundColor Green
}

Write-Host "`nSUCCESS: all five ShopOps application images were built and pushed." -ForegroundColor Green
Write-Host "Image tag used: $Tag"
Write-Host "Next step: configure the five Helm charts to use these ECR image URIs and tag."
