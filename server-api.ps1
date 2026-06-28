$ErrorActionPreference = "Stop"

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:3000/")
$listener.Start()

Write-Host "=========================================="
Write-Host "  VERA Admin System"
Write-Host "  Admin: http://localhost:3000/admin"
Write-Host "  API:   http://localhost:3000/api"
Write-Host "=========================================="
Write-Host "Press Ctrl+C to stop"
Write-Host ""

$dataFile = Join-Path $PSScriptRoot "data.json"

function Get-JsonData {
    if (Test-Path $dataFile) {
        $content = Get-Content $dataFile -Raw -Encoding UTF8
        return ($content | ConvertFrom-Json)
    }
    return $null
}

function Save-JsonData($data) {
    $data | ConvertTo-Json -Depth 10 | Out-File -FilePath $dataFile -Encoding UTF8
}

function Send-JsonResponse($context, $data, $statusCode) {
    $response = $context.Response
    $response.StatusCode = $statusCode
    $response.ContentType = "application/json; charset=utf-8"
    $buffer = [System.Text.Encoding]::UTF8.GetBytes(($data | ConvertTo-Json -Depth 10))
    $response.ContentLength64 = $buffer.Length
    $response.OutputStream.Write($buffer, 0, $buffer.Length)
    $response.Close()
}

function Send-HtmlResponse($context, $content, $statusCode) {
    $response = $context.Response
    $response.StatusCode = $statusCode
    $response.ContentType = "text/html; charset=utf-8"
    $buffer = [System.Text.Encoding]::UTF8.GetBytes($content)
    $response.ContentLength64 = $buffer.Length
    $response.OutputStream.Write($buffer, 0, $buffer.Length)
    $response.Close()
}

function Send-FileResponse($context, $filePath, $statusCode) {
    if (Test-Path $filePath) {
        $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
        $mime = "text/plain; charset=utf-8"
        switch ($ext) {
            ".css" { $mime = "text/css; charset=utf-8" }
            ".js" { $mime = "application/javascript; charset=utf-8" }
            ".json" { $mime = "application/json; charset=utf-8" }
            ".png" { $mime = "image/png" }
            ".jpg" { $mime = "image/jpeg" }
            ".svg" { $mime = "image/svg+xml" }
        }
        
        $content = [System.IO.File]::ReadAllBytes($filePath)
        $response = $context.Response
        $response.StatusCode = $statusCode
        $response.ContentType = $mime
        $response.ContentLength64 = $content.Length
        $response.OutputStream.Write($content, 0, $content.Length)
        $response.Close()
        return $true
    }
    return $false
}

function Generate-Id($prefix) {
    return $prefix + [guid]::NewGuid().ToString("N").Substring(0, 8)
}

