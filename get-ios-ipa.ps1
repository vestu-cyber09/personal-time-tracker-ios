param(
    [ValidateRange(1, 240)]
    [int]$TimeoutMinutes = 90
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw "GitHub CLI (gh) is required. Install it and run 'gh auth login' once."
}

$repoRoot = $PSScriptRoot
$branch = (& git -C $repoRoot branch --show-current).Trim()
if ($LASTEXITCODE -ne 0) {
    throw "Could not read the current Git branch."
}
if ($branch -ne "main") {
    throw "Switch to the main branch before waiting for its iOS build. Current branch: $branch"
}

$headSha = (& git -C $repoRoot rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) {
    throw "Could not read the current Git commit."
}

$origin = (& git -C $repoRoot remote get-url origin).Trim()
if ($LASTEXITCODE -ne 0 -or -not $origin) {
    throw "Could not read the origin remote from '$repoRoot'."
}
$repository = $origin -replace '^(https?://github\.com/|git@github\.com:)', '' -replace '\.git$', ''
if ($repository -notmatch '^[^/]+/[^/]+$') {
    throw "Could not parse a GitHub owner/repository from origin: $origin"
}

$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
$run = $null

Write-Host "Waiting for the iOS Actions build for $branch@$($headSha.Substring(0, 7))..."
while ((Get-Date) -lt $deadline) {
    $runsJson = & gh run list `
        --repo $repository `
        --workflow ios-build.yml `
        --branch $branch `
        --commit $headSha `
        --limit 20 `
        --json databaseId,headSha,status,conclusion,url
    if ($LASTEXITCODE -ne 0) {
        throw "Could not query GitHub Actions. Check your network and run 'gh auth status'."
    }

    $run = @($runsJson | ConvertFrom-Json) |
        Where-Object { $_.headSha -eq $headSha } |
        Select-Object -First 1

    if ($run) {
        if ($run.status -eq "completed") {
            if ($run.conclusion -ne "success") {
                throw "The iOS build finished with '$($run.conclusion)'. Inspect $($run.url)"
            }
            break
        }
        Write-Host "Build $($run.databaseId) is $($run.status)..."
    } else {
        Write-Host "No Actions run found for this commit yet..."
    }
    Start-Sleep -Seconds 15
}

if (-not $run -or $run.status -ne "completed" -or $run.conclusion -ne "success") {
    throw "Timed out waiting for the iOS build after $TimeoutMinutes minutes."
}

$artifactDirectory = Join-Path $repoRoot "BuildArtifacts\ios-build-$($headSha.Substring(0, 7))-run-$($run.databaseId)"
if (Test-Path -LiteralPath $artifactDirectory) {
    $existingIpas = @(Get-ChildItem -LiteralPath $artifactDirectory -Filter "*.ipa" -File -Recurse)
    if ($existingIpas.Count -ne 1) {
        throw "The output folder already exists but does not contain exactly one IPA: $artifactDirectory"
    }

    Write-Host "Build succeeded: $($run.url)"
    Write-Host "IPA already downloaded: $($existingIpas[0].FullName)"
    return
}

& gh run download $run.databaseId `
    --repo $repository `
    --name personal-timer-ios-unsigned-ipa `
    --dir $artifactDirectory
if ($LASTEXITCODE -ne 0) {
    throw "Could not download the unsigned iOS IPA artifact from run $($run.databaseId)."
}

$ipaFiles = @(Get-ChildItem -LiteralPath $artifactDirectory -Filter "*.ipa" -File -Recurse)
if ($ipaFiles.Count -ne 1) {
    throw "Expected one IPA in '$artifactDirectory', found $($ipaFiles.Count)."
}

Write-Host ""
Write-Host "Build succeeded: $($run.url)"
Write-Host "IPA ready: $($ipaFiles[0].FullName)"
Write-Host "Load this IPA into Sideloadly on Windows and install it to your iPhone over USB."
Write-Host "Keep the Live Activity extension; do not change the bundle ID or remove extensions."
