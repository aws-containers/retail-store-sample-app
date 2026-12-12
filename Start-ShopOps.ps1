[CmdletBinding()]
param(
    # Use -InfrastructureOnly when you want VPC/EKS/ECR/DynamoDB only,
    # without installing the five Kubernetes services.
    [switch]$InfrastructureOnly
)

$ErrorActionPreference = 'Stop'

# ShopOps account and resource names (from this project)
$ExpectedAccount = '797281815669'
$Region          = 'us-east-1'
$ClusterName     = 'shopops-eks'
$NodeGroupName   = 'shopops-eks-nodes'
$DynamoTableName = 'Items'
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
        throw 'EKS rejected the endpoint access update. Check Learner Lab permissions; no kubectl operations were attempted.'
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

Write-Host '=== ShopOps START: recreate infrastructure and services ===' -ForegroundColor Green

foreach ($tool in @('aws', 'terraform')) { Assert-Command $tool }
if (-not $InfrastructureOnly) {
    foreach ($tool in @('kubectl', 'helm', 'helmfile')) { Assert-Command $tool }
}

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$InfraDir = Join-Path $ProjectRoot 'ShopOps_Terraform_Lab_v1\ShopOps_Terraform_Lab_v1\infra'
$AppDir   = Join-Path $ProjectRoot 'src\app'
$Tfvars   = Join-Path $InfraDir 'terraform.tfvars'
$Backend  = Join-Path $InfraDir 'backend.hcl'

# This Terraform root is split across multiple .tf files; it intentionally has no main.tf.
# backend.tf + provider.tf + eks.tf/network.tf identify the correct ShopOps infra root.
$requiredInfraFiles = @('backend.tf', 'provider.tf', 'eks.tf', 'network.tf', 'variables.tf', 'versions.tf')
$missingInfraFiles = @($requiredInfraFiles | Where-Object { -not (Test-Path (Join-Path $InfraDir $_)) })
if ($missingInfraFiles.Count -gt 0) {
    throw "ShopOps Terraform files are missing in '$InfraDir': $($missingInfraFiles -join ', '). Check that the scripts are in the retail-store-sample-app repository root."
}
if (-not (Test-Path $Backend)) { throw "Missing backend configuration: $Backend" }
if (-not (Test-Path $Tfvars))  { throw "Missing terraform.tfvars: $Tfvars" }

# Verify that the currently loaded Learner Lab credentials target the intended account.
$identityRaw = & aws sts get-caller-identity --output json
if ($LASTEXITCODE -ne 0) { throw 'AWS authentication failed. Start Learner Lab and load fresh AWS CLI credentials first.' }
$identity = $identityRaw | ConvertFrom-Json
if ($identity.Account -ne $ExpectedAccount) {
    throw "Wrong AWS account '$($identity.Account)'. Expected '$ExpectedAccount'. No resources were changed."
}
Write-Host "AWS account verified: $($identity.Account)" -ForegroundColor Green

# Check that the preserved remote backend still exists before Terraform init.
Invoke-Checked 'aws' @('s3api', 'head-bucket', '--bucket', $StateBucket, '--region', $Region)
$lockStatus = Get-AwsText @('dynamodb', 'describe-table', '--table-name', $LockTable, '--region', $Region, '--query', 'Table.TableStatus', '--output', 'text')
if ($lockStatus -ne 'ACTIVE') { throw "Terraform lock table is not ACTIVE (status: $lockStatus)." }
Write-Host "Remote backend bucket and lock table verified." -ForegroundColor Green

# Guard against the previously observed mismatch: LabRole was placed in the
# node_role_arn setting even though the existing EKS node group used LabEksNodeRole.
$tfvarsText = Get-Content -LiteralPath $Tfvars -Raw
$nodeRoleMatch = [regex]::Match($tfvarsText, '(?m)^\s*node_role_arn\s*=\s*"([^"]+)"')
if (-not $nodeRoleMatch.Success) {
    throw "Could not verify node_role_arn in terraform.tfvars. Check this variable manually before running Start-ShopOps.ps1."
}
$configuredNodeRole = $nodeRoleMatch.Groups[1].Value
if ($configuredNodeRole -notmatch 'LabEksNodeRole') {
    throw @"
STOP: terraform.tfvars currently sets node_role_arn to:
$configuredNodeRole

Our previously working EKS node group used the LabEksNodeRole role, not LabRole.
Correct node_role_arn in terraform.tfvars, then run this script again.
No Terraform apply has been run.
"@
}
Write-Host "Node role setting verified: $configuredNodeRole" -ForegroundColor Green

