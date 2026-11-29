$base = "https://bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io"

$endpoints = @(
    "/health",
    "/api/v1/auth/login",
    "/api/v1/rutas",
    "/api/v1/empresas",
    "/api/v1/medios-transporte",
    "/api/v1/destinos",
    "/api/v1/paradas/cercanas?lat=19.4326&lng=-99.1332",
    "/api/v1/paradas/autocompletar?q=centro"
)

foreach ($ep in $endpoints) {
    try {
        $wr = [System.Net.HttpWebRequest]::Create("$base$ep")
        $wr.Accept = "application/json"
        $wr.Headers.Add("X-API-Version", "1.0")
        $wr.Timeout = 10000
        $resp = $wr.GetResponse()
        Write-Host "[$([int]$resp.StatusCode) OK] $ep"
    } catch [System.Net.WebException] {
        if ($_.Exception.Response) {
            $code = [int]$_.Exception.Response.StatusCode
            Write-Host "[$code] $ep"
        } else {
            Write-Host "[CONN ERROR] $ep : $($_.Exception.Message)"
        }
    }
}
