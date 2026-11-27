# Servidor HTTP local ultraleve com suporte a Range Requests (Streaming de Áudio/Vídeo)
$port = 8000
$prefix = "http://localhost:$port/"
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($prefix)

try {
    $listener.Start()
    Write-Host "==========================================================" -ForegroundColor Green
    Write-Host " RUÍDO — Servidor Local Iniciado com Sucesso!             " -ForegroundColor Cyan
    Write-Host " Acesse no seu navegador: $prefix                         " -ForegroundColor Yellow
    Write-Host " Pressione Ctrl + C para encerrar o servidor.            " -ForegroundColor Gray
    Write-Host "==========================================================" -ForegroundColor Green
    
    $baseDir = $PSScriptRoot

    # Abrir navegador automaticamente
    Start-Process $prefix

    while ($listener.IsListening) {
        try {
            $context = $listener.GetContext()
            $request = $context.Request
            $response = $context.Response

            $localPath = $request.Url.LocalPath.TrimStart('/')
            if ([string]::IsNullOrWhiteSpace($localPath) -or $localPath -eq "/") {
                $localPath = "index.html"
            }

            $filePath = Join-Path $baseDir $localPath

            if (Test-Path $filePath -PathType Leaf) {
                $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
                $contentType = switch ($ext) {
                    ".html" { "text/html; charset=utf-8" }
                    ".htm"  { "text/html; charset=utf-8" }
                    ".css"  { "text/css; charset=utf-8" }
                    ".js"   { "application/javascript; charset=utf-8" }
                    ".json" { "application/json" }
                    ".png"  { "image/png" }
                    ".jpg"  { "image/jpeg" }
                    ".jpeg" { "image/jpeg" }
                    ".svg"  { "image/svg+xml" }
                    ".mp4"  { "video/mp4" }
                    ".webm" { "video/webm" }
                    ".mp3"  { "audio/mpeg" }
                    ".wav"  { "audio/wav" }
                    ".ogg"  { "audio/ogg" }
                    Default { "application/octet-stream" }
                }

                $response.ContentType = $contentType
                $response.AddHeader("Access-Control-Allow-Origin", "*")
                $response.AddHeader("Accept-Ranges", "bytes")

                $fileInfo = New-Object System.IO.FileInfo($filePath)
                $fileLength = $fileInfo.Length

                $rangeHeader = $request.Headers["Range"]
                if ($rangeHeader -and $rangeHeader.StartsWith("bytes=")) {
                    $rangeSpec = $rangeHeader.Substring(6).Trim()
                    $rangeParts = $rangeSpec.Split('-')
                    $start = 0L
                    $end = $fileLength - 1L

                    if (![string]::IsNullOrEmpty($rangeParts[0])) {
                        $start = [long]::Parse($rangeParts[0])
                    }
                    if ($rangeParts.Length -gt 1 -and ![string]::IsNullOrEmpty($rangeParts[1])) {
                        $end = [long]::Parse($rangeParts[1])
                    }

                    if ($end -ge $fileLength) {
                        $end = $fileLength - 1L
                    }

                    $contentLength = $end - $start + 1L
                    $response.StatusCode = 206
                    $response.AddHeader("Content-Range", "bytes $start-$end/$fileLength")
                    $response.ContentLength64 = $contentLength

                    if ($request.HttpMethod -ne "HEAD") {
                        $fs = [System.IO.File]::OpenRead($filePath)
                        try {
                            $fs.Seek($start, [System.IO.SeekOrigin]::Begin) | Out-Null
                            $buffer = New-Object byte[] 65536
                            $remaining = $contentLength
                            while ($remaining -gt 0) {
                                $toRead = [Math]::Min($buffer.Length, $remaining)
                                $bytesRead = $fs.Read($buffer, 0, $toRead)
                                if ($bytesRead -le 0) { break }
                                $response.OutputStream.Write($buffer, 0, $bytesRead)
                                $remaining -= $bytesRead
                            }
                        } finally {
                            $fs.Close()
                        }
                    }
                } else {
                    $response.StatusCode = 200
                    $response.ContentLength64 = $fileLength
                    if ($request.HttpMethod -ne "HEAD") {
                        $fs = [System.IO.File]::OpenRead($filePath)
                        try {
                            $fs.CopyTo($response.OutputStream)
                        } finally {
                            $fs.Close()
                        }
                    }
                }
            } else {
                $response.StatusCode = 404
                $errBytes = [System.Text.Encoding]::UTF8.GetBytes("404 - Arquivo não encontrado")
                $response.ContentLength64 = $errBytes.Length
                $response.OutputStream.Write($errBytes, 0, $errBytes.Length)
            }
            $response.OutputStream.Close()
        } catch {
            # Erros de conexão do cliente ignorados silenciosamente
        }
    }
} finally {
    $listener.Stop()
}
