$base = "https://bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io"
try {
    $wr = [System.Net.HttpWebRequest]::Create("$base/api/v1/rutas")
    $wr.Accept = "application/json"
    $wr.Headers.Add("X-API-Version", "1.0")
    $resp = $wr.GetResponse()
    $stream = $resp.GetResponseStream()
    $reader = New-Object System.IO.StreamReader($stream)
    Write-Host "Success 200:" $reader.ReadToEnd()
} catch [System.Net.WebException] {
    if ($_.Exception.Response) {
        $respStream = $_.Exception.Response.GetResponseStream()
        $reader = New-Object System.IO.StreamReader($respStream)
        Write-Host "HTTP Status:" ([int]$_.Exception.Response.StatusCode)
        Write-Host "Response Body:" $reader.ReadToEnd()
    } else {
        Write-Host "No response:" $_.Exception.Message
    }
}
