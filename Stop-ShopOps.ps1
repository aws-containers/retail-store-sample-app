[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$ExpectedAccount = '797281815669'
$Region          = 'us-east-1'
$ClusterName     = 'shopops-eks'
$StateBucket     = 'shopops-tfstate-797281815669-3195a2e8'
$LockTable       = 'shopops-terraform-locks'

function Assert-Command([string]$Name) {
    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Required command '$Name' was not found. Install it and reopen PowerShell."
    }
}

function Invoke-Checked([string]$Name, [string[]]$Arguments) {
    Write-Host "`n> $Name $($Arguments -join ' ')" -ForegroundColor Cyan
    & $Name @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Command failed with exit code $LASTEXITCODE : $Name $($Arguments -join ' ')"
    }
}

function Get-AwsText([string[]]$Arguments) {
    $result = & aws @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "AWS CLI command failed: aws $($Arguments -join ' ')"
    }
    return (($result | Out-String).Trim())
}

function Update-EksPublicAccessForCurrentIp {
    param(
        [string]$Cluster = $ClusterName,
        [string]$AwsRegion = $Region
    )

    Write-Host "`nChecking the current public IP for EKS API access..." -ForegroundColor Cyan
    try {
        $publicIp = (Invoke-RestMethod -Uri 'https://checkip.amazonaws.com' -TimeoutSec 20).Trim()
    }
    catch {
        throw "Could not detect the current public IP. EKS access was not changed. Details: $($_.Exception.Message)"
    }

    if ($publicIp -notmatch '^\d{1,3}(\.\d{1,3}){3}$') {
        throw "The public IP service returned an invalid IPv4 address: '$publicIp'. EKS access was not changed."
    }

    $currentCidr = "$publicIp/32"
    $currentCidrsRaw = & aws eks describe-cluster --name $Cluster --region $AwsRegion --query 'cluster.resourcesVpcConfig.publicAccessCidrs' --output json
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not read the current EKS public access CIDRs.'
    }
    $currentCidrs = @($currentCidrsRaw | ConvertFrom-Json)

    if ($currentCidrs -contains $currentCidr) {
        Write-Host "Current IP $currentCidr is already allowed by EKS; no endpoint update is needed." -ForegroundColor Green
        return
    }

    Write-Host "Updating EKS public API allowlist to the current IP: $currentCidr" -ForegroundColor Yellow
    $updateRaw = & aws eks update-cluster-config `
        --name $Cluster `
        --region $AwsRegion `
        --resources-vpc-config "endpointPublicAccess=true,endpointPrivateAccess=true,publicAccessCidrs=$currentCidr" `
        --output json
    if ($LASTEXITCODE -ne 0) {
        throw 'EKS rejected the endpoint access update. Check Learner Lab permissions; kubectl cleanup was not attempted.'
    }

    $updateResult = $updateRaw | ConvertFrom-Json
    $updateId = $updateResult.update.id
    if ([string]::IsNullOrWhiteSpace($updateId)) {
        throw 'AWS did not return an EKS update ID; cannot verify the endpoint access update.'
    }

    $status = 'InProgress'
    for ($attempt = 0; $attempt -lt 60; $attempt++) {
        Start-Sleep -Seconds 10
        $status = Get-AwsText @('eks', 'describe-update', '--name', $Cluster, '--region', $AwsRegion, '--update-id', $updateId, '--query', 'update.status', '--output', 'text')
        if ($status -eq 'Successful') { break }
        if ($status -in @('Failed', 'Cancelled')) {
            $errors = Get-AwsText @('eks', 'describe-update', '--name', $Cluster, '--region', $AwsRegion, '--update-id', $updateId, '--query', 'update.errors', '--output', 'json')
            throw "EKS endpoint access update ended with status '$status'. Errors: $errors"
        }
    }

    if ($status -ne 'Successful') {
        throw "Timed out waiting for EKS endpoint access update '$updateId'. Last status: $status"
    }

    Write-Host "EKS now allows the current public IP $currentCidr. Private endpoint access remains enabled." -ForegroundColor Green
}

Write-Host '=== ShopOps STOP: remove application and billable infrastructure ===' -ForegroundColor Yellow
Write-Host 'This script keeps the S3 Terraform state bucket, DynamoDB lock table, and AWS Budget.' -ForegroundColor Green

foreach ($tool in @('aws', 'terraform')) { Assert-Command $tool }
foreach ($tool in @('kubectl', 'helm', 'helmfile')) { Assert-Command $tool }

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$InfraDir = Join-Path $ProjectRoot 'ShopOps_Terraform_Lab_v1\ShopOps_Terraform_Lab_v1\infra'
$AppDir   = Join-Path $ProjectRoot 'src\app'
$Backend  = Join-Path $InfraDir 'backend.hcl'

# This Terraform root is split across multiple .tf files; it intentionally has no main.tf.
# backend.tf + provider.tf + eks.tf/network.tf identify the correct ShopOps infra root.
$requiredInfraFiles = @('backend.tf', 'provider.tf', 'eks.tf', 'network.tf', 'variables.tf', 'versions.tf')
$missingInfraFiles = @($requiredInfraFiles | Where-Object { -not (Test-Path (Join-Path $InfraDir $_)) })
if ($missingInfraFiles.Count -gt 0) {
    throw "ShopOps Terraform files are missing in '$InfraDir': $($missingInfraFiles -join ', '). Check that the scripts are in the retail-store-sample-app repository root."
}
if (-not (Test-Path $Backend)) { throw "Missing backend configuration: $Backend" }

