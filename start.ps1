$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:3000/")
$listener.Start()
Write-Host "VERA Admin running at http://localhost:3000/"

$publicPath = Join-Path $PSScriptRoot "public"

while ($listener.IsListening) {
    $context = $listener.GetContext()
    $request = $context.Request
    $path = $request.Url.AbsolutePath
    
    if ($path -eq "/") { $path = "/index-local.html" }
    
    $filePath = Join-Path $publicPath $path.TrimStart("/")
    
    if (Test-Path $filePath) {
        $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
        $mime = "text/html; charset=utf-8"
        if ($ext -eq ".css") { $mime = "text/css; charset=utf-8" }
        elseif ($ext -eq ".js") { $mime = "application/javascript; charset=utf-8" }
        elseif ($ext -eq ".png") { $mime = "image/png" }
        elseif ($ext -eq ".jpg" -or $ext -eq ".jpeg") { $mime = "image/jpeg" }
        elseif ($ext -eq ".svg") { $mime = "image/svg+xml" }
        
        $content = [System.IO.File]::ReadAllBytes($filePath)
        $response = $context.Response
        $response.StatusCode = 200
        $response.ContentType = $mime
        $response.ContentLength64 = $content.Length
        $response.OutputStream.Write($content, 0, $content.Length)
        $response.OutputStream.Flush()
        $response.Close()
    } else {
        $response = $context.Response
        $response.StatusCode = 404
        $response.Close()
    }
}
