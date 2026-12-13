$ErrorActionPreference = 'Stop'

$workflow = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..' '.github' 'workflows' 'default.yml') -Raw
$jobs = $workflow -split '(?m)^  deploy_environment:'
if ($jobs.Count -ne 2) { throw 'The workflow must keep separate jobs for callers with and without an environment.' }
$withoutEnvironment = $jobs[0].Substring($jobs[0].IndexOf('  deploy:'))
$withEnvironment = $jobs[1]

if ($withoutEnvironment -notmatch "if: \$\{\{ inputs.environment == '' \}\}" -or $withEnvironment -notmatch "if: \$\{\{ inputs.environment != '' \}\}") {
  throw 'Exactly one job must run, selected by whether an environment is given.'
}
if ($withEnvironment -notmatch 'environment: \$\{\{ inputs.environment \}\}' -or $withoutEnvironment -match 'environment: \$\{\{') {
  throw 'Only the environment job may declare an environment.'
}
$steps = { param($job) $job.Substring($job.IndexOf('    steps:')).Trim() }
if ((& $steps $withoutEnvironment) -ne (& $steps $withEnvironment)) {
  throw 'Both jobs must run identical steps.'
}
foreach ($expected in 'uses: codebeltnet/nuget-push@', 'api-key: ${{ secrets.NUGET_TOKEN }}', 'source: ${{ inputs.source }}', 'validate-release: ${{ inputs.validate-release }}',
  'version: ${{ inputs.version }}', 'expected-commit-sha: ${{ inputs.expected-commit-sha }}', 'expected-package-ids: ${{ inputs.expected-package-ids }}',
  'verbosity-level: ${{ inputs.verbosity-level }}') {
  if (-not $withoutEnvironment.Contains($expected)) { throw "Publication must be delegated with: $expected" }
}
foreach ($unexpected in 'dotnet nuget push', 'trusted-publishing', 'id-token') {
  if ($workflow.Contains($unexpected)) { throw "The reusable workflow must not contain: $unexpected" }
}

Write-Host 'NuGet push reusable workflow contract passed.'
