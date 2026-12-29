# Izdanje: web (PWA) + Android APK na istoj domeni.
#
#   powershell -ExecutionPolicy Bypass -File tool\release.ps1
#   powershell -ExecutionPolicy Bypass -File tool\release.ps1 -SkipTests
#
# APK se gradi lokalno (stabilan debug potpis), pa se preko CI-ja samo
# preuzima s produkcije — inače bi svaki CI build imao drugi potpis i
# Android bi odbio instalaciju preko postojeće aplikacije.
#
# Verziju podigni u pubspec.yaml prije izdanja (`flutter pub get` po potrebi).

param(
    [switch]$SkipTests,
    [string]$ProjectName = 'scramble',
    [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# 1. Verzija iz pubspec.yaml
$pubspec = Get-Content pubspec.yaml -Raw
if ($pubspec -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?') {
    throw 'Ne mogu pročitati verziju iz pubspec.yaml.'
}
$version = $Matches[1]
Write-Host "Verzija: $version"

# 2. Provjere
if (-not $SkipTests) {
    flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'flutter analyze nije prošao.' }
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'flutter test nije prošao.' }
}

# 3. Web (PWA) i Android APK (arm64, Android 9+)
$build = (git rev-parse --short HEAD).Trim()

flutter build web --release --no-web-resources-cdn
if ($LASTEXITCODE -ne 0) { throw 'Web build nije prošao.' }

flutter build apk --release --target-platform android-arm64
if ($LASTEXITCODE -ne 0) { throw 'APK build nije prošao.' }

# 4. APK u build/web/downloads (Cloudflare Pages dopušta do 25 MiB po datoteci).
#    Ime sadrži build (sha) da CDN nikad ne posluži staru datoteku.
$download = Join-Path $root 'build\web\downloads'
New-Item -ItemType Directory -Force -Path $download | Out-Null
$apkName = "scramble-$version-$build.apk"
$apkSource = Join-Path $root 'build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $apkSource)) { throw "Nedostaje $apkSource" }
Copy-Item $apkSource (Join-Path $download $apkName) -Force
Copy-Item $apkSource (Join-Path $download 'scramble-latest.apk') -Force
$size = [math]::Round((Get-Item $apkSource).Length / 1MB, 1)
Write-Host "APK: $apkName ($size MB)"
if ($size -ge 25) { throw 'APK je veći od 25 MiB — Cloudflare Pages ga neće prihvatiti.' }

# 5. Verzija i ime datoteke na stranici za preuzimanje.
$page = Join-Path $root 'build\web\download\index.html'
$html = [IO.File]::ReadAllText($page, [Text.Encoding]::UTF8)
$html = $html -replace '\{\{VERSION\}\}', $version
$html = $html -replace '\{\{APK\}\}', "../downloads/$apkName"
[IO.File]::WriteAllText($page, $html, (New-Object System.Text.UTF8Encoding($false)))

# 6. Cache-busting ulaznih datoteka
$buildId = "${build}r"
$index = Join-Path $root 'build\web\index.html'
$text = [IO.File]::ReadAllText($index)
$text = $text -replace '__BUILD_ID__', $buildId
$text = [regex]::Replace($text, 'flutter_bootstrap\.js\?v=[0-9A-Za-z-]+', "flutter_bootstrap.js?v=$buildId")
[IO.File]::WriteAllText($index, $text, (New-Object System.Text.UTF8Encoding($false)))

$sw = Join-Path $root 'build\web\sw.js'
$text = [IO.File]::ReadAllText($sw)
$text = $text -replace '__BUILD_ID__', $buildId
[IO.File]::WriteAllText($sw, $text, (New-Object System.Text.UTF8Encoding($false)))

$bootstrap = Join-Path $root 'build\web\flutter_bootstrap.js'
$text = [IO.File]::ReadAllText($bootstrap)
$text = [regex]::Replace($text, 'main\.dart\.js(\?v=[0-9A-Za-z-]+)?', "main.dart.js?v=$buildId")
[IO.File]::WriteAllText($bootstrap, $text, (New-Object System.Text.UTF8Encoding($false)))

# 7. Deploy
cmd /c "npx --yes wrangler@4 pages deploy build/web --project-name $ProjectName --branch $Branch"
if ($LASTEXITCODE -ne 0) { throw 'Deploy nije prošao.' }

Write-Host "Gotovo. APK: https://scramble.working-pig.com/download/"
