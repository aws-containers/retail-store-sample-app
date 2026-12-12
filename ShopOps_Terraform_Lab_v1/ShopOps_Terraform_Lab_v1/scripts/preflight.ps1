$ErrorActionPreference = "Continue"

Write-Host "=== ShopOps Learner Lab preflight (read-only) ===" -ForegroundColor Cyan

$identityRaw = & aws sts get-caller-identity --output json 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "AWS CLI identity check failed. Start the Learner Lab and configure fresh temporary credentials locally." -ForegroundColor Red
    Write-Host $identityRaw
    exit 1
}

$identity = $identityRaw | ConvertFrom-Json
Write-Host ("Account : {0}" -f $identity.Account) -ForegroundColor Green
Write-Host ("ARN     : {0}" -f $identity.Arn) -ForegroundColor Green

$region = if ($env:AWS_REGION) { $env:AWS_REGION } elseif ($env:AWS_DEFAULT_REGION) { $env:AWS_DEFAULT_REGION } else { "us-east-1" }
Write-Host ("Region  : {0}" -f $region)

Write-Host "`n--- EKS Kubernetes 1.36 availability ---" -ForegroundColor Cyan
& aws eks describe-cluster-versions --region $region --query "clusterVersions[?version=='1.36'].{Version:version,Status:status}" --output table
if ($LASTEXITCODE -ne 0) {
    Write-Warning "Could not query EKS versions. Check EKS read permissions and regional availability."
}

Write-Host "`n--- t3.medium availability in the region ---" -ForegroundColor Cyan
& aws ec2 describe-instance-type-offerings --region $region --location-type availability-zone --filters Name=instance-type,Values=t3.medium --query "InstanceTypeOfferings[].Location" --output table
if ($LASTEXITCODE -ne 0) {
    Write-Warning "Could not query instance type offerings. Check EC2 read permissions."
}

Write-Host "`n--- IAM role read check ---" -ForegroundColor Cyan
$roleNames = @("LabRole")
$clusterRoleName = Read-Host "Full EKS cluster role name from IAM console (Enter to skip)"
$nodeRoleName = Read-Host "Full EKS node role name from IAM console (Enter to skip)"
$ebsRoleName = Read-Host "Full EBS CSI role name, if one already exists (Enter to skip)"
foreach ($candidate in @($clusterRoleName, $nodeRoleName, $ebsRoleName)) {
    if (-not [string]::IsNullOrWhiteSpace($candidate)) { $roleNames += $candidate.Trim() }
}

foreach ($roleName in ($roleNames | Select-Object -Unique)) {
    Write-Host ("Checking {0} ..." -f $roleName)
    $roleOutput = & aws iam get-role --role-name $roleName --query "Role.{Arn:Arn,Trust:AssumeRolePolicyDocument}" --output json 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Host $roleOutput -ForegroundColor Green
        $policyOutput = & aws iam list-attached-role-policies --role-name $roleName --output table 2>&1
        if ($LASTEXITCODE -eq 0) { Write-Host $policyOutput }
        else { Write-Warning "Role was readable, but attached policies could not be listed." }
    }
    else {
        Write-Warning "Learner Lab denied iam:GetRole or the role was not found. Verify the full role name and trust/policies in the AWS console. Do not assume LabRole can serve as both the EKS cluster role and node role."
        Write-Host $roleOutput
    }
}

Write-Host "`nPreflight completed. This script did not create or modify AWS resources." -ForegroundColor Green
