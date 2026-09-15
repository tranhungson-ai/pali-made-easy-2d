# Repeatable acceptance check for the vertical slice - needs NO running editor.
#
#   pwsh -File tools/qa/run_headless.ps1
#
# Runs the QA probe scene in a headless Godot, which registers the autoloads and
# loads the real curated content, then exits non-zero if any requirement fails.
# See scripts/tests/qa_probe.gd for what is asserted.

$ErrorActionPreference = "Stop"

$godot = "D:\Project\tools\godot\Godot_v4.7.2-stable_win64.exe"
$project = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)   # ...\Godot-Game
if (-not (Test-Path $godot)) { Write-Error "Godot binary not found: $godot" }
if (-not (Test-Path (Join-Path $project "project.godot"))) {
	Write-Error "Not a Godot project: $project"
}

Write-Host "Running headless QA probe against $project"
$output = & $godot --headless --path $project --quit-after 300 `
	res://scenes/tests/QaProbe.tscn 2>&1 | Out-String

# Godot's own log-rotation noise is not a finding.
$relevant = ($output -split "`r?`n") | Where-Object {
	$_ -notmatch 'Failed to open .user://logs' -and
	$_ -notmatch 'Failed to open log file' -and
	$_.Trim() -ne ''
}
$relevant | ForEach-Object { Write-Host $_ }

if ($output -match "QA PROBE PASS") {
	Write-Host ""
	Write-Host "RESULT: PASS"
	exit 0
}
Write-Host ""
Write-Host "RESULT: FAIL"
exit 1