try {
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $path = $request.Url.AbsolutePath
        $method = $request.HttpMethod
        
        # Static files
        if ($path -eq "/" -or $path -eq "/admin") {
            $filePath = Join-Path (Join-Path $PSScriptRoot "public") "index-api.html"
            if (Test-Path $filePath) {
                $content = Get-Content $filePath -Raw -Encoding UTF8
                Send-HtmlResponse $context $content 200
                continue
            }
        }
        
        if ($path.StartsWith("/css/") -or $path.StartsWith("/js/") -or $path.StartsWith("/images/")) {
            $filePath = Join-Path $PSScriptRoot "public$path"
            if (Send-FileResponse $context $filePath 200) { continue }
        }
        
        # API Routes
        $data = Get-JsonData
        
        # GET /api/products
        if ($path -eq "/api/products" -and $method -eq "GET") {
            Send-JsonResponse $context @{ success=$true; data=$data.products } 200
            continue
        }
        
        # GET /api/products/:id
        if ($path -match "^/api/products/(.+)$" -and $method -eq "GET") {
            $id = $matches[1]
            $product = $data.products | Where-Object { $_.id -eq $id }
            if ($product) {
                Send-JsonResponse $context @{ success=$true; data=$product } 200
            } else {
                Send-JsonResponse $context @{ success=$false; message="Not found" } 404
            }
            continue
        }
        
        # POST /api/products
        if ($path -eq "/api/products" -and $method -eq "POST") {
            $reader = New-Object System.IO.StreamReader($context.Request.InputStream)
            $body = $reader.ReadToEnd() | ConvertFrom-Json
            
            $newProduct = @{
                id = Generate-Id "p"
                name = $body.name
                price = [double]$body.price
                originalPrice = if($body.originalPrice) { [double]$body.originalPrice } else { $null }
                images = if($body.images) { $body.images } else { @() }
                category = if($body.category) { $body.category } else { "Dancewear" }
                categoryId = if($body.categoryId) { [int]$body.categoryId } else { 1 }
                gender = $body.gender
                subCategoryId = [int]$body.subCategoryId
                tags = @("New")
                sales = 0
                rating = 5.0
                description = if($body.description) { $body.description } else { "" }
                specs = if($body.specs) { $body.specs } else { @() }
                materials = if($body.materials) { $body.materials } else { "" }
                status = 1
                createdAt = (Get-Date).ToUniversalTime().ToString("o")
            }
            
            $data.products = @($newProduct) + $data.products
            Save-JsonData $data
            Send-JsonResponse $context @{ success=$true; message="Success"; id=$newProduct.id } 200
            continue
        }
        
        # PUT /api/products/:id
        if ($path -match "^/api/products/(.+)$" -and $method -eq "PUT") {
            $id = $matches[1]
            $reader = New-Object System.IO.StreamReader($context.Request.InputStream)
            $body = $reader.ReadToEnd() | ConvertFrom-Json
            
            $index = -1
            for ($i = 0; $i -lt $data.products.Count; $i++) {
                if ($data.products[$i].id -eq $id) { $index = $i; break }
            }
            
            if ($index -ge 0) {
                $data.products[$index].name = $body.name
                $data.products[$index].price = [double]$body.price
                $data.products[$index].originalPrice = if($body.originalPrice) { [double]$body.originalPrice } else { $null }
                $data.products[$index].gender = $body.gender
                $data.products[$index].subCategoryId = [int]$body.subCategoryId
                $data.products[$index].description = if($body.description) { $body.description } else { "" }
                $data.products[$index].images = if($body.images) { $body.images } else { @() }
                $data.products[$index].specs = if($body.specs) { $body.specs } else { @() }
                $data.products[$index].materials = if($body.materials) { $body.materials } else { "" }
                Save-JsonData $data
                Send-JsonResponse $context @{ success=$true; message="Updated" } 200
            } else {
                Send-JsonResponse $context @{ success=$false; message="Not found" } 404
            }
            continue
        }
        
        # DELETE /api/products/:id
        if ($path -match "^/api/products/(.+)$" -and $method -eq "DELETE") {
            $id = $matches[1]
            $data.products = @($data.products | Where-Object { $_.id -ne $id })
            Save-JsonData $data
            Send-JsonResponse $context @{ success=$true; message="Deleted" } 200
            continue
        }
        
        # GET /api/orders
        if ($path -eq "/api/orders" -and $method -eq "GET") {
            Send-JsonResponse $context @{ success=$true; data=$data.orders } 200
            continue
        }
        
        # GET /api/orders/:id
        if ($path -match "^/api/orders/(.+)$" -and $method -eq "GET") {
            $id = $matches[1]
            $order = $data.orders | Where-Object { $_.id -eq $id }
            if ($order) {
                Send-JsonResponse $context @{ success=$true; data=$order } 200
            } else {
                Send-JsonResponse $context @{ success=$false; message="Not found" } 404
            }
            continue
        }
        
        # PUT /api/orders/:id/status
        if ($path -match "^/api/orders/(.+)/status$" -and $method -eq "PUT") {
            $id = $matches[1]
            $reader = New-Object System.IO.StreamReader($context.Request.InputStream)
            $body = $reader.ReadToEnd() | ConvertFrom-Json
            
            $order = $data.orders | Where-Object { $_.id -eq $id }
            if ($order) {
                $order.status = [int]$body.status
                Save-JsonData $data
                Send-JsonResponse $context @{ success=$true; message="Status updated" } 200
            } else {
                Send-JsonResponse $context @{ success=$false; message="Not found" } 404
            }
            continue
        }
        
        # GET /api/users
        if ($path -eq "/api/users" -and $method -eq "GET") {
            Send-JsonResponse $context @{ success=$true; data=$data.users } 200
            continue
        }
        
        # GET /api/messages
        if ($path -eq "/api/messages" -and $method -eq "GET") {
            Send-JsonResponse $context @{ success=$true; data=$data.messages } 200
            continue
        }
        
        # GET /api/messages/unread
        if ($path -eq "/api/messages/unread" -and $method -eq "GET") {
            $unread = @($data.messages | Where-Object { $_.isRead -eq 0 })
            Send-JsonResponse $context @{ success=$true; data=$unread } 200
            continue
        }
        
        # POST /api/messages
        if ($path -eq "/api/messages" -and $method -eq "POST") {
            $reader = New-Object System.IO.StreamReader($context.Request.InputStream)
            $body = $reader.ReadToEnd() | ConvertFrom-Json
            
            $newMessage = @{
                id = Generate-Id "m"
                userId = if($body.userId) { $body.userId } else { "guest" }
                userName = $body.userName
                content = $body.content
                type = if($body.type) { [int]$body.type } else { 1 }
                isRead = 0
                reply = ""
                createdAt = (Get-Date).ToUniversalTime().ToString("o")
            }
            
            $data.messages = @($newMessage) + $data.messages
            Save-JsonData $data
            Send-JsonResponse $context @{ success=$true; message="Sent"; id=$newMessage.id } 200
            continue
        }
        
        # PUT /api/messages/:id/reply
        if ($path -match "^/api/messages/(.+)/reply$" -and $method -eq "PUT") {
            $id = $matches[1]
            $reader = New-Object System.IO.StreamReader($context.Request.InputStream)
            $body = $reader.ReadToEnd() | ConvertFrom-Json
            
            $message = $data.messages | Where-Object { $_.id -eq $id }
            if ($message) {
                $message.reply = $body.reply
                $message.isRead = 1
                Save-JsonData $data
                Send-JsonResponse $context @{ success=$true; message="Replied" } 200
            } else {
                Send-JsonResponse $context @{ success=$false; message="Not found" } 404
            }
            continue
        }
        
        # PUT /api/messages/:id/read
        if ($path -match "^/api/messages/(.+)/read$" -and $method -eq "PUT") {
            $id = $matches[1]
            $message = $data.messages | Where-Object { $_.id -eq $id }
            if ($message) {
                $message.isRead = 1
                Save-JsonData $data
                Send-JsonResponse $context @{ success=$true; message="Marked as read" } 200
            } else {
                Send-JsonResponse $context @{ success=$false; message="Not found" } 404
            }
            continue
        }
        
        # GET /api/stats
        if ($path -eq "/api/stats" -and $method -eq "GET") {
            $unread = @($data.messages | Where-Object { $_.isRead -eq 0 })
            $totalSales = ($data.orders | Measure-Object -Property totalPrice -Sum).Sum
            $today = (Get-Date).ToString("yyyy-MM-dd")
            $todayOrders = @($data.orders | Where-Object { $_.createdAt.StartsWith($today) }).Count
            
            Send-JsonResponse $context @{
                success = $true
                data = @{
                    productCount = @($data.products).Count
                    orderCount = @($data.orders).Count
                    userCount = @($data.users).Count
                    unreadCount = $unread.Count
                    totalSales = if($totalSales) { $totalSales } else { 0 }
                    todayOrders = $todayOrders
                }
            } 200
            continue
        }
        
        # GET /api/banners
        if ($path -eq "/api/banners" -and $method -eq "GET") {
            Send-JsonResponse $context @{ success=$true; data=$data.banners } 200
            continue
        }
        
        # 404
        $response = $context.Response
        $response.StatusCode = 404
        $response.Close()
    }
} finally {
    $listener.Stop()
    Write-Host "Server stopped"
}
