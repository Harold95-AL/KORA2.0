$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$node = (Get-Command node -ErrorAction Stop).Source
if ([int]((& $node --version).TrimStart('v').Split('.')[0]) -lt 24) {
    throw 'KORA MFA requiere Node.js 24 o posterior.'
}

$engine = $env:GODOT_PATH
$savedEngine = Join-Path $project '.local\godot-path.txt'
if (-not $engine -and (Test-Path -LiteralPath $savedEngine)) {
    $engine = (Get-Content -LiteralPath $savedEngine -Raw).Trim()
}
if (-not $engine -or -not (Test-Path -LiteralPath $engine)) {
    $engine = (Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}
if (-not $engine) { throw 'No se encontró Godot. Define GODOT_PATH o abre el proyecto con ABRIR_GODOT.bat.' }
$console = $engine -replace '\.exe$', '_console.exe'
if (Test-Path -LiteralPath $console) { $engine = $console }

$output = Join-Path $project 'builds\universidad\web-mfa'
New-Item -ItemType Directory -Force $output | Out-Null
& $engine --headless --path $project --export-release Web (Join-Path $output 'index.html')
if ($LASTEXITCODE -ne 0) { throw 'Falló la exportación Web. Comprueba las plantillas de exportación de Godot.' }
& $node (Join-Path $PSScriptRoot 'auth\server.mjs') $output
exit $LASTEXITCODE
