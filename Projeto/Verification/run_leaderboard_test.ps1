param(
	[Parameter(Mandatory)]
	[string]$GodotPath
)

$ErrorActionPreference = 'Stop'
$godot = (Resolve-Path -LiteralPath $GodotPath).ProviderPath
$project = (Get-Item -LiteralPath $PSScriptRoot).Parent.FullName
$testRoot = Join-Path ([IO.Path]::GetTempPath()) "daydream-ranking-$([Guid]::NewGuid())"
$originalAppData = $env:APPDATA
$originalTestDir = $env:DAYDREAM_RANKING_TEST_USER_DIR

function Invoke-RankingTests {
	param([string]$Suite, [string[]]$Modes)

	$env:APPDATA = Join-Path $testRoot $Suite
	$env:DAYDREAM_RANKING_TEST_USER_DIR = Join-Path $env:APPDATA 'Godot/app_userdata/Daydream Runner'
	New-Item -ItemType Directory -Path $env:DAYDREAM_RANKING_TEST_USER_DIR | Out-Null
	for ($step = 0; $step -lt $Modes.Count; $step++) {
		$mode = $Modes[$step]
		$stdout = Join-Path $testRoot "$Suite-$step-$mode.out.log"
		$stderr = Join-Path $testRoot "$Suite-$step-$mode.err.log"
		$arguments = @(
			'--headless', '--fixed-fps', '60', '--quit-after', '600',
			'--path', ('"{0}"' -f $project),
			'res://Verification/leaderboard_test.tscn', '--', $mode
		)
		$process = Start-Process -FilePath $godot -ArgumentList $arguments -WindowStyle Hidden `
			-RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru -Wait
		$outputLines = Get-Content -LiteralPath $stdout -Encoding UTF8
		$outputLines | Write-Host
		Get-Content -LiteralPath $stderr -Encoding UTF8 | Write-Host
		if ($process.ExitCode -ne 0 -or $outputLines -notcontains "LEADERBOARD: 0 falhas ($mode)") {
			throw "O teste '$mode' falhou. Logs em $testRoot"
		}
	}
}

try {
	Invoke-RankingTests -Suite 'persistence' -Modes 'write', 'quit-unconfirmed', 'phase-five-write', 'read'
	Invoke-RankingTests -Suite 'invalid-data' -Modes 'prepare-mixed', 'mixed', 'read-repaired'
	Invoke-RankingTests -Suite 'legacy' -Modes 'prepare-legacy', 'read-migrated', 'read-migrated'
	Invoke-RankingTests -Suite 'unnamed' -Modes 'prepare-unnamed', 'read-cleaned', 'read-cleaned'
	Write-Host "Dados isolados e logs em $testRoot"
} finally {
	$env:APPDATA = $originalAppData
	$env:DAYDREAM_RANKING_TEST_USER_DIR = $originalTestDir
}
