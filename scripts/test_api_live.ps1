$base = "https://bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io"
$headers = @{ "Accept" = "application/json"; "X-API-Version" = "1.0" }

Write-Host "=== 1. HEALTH CHECK ==="
try {
    $res = Invoke-RestMethod -Uri "$base/health" -Method Get -TimeoutSec 15
    Write-Host "Status: 200 OK | Response:" ($res | ConvertTo-Json -Compress)
} catch {
    Write-Host "Health Error:" $_.Exception.Message
}

Write-Host "`n=== 2. RUTAS ==="
$firstRouteId = $null
try {
    $res = Invoke-RestMethod -Uri "$base/api/v1/rutas" -Method Get -Headers $headers -TimeoutSec 15
    $cnt = if ($res.items) { $res.items.Count } else { $res.Count }
    Write-Host "Status: 200 OK | Total items:" $cnt
    if ($res.items -and $res.items.Count -gt 0) {
        $firstRoute = $res.items[0]
        $firstRouteId = $firstRoute.id
        Write-Host "Primera Ruta:" ($firstRoute | ConvertTo-Json -Compress)
    }
} catch {
    Write-Host "Rutas Error:" $_.Exception.Message
}

Write-Host "`n=== 3. DETALLE DE RUTA Y PARADAS ==="
if ($firstRouteId) {
    try {
        $routeDetail = Invoke-RestMethod -Uri "$base/api/v1/rutas/$firstRouteId" -Method Get -Headers $headers -TimeoutSec 15
        Write-Host "Detalle Ruta $firstRouteId`: Status 200 OK | Nombre:" $routeDetail.nombre "| Codigo:" $routeDetail.codigo
    } catch {
        Write-Host "Detalle Ruta Error:" $_.Exception.Message
    }

    try {
        $paradas = Invoke-RestMethod -Uri "$base/api/v1/rutas/$firstRouteId/paradas" -Method Get -Headers $headers -TimeoutSec 15
        $pCount = if ($paradas.items) { $paradas.items.Count } else { $paradas.Count }
        Write-Host "Paradas de la ruta`: Status 200 OK | Cantidad:" $pCount
        if ($paradas.Count -gt 0) {
            Write-Host "Primera parada:" ($paradas[0] | ConvertTo-Json -Compress)
        }
    } catch {
        Write-Host "Paradas Error:" $_.Exception.Message
    }

    try {
        $geom = Invoke-RestMethod -Uri "$base/api/v1/rutas/$firstRouteId/geometria" -Method Get -Headers $headers -TimeoutSec 15
        Write-Host "Geometria de la ruta`: Status 200 OK | Tipo:" $geom.tipo "| Coordenadas:" $geom.coordenadas.Count
    } catch {
        Write-Host "Geometria Error:" $_.Exception.Message
    }
}

Write-Host "`n=== 4. EMPRESAS ==="
try {
    $res = Invoke-RestMethod -Uri "$base/api/v1/empresas" -Method Get -Headers $headers -TimeoutSec 15
    $cnt = if ($res.items) { $res.items.Count } else { $res.Count }
    Write-Host "Empresas`: Status 200 OK | Total:" $cnt
    if ($res.items -and $res.items.Count -gt 0) {
        Write-Host "Primera empresa:" ($res.items[0] | ConvertTo-Json -Compress)
    }
} catch {
    Write-Host "Empresas Error:" $_.Exception.Message
}

Write-Host "`n=== 5. MEDIOS DE TRANSPORTE ==="
try {
    $res = Invoke-RestMethod -Uri "$base/api/v1/medios-transporte" -Method Get -Headers $headers -TimeoutSec 15
    $cnt = if ($res.items) { $res.items.Count } else { $res.Count }
    Write-Host "Medios Transporte`: Status 200 OK | Total:" $cnt
    if ($res.Count -gt 0) {
        Write-Host "Primer medio:" ($res[0] | ConvertTo-Json -Compress)
    }
} catch {
    Write-Host "Medios Error:" $_.Exception.Message
}

Write-Host "`n=== 6. DESTINOS ==="
try {
    $res = Invoke-RestMethod -Uri "$base/api/v1/destinos" -Method Get -Headers $headers -TimeoutSec 15
    $cnt = if ($res.items) { $res.items.Count } else { $res.Count }
    Write-Host "Destinos`: Status 200 OK | Total:" $cnt
    if ($res.items -and $res.items.Count -gt 0) {
        Write-Host "Primer destino:" ($res.items[0] | ConvertTo-Json -Compress)
    }
} catch {
    Write-Host "Destinos Error:" $_.Exception.Message
}
