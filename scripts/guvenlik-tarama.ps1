# Güvenlik taraması: lisans, kaynak, yasaklı crate, bilinen açıklar ve SBOM.
# Kullanım (repo kökünden):  powershell -File scripts\guvenlik-tarama.ps1
# Gerekenler: cargo install --locked cargo-deny cargo-audit cargo-cyclonedx
# Çıktılar: guvenlik-rapor\ klasörü. Herhangi bir kontrol başarısızsa çıkış kodu 1 olur.

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$out = Join-Path $root 'guvenlik-rapor'
New-Item -ItemType Directory -Force $out | Out-Null

$failed = @()

function Invoke-Check {
    param([string]$Name, [string]$LogFile, [scriptblock]$Command)
    Write-Host "== $Name" -ForegroundColor Cyan
    & $Command *>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath (Join-Path $out $LogFile)
    if ($LASTEXITCODE -ne 0) {
        Write-Host "   BAŞARISIZ: $Name" -ForegroundColor Red
        $script:failed += $Name
    } else {
        Write-Host "   TAMAM: $Name" -ForegroundColor Green
    }
}

Invoke-Check 'cargo deny (lisans, kaynak, yasaklar, açıklar)' 'cargo-deny.txt' {
    cargo deny --color never check
}

Invoke-Check 'cargo audit (RustSec açık veritabanı)' 'cargo-audit.txt' {
    cargo audit --color never
}

Invoke-Check 'cargo cyclonedx (SBOM)' 'cargo-cyclonedx.txt' {
    cargo cyclonedx --format json --spec-version 1.5 --all-features
}
# cyclonedx dosyaları her crate klasörüne yazar; rapor klasörüne topla.
Get-ChildItem -Recurse -Filter '*.cdx.json' -Path crates, examples -ErrorAction SilentlyContinue |
    Move-Item -Destination $out -Force

Write-Host ''
if ($failed.Count -gt 0) {
    Write-Host "Başarısız kontroller: $($failed -join ', ')" -ForegroundColor Red
    exit 1
}
Write-Host "Bütün kontroller geçti. Raporlar: $out" -ForegroundColor Green
exit 0
