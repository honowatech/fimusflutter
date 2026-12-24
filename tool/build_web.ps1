<#
.SYNOPSIS
    Construit l'application web FIMUS et la dépose dans Backend/public/app.

.DESCRIPTION
    Le backend (dépôt fimusbackoffice, dossier Backend/ ici) est publié par les workflows de
    honowa-ops : le build web doit donc être commité dans ce dépôt-là pour partir en préprod ou en
    production (docs/plan-compatibilite-web.md §6). Ce script enchaîne le build Flutter avec le
    préfixe /app/, vide public/app en gardant son .htaccess (qui n'est pas produit par le build),
    puis copie build/web. Le commit côté backend reste à faire à la main.

.PARAMETER SkipBuild
    Ne relance pas `flutter build web`, copie simplement le build/web existant.

.PARAMETER Backend
    Dossier du dépôt backend. Par défaut Backend/ à côté de ce dépôt.

.EXAMPLE
    .\tool\build_web.ps1
    .\tool\build_web.ps1 -SkipBuild
#>
param(
    [switch]$SkipBuild,
    [string]$Backend = (Join-Path $PSScriptRoot '..\Backend')
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $root

if (-not $SkipBuild) {
    # --no-web-resources-cdn : CanvasKit embarqué plutôt que chargé depuis gstatic.com, pour la
    # CSP du .htaccess et le fonctionnement hors ligne.
    flutter build web --release --base-href /app/ --no-web-resources-cdn
    if ($LASTEXITCODE -ne 0) { throw "flutter build web a échoué (code $LASTEXITCODE)." }
}

$source = Join-Path $root 'build\web'
if (-not (Test-Path (Join-Path $source 'index.html'))) {
    throw "Aucun build dans $source : lancez sans -SkipBuild."
}

$target = Join-Path (Resolve-Path $Backend).Path 'public\app'
New-Item -ItemType Directory -Force $target | Out-Null

# Tout sauf .htaccess : un fichier retiré du build ne doit pas survivre d'une version à l'autre.
Get-ChildItem -Force $target | Where-Object { $_.Name -ne '.htaccess' } | Remove-Item -Recurse -Force
Copy-Item -Path (Join-Path $source '*') -Destination $target -Recurse -Force

# Allègement (≈ 45 Mo → 21 Mo par version dans l'historique git du backend) : ce build est en
# dart2js + CanvasKit, flutter_bootstrap.js ne charge que canvaskit/ (navigateurs non Chromium) et
# canvaskit/chromium/. Les autres variantes servent aux builds --wasm (skwasm, skwasm_heavy, wimp)
# ou à une expérimentation (webparagraph) ; les .js.symbols sont des symboles de débogage jamais
# demandés par le navigateur ; .last_build_id est un marqueur interne de l'outil Flutter.
$canvaskit = Join-Path $target 'canvaskit'
Get-ChildItem -Recurse -File -Filter '*.js.symbols' $target | Remove-Item -Force
foreach ($name in 'skwasm.js', 'skwasm.wasm', 'skwasm_heavy.js', 'skwasm_heavy.wasm', 'wimp.js', 'wimp.wasm', 'webparagraph') {
    $path = Join-Path $canvaskit $name
    if (Test-Path $path) { Remove-Item -Recurse -Force $path }
}
Remove-Item -Force (Join-Path $target '.last_build_id') -ErrorAction SilentlyContinue

$size = [math]::Round(((Get-ChildItem -Recurse -File $target | Measure-Object Length -Sum).Sum / 1MB), 1)
Write-Host "Build copié dans $target ($size Mo)."
Write-Host "Reste à commiter dans le dépôt backend : git -C `"$Backend`" add public/app && git commit"
