$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$lines = Get-Content (Join-Path $root 'pubspec.lock')
$pkgs = @()
$name = $null
$ver = $null
$src = $null
foreach ($l in $lines) {
    if ($l -match '^  ([A-Za-z0-9_]+):\s*$') {
        if ($name -and $src -eq 'hosted' -and $ver) {
            $pkgs += [pscustomobject]@{ name = $name; version = $ver }
        }
        $name = $Matches[1]
        $ver = $null
        $src = $null
    }
    elseif ($l -match '^\s+source: (\w+)') { $src = $Matches[1] }
    elseif ($l -match '^\s+version: "([^"]+)"') { $ver = $Matches[1] }
}
if ($name -and $src -eq 'hosted' -and $ver) {
    $pkgs += [pscustomobject]@{ name = $name; version = $ver }
}

Write-Output "PACKAGES=$($pkgs.Count)"
$queries = @()
foreach ($p in $pkgs) {
    $queries += @{ package = @{ name = $p.name; ecosystem = 'Pub' }; version = $p.version }
}
$body = @{ queries = $queries } | ConvertTo-Json -Depth 6 -Compress
$tmp = Join-Path $env:TEMP 'osv_request.json'
$tmpOut = Join-Path $env:TEMP 'osv_response.json'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($tmp, $body, $utf8NoBom)
& curl.exe -sS -m 120 --ssl-no-revoke -o $tmpOut -X POST -H 'Content-Type: application/json' --data-binary "@$tmp" 'https://api.osv.dev/v1/querybatch'
if ($LASTEXITCODE -ne 0) { throw "OSV request failed: $LASTEXITCODE" }
$resp = Get-Content $tmpOut -Raw | ConvertFrom-Json
if (-not $resp.results -or $resp.results.Count -ne $pkgs.Count) {
    throw "Respuesta OSV inválida: $($resp | ConvertTo-Json -Depth 4 -Compress)"
}

$idx = 0
$findings = @()
foreach ($r in $resp.results) {
    if ($r.vulns) {
        foreach ($v in $r.vulns) {
            $findings += [pscustomobject]@{
                package = $pkgs[$idx].name
                version = $pkgs[$idx].version
                id      = $v.id
                summary = $v.summary
            }
        }
    }
    $idx++
}

Write-Output "FINDINGS=$($findings.Count)"
$outDir = Join-Path $root 'docs/QA_AUDIT_SECOND'
$pkgs | ForEach-Object { "$($_.name)@$($_.version)" } | Set-Content (Join-Path $outDir 'osv_scan_packages.txt')
$resp | ConvertTo-Json -Depth 12 | Set-Content (Join-Path $outDir 'osv_raw_findings.json')
$findings | Format-Table -AutoSize | Out-String -Width 200
