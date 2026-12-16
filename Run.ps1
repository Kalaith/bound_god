param(
    [string]$GodotExe = '',
    [string[]]$GameArgs = @()
)
# Plays the game from source with the installed standard Godot 4.7 editor
# (the newest 4.7.x in Program Files unless -GodotExe says otherwise).
#
# Headless checks: from PowerShell pass an array, e.g.
#   .\Run.ps1 -GameArgs @('--headless','--audio-driver','Dummy','--script','res://tools/sim_checks.gd')
# From bash, call the console executable directly instead:
#   "/c/Program Files/Godot/Godot_v4.7.2-stable_win64_console.exe" --path . --headless --script res://tools/sim_checks.gd
# `powershell -File Run.ps1 -GameArgs '--headless','--x'` hands this script one
# comma-joined string; it is split back below so --headless is not lost (which
# would open a game window instead).
$ErrorActionPreference = 'Stop'
if ($GameArgs.Count -eq 1 -and $GameArgs[0] -match ',--') {
    $GameArgs = @($GameArgs[0] -split ',' | Where-Object { $_ })
    Write-Warning ('GameArgs arrived as one comma-joined string; split into: ' + ($GameArgs -join ' '))
}
if (-not $GodotExe) {
    $installed = Get-ChildItem -Path 'C:\Program Files\Godot' -Filter 'Godot_v4.7.*-stable_win64_console.exe' -ErrorAction SilentlyContinue |
        Sort-Object { [version]($_.Name -replace '^Godot_v(\d+\.\d+(\.\d+)?)-.*', '$1') } -Descending | Select-Object -First 1
    if ($installed) { $GodotExe = $installed.FullName }
}
if (-not $GodotExe -or -not (Test-Path -LiteralPath $GodotExe -PathType Leaf)) {
    throw 'Godot executable not found. Pass -GodotExe with the path to your installed Godot 4.7 executable.'
}
& $GodotExe --path $PSScriptRoot @GameArgs
exit $LASTEXITCODE
