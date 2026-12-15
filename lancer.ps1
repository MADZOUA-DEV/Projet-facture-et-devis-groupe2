# Lanceur Windows (appelé par lancer.bat) : vérifie Docker, crée .env avec des mots de passe
# aléatoires au premier lancement, démarre l'application et ouvre le navigateur.
Set-Location -Path $PSScriptRoot

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  Write-Host "Docker n'est pas installé. Téléchargez Docker Desktop : https://www.docker.com/products/docker-desktop/"
  Read-Host "Appuyez sur Entrée pour fermer"; exit 1
}
docker info *> $null
if ($LASTEXITCODE -ne 0) {
  Write-Host "Docker est installé mais pas démarré. Ouvrez Docker Desktop, attendez qu'il soit prêt, puis relancez."
  Read-Host "Appuyez sur Entrée pour fermer"; exit 1
}

function Alea([int]$octets) {
  $b = New-Object byte[] $octets
  [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
  -join ($b | ForEach-Object { $_.ToString('x2') })
}

if (-not (Test-Path ".env")) {
  Write-Host "Première utilisation : création de vos réglages."
  do {
    $sec = Read-Host "Choisissez le mot de passe de l'administrateur (8 caractères minimum, lettres et chiffres seulement)" -AsSecureString
    $mdp = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
    $ok = $mdp -match '^[A-Za-z0-9]{8,}$'
    if (-not $ok) { Write-Host "Mot de passe refusé : 8 caractères minimum, lettres et chiffres uniquement." }
  } until ($ok)
  $lignes = @(
    "OWNER_DB_PASSWORD=$(Alea 16)", "APP_DB_PASSWORD=$(Alea 16)", "LECTURE_DB_PASSWORD=$(Alea 16)",
    "SECRET_KEY=$(Alea 32)", "ADMIN_LOGIN=admin", "ADMIN_NOM=Administrateur",
    "ADMIN_PASSWORD=$mdp", "CHARGER_DEMO=0"
  )
  Set-Content -Path ".env" -Value $lignes -Encoding ascii
  Write-Host "Réglages enregistrés dans .env (ne le partagez jamais). Identifiant : admin"
}

Write-Host "Démarrage (le premier lancement télécharge les images, soyez patient)..."
docker compose -f docker-compose.release.yml up -d
if ($LASTEXITCODE -ne 0) { Write-Host "Échec du démarrage."; Read-Host "Entrée pour fermer"; exit 1 }

Write-Host "Attente de l'application..."
for ($i = 0; $i -lt 90; $i++) {
  try { Invoke-WebRequest -Uri "http://127.0.0.1:8000/" -UseBasicParsing -TimeoutSec 2 | Out-Null; break } catch { Start-Sleep -Seconds 2 }
}
$url = "http://127.0.0.1:8000/interface/"
Write-Host "Application prête : $url"
Start-Process $url
Write-Host "Pour arrêter : docker compose -f docker-compose.release.yml stop"
Read-Host "Appuyez sur Entrée pour fermer"
