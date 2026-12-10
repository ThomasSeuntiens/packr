# Zet Packr vanaf de USB-stick op GitHub (main + develop) zodat GitHub Actions de iOS-app bouwt.
$ErrorActionPreference = 'Continue'
trap {
    Write-Host ""
    Write-Host "Onverwachte fout: $_" -ForegroundColor Red
    Read-Host "Druk op Enter om te sluiten"
    exit 1
}

$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root

function Stop-Met($tekst) {
    Write-Host ""
    Write-Host $tekst -ForegroundColor Red
    Read-Host "Druk op Enter om te sluiten"
    exit 1
}

function Git-Run {
    & git @args
    if ($LASTEXITCODE -ne 0) { Stop-Met "Git-opdracht mislukt: git $($args -join ' ')" }
}

$portableGit = Join-Path (Split-Path -Parent $root) 'PortableGit\cmd'
if (Test-Path -LiteralPath (Join-Path $portableGit 'git.exe')) {
    $env:PATH = "$portableGit;$env:PATH"
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Stop-Met "Git is niet geinstalleerd. Installeer het via https://git-scm.com/download/win en start dit script opnieuw."
}

# USB-sticks (FAT/exFAT) hebben geen eigenaar; Git weigert ze dan. Alleen voor dit script toestaan.
$env:GIT_CONFIG_COUNT = '1'
$env:GIT_CONFIG_KEY_0 = 'safe.directory'
$env:GIT_CONFIG_VALUE_0 = ($root -replace '\\', '/')

Write-Host "Packr naar GitHub" -ForegroundColor Cyan
Write-Host "Map: $root"
Write-Host ""

if (-not (Test-Path -LiteralPath (Join-Path $root '.git'))) {
    Git-Run init -b main
}

if (-not (git config user.name)) {
    $naam = Read-Host "Je naam (voor de commits)"
    Git-Run config user.name $naam
}
if (-not (git config user.email)) {
    $mail = Read-Host "Je GitHub-e-mailadres"
    Git-Run config user.email $mail
}

$gebruiker = Read-Host "Je GitHub-gebruikersnaam"
if ([string]::IsNullOrWhiteSpace($gebruiker)) { Stop-Met "Geen gebruikersnaam opgegeven." }
$repo = Read-Host "Naam van de lege private repository [packr]"
if ([string]::IsNullOrWhiteSpace($repo)) { $repo = 'packr' }
$url = "https://github.com/$gebruiker/$repo.git"

Git-Run add --all
Write-Host ""
Write-Host "Deze bestanden gaan naar GitHub:" -ForegroundColor Cyan
Git-Run status --short
Write-Host ""
$ok = Read-Host "Klopt dit en staan er geen sleutels of persoonlijke bestanden tussen? (j/n)"
if ($ok -notmatch '^[jJyY]') { Stop-Met "Gestopt. Er is niets gecommit of verstuurd." }

& git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
    $heeftCommits = $true
    & git rev-parse --verify HEAD 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) { $heeftCommits = $false }
    $bericht = if ($heeftCommits) { 'Update Packr' } else { 'Importeer Packr' }
    Git-Run commit -m $bericht
}

Git-Run branch -M main
& git rev-parse --verify develop 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { Git-Run branch develop main }

& git remote get-url origin 2>$null | Out-Null
if ($LASTEXITCODE -eq 0) { Git-Run remote set-url origin $url } else { Git-Run remote add origin $url }

Write-Host ""
Write-Host "Versturen naar $url (log in bij GitHub als daarom gevraagd wordt)..." -ForegroundColor Cyan
Git-Run push -u origin main
Git-Run push -u origin develop

Write-Host ""
Write-Host "Klaar! GitHub bouwt de app nu. Bekijk de voortgang onder Actions." -ForegroundColor Green
Start-Process "https://github.com/$gebruiker/$repo/actions"
Read-Host "Druk op Enter om te sluiten"
