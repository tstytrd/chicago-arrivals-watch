# Creates the Connect IQ developer key (RSA 4096, PKCS#8 DER) outside the repo.
# Refuses to overwrite an existing key.
. "$PSScriptRoot\common.ps1"

& $Java (Join-Path $RepoRoot 'tools\GenKey.java') $DevKey
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Back this file up somewhere safe. Store updates must be signed with the same key."
