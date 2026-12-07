# Start the interactive Claude Code CLI with Agent Teams enabled for this process.
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$previousTeamSetting = $env:CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS
$claude = Get-Command claude -ErrorAction Stop

Push-Location -LiteralPath $repoRoot
try {
    $env:CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS = '1'
    Write-Host 'Claude Code Agent Teams: /mes-team <task>'
    & $claude
    $claudeExitCode = $LASTEXITCODE
} finally {
    $env:CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS = $previousTeamSetting
    Pop-Location
}

exit $claudeExitCode
