<#
  Local preview server for the built site (no dependencies).
  Usage: powershell -ExecutionPolicy Bypass -File serve.ps1 [-Port 8080]
  Then open http://localhost:8080/
#>
param([int]$Port = 8080)
$ErrorActionPreference = 'Stop'
$Root = Join-Path $PSScriptRoot 'dist'
$Types = @{ '.html' = 'text/html; charset=utf-8'; '.css' = 'text/css; charset=utf-8'; '.js' = 'application/javascript; charset=utf-8'; '.svg' = 'image/svg+xml'; '.png' = 'image/png'; '.jpg' = 'image/jpeg'; '.jpeg' = 'image/jpeg'; '.webp' = 'image/webp'; '.xml' = 'application/xml; charset=utf-8'; '.txt' = 'text/plain; charset=utf-8'; '.json' = 'application/json' }

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Serving $Root at http://localhost:$Port/  (Ctrl+C to stop)"
try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $res = $ctx.Response
    try {
      $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/') -replace '/', '\'
      $file = Join-Path $Root $rel
      if ((Test-Path $file -PathType Container)) { $file = Join-Path $file 'index.html' }
      $full = [IO.Path]::GetFullPath($file)
      $status = 200
      if (-not $full.StartsWith($Root) -or -not (Test-Path $full -PathType Leaf)) { $full = Join-Path $Root '404.html'; $status = 404 }
      $bytes = [IO.File]::ReadAllBytes($full)
      $ext = [IO.Path]::GetExtension($full).ToLower()
      $res.StatusCode = $status
      $res.ContentType = if ($Types[$ext]) { $Types[$ext] } else { 'application/octet-stream' }
      $res.Headers['Cache-Control'] = 'no-cache'
      $res.ContentLength64 = $bytes.Length
      $res.OutputStream.Write($bytes, 0, $bytes.Length)
      Write-Host "$status $($ctx.Request.Url.AbsolutePath)"
    } catch { $res.StatusCode = 500 } finally { $res.OutputStream.Close() }
  }
} finally { $listener.Stop() }