Push-Location $InfraDir
$PlanFile = Join-Path $env:TEMP ("shopops-start-{0}.tfplan" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
try {
    Invoke-Checked 'terraform' @('init', '-input=false', '-reconfigure', '-backend-config=backend.hcl')
    Invoke-Checked 'terraform' @('validate')

    Write-Host "`nCreating a Terraform plan. This step does NOT create AWS resources." -ForegroundColor Yellow
    Invoke-Checked 'terraform' @('plan', '-input=false', "-out=$PlanFile")

    Write-Host "`nThe plan above is the set of resources Terraform intends to create or change." -ForegroundColor Yellow
    $approval = Read-Host "Type CREATE to apply this plan and create AWS resources"
    if ($approval -cne 'CREATE') {
        Write-Host 'Cancelled. No Terraform resources were created.' -ForegroundColor Yellow
        return
    }

    Invoke-Checked 'terraform' @('apply', '-input=false', $PlanFile)
}
finally {
    if (Test-Path $PlanFile) { Remove-Item $PlanFile -Force -ErrorAction SilentlyContinue }
    Pop-Location
}

if ($InfrastructureOnly) {
    Write-Host 'Infrastructure creation finished. -InfrastructureOnly was selected, so Kubernetes services were not installed.' -ForegroundColor Green
    return
}

Write-Host "`nWaiting for EKS cluster and node group to become ACTIVE..." -ForegroundColor Yellow
Invoke-Checked 'aws' @('eks', 'wait', 'cluster-active', '--name', $ClusterName, '--region', $Region)
Invoke-Checked 'aws' @('eks', 'wait', 'nodegroup-active', '--cluster-name', $ClusterName, '--nodegroup-name', $NodeGroupName, '--region', $Region)
# Learner Lab/home ISP public IPs can change between sessions. Refresh the EKS
# public endpoint allowlist automatically before any kubectl/Helmfile operation.
Update-EksPublicAccessForCurrentIp
Invoke-Checked 'aws' @('eks', 'update-kubeconfig', '--name', $ClusterName, '--region', $Region)
Invoke-Checked 'kubectl' @('wait', '--for=condition=Ready', 'nodes', '--all', '--timeout=10m')

# Recreate the DynamoDB table resource policy used by the Cart service.
# This was previously configured manually and is not stored in Terraform state.
$nodeRoleArn = Get-AwsText @('eks', 'describe-nodegroup', '--cluster-name', $ClusterName, '--nodegroup-name', $NodeGroupName, '--region', $Region, '--query', 'nodegroup.nodeRole', '--output', 'text')
$tableArn = Get-AwsText @('dynamodb', 'describe-table', '--table-name', $DynamoTableName, '--region', $Region, '--query', 'Table.TableArn', '--output', 'text')
if ([string]::IsNullOrWhiteSpace($nodeRoleArn) -or [string]::IsNullOrWhiteSpace($tableArn)) {
    throw 'Could not obtain the EKS node role ARN or DynamoDB table ARN. Kubernetes services were not installed.'
}

$policy = @{
    Version = '2012-10-17'
    Statement = @(
        @{
            Sid       = 'AllowShopOpsCartDynamoDBAccess'
            Effect    = 'Allow'
            Principal = @{ AWS = $nodeRoleArn }
            Action    = @(
                'dynamodb:GetItem',
                'dynamodb:PutItem',
                'dynamodb:UpdateItem',
                'dynamodb:DeleteItem',
                'dynamodb:Query'
            )
            Resource  = @($tableArn, "$tableArn/index/*")
        }
    )
}
$PolicyFile = Join-Path $env:TEMP 'shopops-items-resource-policy.json'
$policy | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $PolicyFile -Encoding ASCII
try {
    Invoke-Checked 'aws' @('dynamodb', 'put-resource-policy', '--resource-arn', $tableArn, '--policy', "file://$PolicyFile", '--region', $Region)
}
finally {
    if (Test-Path $PolicyFile) { Remove-Item $PolicyFile -Force -ErrorAction SilentlyContinue }
}

# The UI LoadBalancer was previously enabled by this environment variable.
# Restore that same behavior when installing the five Helmfile releases.
$oldLoadBalancer = $env:LOAD_BALANCER
try {
    $env:LOAD_BALANCER = '1'
    Push-Location $AppDir
    try {
        Invoke-Checked 'helmfile' @('--file', 'helmfile.yaml', 'sync')
    }
    finally { Pop-Location }
}
finally {
    if ($null -eq $oldLoadBalancer) { Remove-Item Env:\LOAD_BALANCER -ErrorAction SilentlyContinue }
    else { $env:LOAD_BALANCER = $oldLoadBalancer }
}

Invoke-Checked 'kubectl' @('wait', '--for=condition=Available', 'deployment', '--all', '--namespace', 'default', '--timeout=15m')
Write-Host "`nShopOps is deployed. Current services:" -ForegroundColor Green
Invoke-Checked 'kubectl' @('get', 'svc', '--namespace', 'default', '-o', 'wide')
Write-Warning 'Lab workaround note: Cart uses hostNetwork to reach the node role credentials. This is for this Learner Lab demonstration only, not a production security design.'
Write-Host '=== ShopOps START completed ===' -ForegroundColor Green