$identityRaw = & aws sts get-caller-identity --output json
if ($LASTEXITCODE -ne 0) { throw 'AWS authentication failed. Start Learner Lab and load fresh AWS CLI credentials first.' }
$identity = $identityRaw | ConvertFrom-Json
if ($identity.Account -ne $ExpectedAccount) {
    throw "Wrong AWS account '$($identity.Account)'. Expected '$ExpectedAccount'. No resources were changed."
}
Write-Host "AWS account verified: $($identity.Account)" -ForegroundColor Green

Invoke-Checked 'aws' @('s3api', 'head-bucket', '--bucket', $StateBucket, '--region', $Region)
$lockStatus = Get-AwsText @('dynamodb', 'describe-table', '--table-name', $LockTable, '--region', $Region, '--query', 'Table.TableStatus', '--output', 'text')
if ($lockStatus -ne 'ACTIVE') { throw "Terraform lock table is not ACTIVE (status: $lockStatus)." }

Push-Location $InfraDir
$PlanFile = Join-Path $env:TEMP ("shopops-stop-{0}.tfplan" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
try {
    Invoke-Checked 'terraform' @('init', '-input=false', '-reconfigure', '-backend-config=backend.hcl')
    $stateItems = & terraform state list
    if ($LASTEXITCODE -ne 0) { throw 'Could not read Terraform state. Refusing to destroy anything.' }

    if (-not $stateItems -or (($stateItems | Out-String).Trim().Length -eq 0)) {
        Write-Host 'Terraform state contains no managed infrastructure. Nothing needs to be destroyed by Terraform.' -ForegroundColor Green
        return
    }

    # Remove Kubernetes releases first so the UI LoadBalancer service can request
    # deletion of its AWS load balancer before the EKS cluster is removed.
    foreach ($tool in @('kubectl', 'helmfile')) { Assert-Command $tool }
    $clusterStatus = Get-AwsText @('eks', 'describe-cluster', '--name', $ClusterName, '--region', $Region, '--query', 'cluster.status', '--output', 'text')
    if ($clusterStatus -ne 'ACTIVE') {
        throw "EKS cluster status is '$clusterStatus'. Refusing to destroy the cluster before Kubernetes releases and the UI LoadBalancer can be checked."
    }
    # Refresh the EKS public endpoint allowlist for the current session before kubectl.
    Update-EksPublicAccessForCurrentIp
    Invoke-Checked 'aws' @('eks', 'update-kubeconfig', '--name', $ClusterName, '--region', $Region)

    if (-not (Test-Path (Join-Path $AppDir 'helmfile.yaml'))) {
        throw "Missing $AppDir\helmfile.yaml. Refusing to delete EKS while the UI LoadBalancer cleanup cannot be performed."
    }
    Push-Location $AppDir
    try {
        Invoke-Checked 'helmfile' @('--file', 'helmfile.yaml', 'destroy')
    }
    finally { Pop-Location }

    # Confirm there are no remaining Kubernetes LoadBalancer services.
    $servicesJson = & kubectl get services --all-namespaces -o json
    if ($LASTEXITCODE -ne 0) { throw 'Could not inspect Kubernetes services after Helmfile destroy. Refusing Terraform destroy.' }
    $services = $servicesJson | ConvertFrom-Json
    $remainingLB = @($services.items | Where-Object { $_.spec.type -eq 'LoadBalancer' })
    if ($remainingLB.Count -gt 0) {
        $names = ($remainingLB | ForEach-Object { "$($_.metadata.namespace)/$($_.metadata.name)" }) -join ', '
        throw "LoadBalancer services still exist: $names. Remove/check them before destroying EKS."
    }

    Write-Host 'No Kubernetes LoadBalancer services remain. Allowing the AWS load-balancer cleanup a short time...' -ForegroundColor Green
    Start-Sleep -Seconds 45

    Write-Host "`nCreating Terraform destroy plan. This step does NOT delete AWS resources." -ForegroundColor Yellow
    Invoke-Checked 'terraform' @('plan', '-destroy', '-input=false', "-out=$PlanFile")
    Write-Host "`nThe destroy plan should remove the ShopOps VPC/EKS/Node Group/addons/ECR repositories/Items table." -ForegroundColor Yellow
    $approval = Read-Host "Type DESTROY to remove those resources (S3 state, lock table and Budget are preserved)"
    if ($approval -cne 'DESTROY') {
        Write-Host 'Cancelled. No Terraform resources were destroyed.' -ForegroundColor Yellow
        return
    }
    Invoke-Checked 'terraform' @('apply', '-input=false', $PlanFile)
}
finally {
    if (Test-Path $PlanFile) { Remove-Item $PlanFile -Force -ErrorAction SilentlyContinue }
    Pop-Location
}

Write-Host "`nTerraform-managed ShopOps infrastructure has been removed." -ForegroundColor Green
Write-Host 'The remote S3 state bucket, DynamoDB lock table, and AWS Budget were not part of this destroy operation and are preserved.' -ForegroundColor Green
Write-Warning 'AWS may take a little longer to finish deleting the UI load balancer. Check EC2 > Load Balancers in us-east-1 before ending Learner Lab.'
Write-Host '=== ShopOps STOP completed ===' -ForegroundColor Green
