$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$web = Join-Path $project 'builds/universidad/web-mfa'
foreach ($file in @('index.html', 'index.js', 'index.wasm', 'index.pck')) {
    if (-not (Test-Path -LiteralPath (Join-Path $web $file))) {
        throw 'Completa primero la exportación Web con JUGAR_CON_MFA.bat.'
    }
}

$builds = Join-Path $project 'builds'
$package = Join-Path $builds ('mfa-publico-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$files = @(
    'tools/auth/server.mjs',
    'tools/auth/credentials.mjs',
    'tools/auth/acceso.css',
    'assets/sprites/backgrounds/kora/level_1_1/ruinas_cristalinas.png',
    'deploy/mfa/Dockerfile',
    'deploy/mfa/compose.yaml',
    'deploy/mfa/Caddyfile',
    'docs/ACCESO_MFA.md'
)
foreach ($file in $files) {
    $target = Join-Path $package $file
    New-Item -ItemType Directory -Force (Split-Path -Parent $target) | Out-Null
    Copy-Item -LiteralPath (Join-Path $project $file) -Destination $target
}
$targetWeb = Join-Path $package 'builds/universidad/web-mfa'
New-Item -ItemType Directory -Force $targetWeb | Out-Null
Get-ChildItem -LiteralPath $web -Filter 'index.*' -File | Copy-Item -Destination $targetWeb
$zip = "$package.zip"
& tar.exe -a -cf $zip -C $package assets builds deploy docs tools
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear el ZIP de despliegue.' }
Write-Output "Paquete de despliegue: $zip"
