param(
    [ValidatePattern('^https://[a-z0-9]+\.supabase\.co/?$')]
    [string]$SupabaseUrl,
    [ValidatePattern('^sb_publishable_[a-zA-Z0-9_-]+$')]
    [string]$PublishableKey
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
if ([bool]$SupabaseUrl -ne [bool]$PublishableKey) {
    throw 'Indica la URL y la clave publicable juntas.'
}

$engine = $env:GODOT_PATH
$savedEngine = Join-Path $project '.local/godot-path.txt'
if (-not $engine -and (Test-Path -LiteralPath $savedEngine)) {
    $engine = (Get-Content -LiteralPath $savedEngine -Raw).Trim()
}
if (-not $engine -or -not (Test-Path -LiteralPath $engine)) {
    $engine = (Get-Command godot, godot4 -ErrorAction SilentlyContinue | Select-Object -First 1).Source
}
if (-not $engine) { throw 'No se encontró Godot. Define GODOT_PATH.' }
$console = $engine -replace '\.exe$', '_console.exe'
if (Test-Path -LiteralPath $console) { $engine = $console }

$package = Join-Path $project ('builds/kora-nube-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$game = Join-Path $package 'game'
New-Item -ItemType Directory -Path $game -Force | Out-Null
& $engine --headless --path $project --log-file "$package.export.log" --export-release Web (Join-Path $game 'index.html')
if ($LASTEXITCODE -ne 0) { throw 'Falló la exportación Web. Comprueba las plantillas de Godot.' }
foreach ($file in @('index.html', 'index.js', 'index.wasm', 'index.pck')) {
    if (-not (Test-Path -LiteralPath (Join-Path $game $file))) {
        throw "Godot no generó el archivo $file."
    }
}

$cloud = Join-Path $project 'deploy/cloud'
Copy-Item -LiteralPath (Join-Path $cloud 'bridge.js') -Destination $game
$gameIndex = Join-Path $game 'index.html'
$shell = Get-Content -LiteralPath $gameIndex -Raw
if (-not $shell.Contains('</head>')) { throw 'La plantilla Web no contiene el cierre de head.' }
$shell.Replace('</head>', '<script src="bridge.js"></script></head>') |
    Set-Content -LiteralPath $gameIndex -Encoding UTF8
foreach ($file in @('index.html', 'acceso.js', 'cloud.css', 'progress.js', 'portada.css', 'amanecer.jpg', 'explorador-planeta.png')) {
    Copy-Item -LiteralPath (Join-Path $cloud $file) -Destination $package
}
Copy-Item -LiteralPath (Join-Path $project 'tools/auth/acceso.css') -Destination $package
$portal = Join-Path $package 'index.html'
Copy-Item -LiteralPath (Join-Path $project 'assets/fonts/silkscreen/Silkscreen-Regular.ttf') -Destination $package
$allowedOrigin = if ($SupabaseUrl) { $SupabaseUrl.TrimEnd('/') } else { '' }
(Get-Content -LiteralPath $portal -Raw).Replace('__KORA_SUPABASE_ORIGIN__', $allowedOrigin) |
    Set-Content -LiteralPath $portal -Encoding UTF8
Copy-Item -LiteralPath (Join-Path $project 'assets/sprites/backgrounds/kora/level_1_1/ruinas_cristalinas.png') -Destination (Join-Path $package 'fondo.png')
New-Item -ItemType File -Path (Join-Path $package '.nojekyll') | Out-Null
$configPath = Join-Path $package 'config.js'
if ($SupabaseUrl) {
    @(
        "export const supabaseUrl = '$($SupabaseUrl.TrimEnd('/'))';"
        "export const publishableKey = '$PublishableKey';"
    ) | Set-Content -LiteralPath $configPath -Encoding ascii
} else {
    Copy-Item -LiteralPath (Join-Path $cloud 'config.example.js') -Destination $configPath
}

$zip = "$package.zip"
& tar.exe -a -cf $zip -C $package .
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el ZIP Web.' }
Write-Output "Paquete Web: $zip"
