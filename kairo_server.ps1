# KAIRO Local Server + Real Human Neural Voice Engine (Khmer / Chinese / English at 1.0x)
param(
  [int]$Port = 8080
)

$ErrorActionPreference = 'Stop'
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path

$VoiceMap = @{
  'km_sreymom'  = @{ Voice = 'km-KH-SreymomNeural';            Lang = 'km-KH' }
  'km_piseth'   = @{ Voice = 'km-KH-PisethNeural';             Lang = 'km-KH' }
  'km_sokha'    = @{ Voice = 'km-KH-PisethNeural';             Lang = 'km-KH' }
  'zh_xiaoxiao' = @{ Voice = 'zh-CN-XiaoxiaoNeural';           Lang = 'zh-CN' }
  'zh_yunxi'    = @{ Voice = 'zh-CN-YunjianNeural';            Lang = 'zh-CN' }
  'zh_yunjian'  = @{ Voice = 'zh-CN-YunjianNeural';            Lang = 'zh-CN' }
  'en_bubble'   = @{ Voice = 'en-US-AvaMultilingualNeural';    Lang = 'en-US' }
  'en_andrew'   = @{ Voice = 'en-US-AndrewMultilingualNeural'; Lang = 'en-US' }
  'en_ember'    = @{ Voice = 'en-US-BrianMultilingualNeural';  Lang = 'en-US' }
}

$TtsCache = @{}

function Get-SecMsGecToken {
  $token = '6A5AA1D4EAFF4E9FB37E23D68491D6F4'
  $unixSec = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
  $ticks = ([Math]::Floor(($unixSec + 11644473600) / 300) * 300) * 10000000
  $str = "{0:F0}{1}" -f $ticks, $token
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $bytes = $sha.ComputeHash([System.Text.Encoding]::ASCII.GetBytes($str))
    return ([System.BitConverter]::ToString($bytes) -replace '-', '').ToUpper()
  } finally {
    $sha.Dispose()
  }
}

function Invoke-EdgeTtsOnce {
  param(
    [string]$CleanText,
    [hashtable]$Info
  )
  $escText = [System.Security.SecurityElement]::Escape($CleanText)
  $secMsGec = Get-SecMsGecToken
  $token = '6A5AA1D4EAFF4E9FB37E23D68491D6F4'

  $ws = New-Object System.Net.WebSockets.ClientWebSocket
  $cts = New-Object System.Threading.CancellationTokenSource(15000)
  $ms = New-Object System.IO.MemoryStream
  try {
    $ws.Options.SetRequestHeader('Origin', 'chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold')
    $uri = [Uri]"wss://api.msedgeservices.com/tts/cognitiveservices/websocket/v1?Ocp-Apim-Subscription-Key=$token&Sec-MS-GEC=$secMsGec&Sec-MS-GEC-Version=1-143.0.3650.75"
    $ws.ConnectAsync($uri, $cts.Token).Wait()

    $ts = [DateTime]::UtcNow.ToString('r')
    $cfg = "X-Timestamp:$ts`r`nContent-Type:application/json; charset=utf-8`r`nPath:speech.config`r`n`r`n{`"context`":{`"synthesis`":{`"audio`":{`"metadataoptions`":{`"sentenceBoundaryEnabled`":`"false`",`"wordBoundaryEnabled`":`"false`"},`"outputFormat`":`"audio-24khz-96kbitrate-mono-mp3`"}}}}"
    $bCfg = [System.Text.Encoding]::UTF8.GetBytes($cfg)
    $ws.SendAsync([System.ArraySegment[byte]]::new($bCfg), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, $cts.Token).Wait()

    $reqId = [Guid]::NewGuid().ToString('N')
    $ssml = "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='$($Info.Lang)'><voice name='$($Info.Voice)'><prosody pitch='+0Hz' rate='+0%' volume='+0%'>$escText</prosody></voice></speak>"
    $ssmlMsg = "X-RequestId:$reqId`r`nContent-Type:application/ssml+xml`r`nX-Timestamp:$ts`r`nPath:ssml`r`n`r`n$ssml"
    $bSsml = [System.Text.Encoding]::UTF8.GetBytes($ssmlMsg)
    $ws.SendAsync([System.ArraySegment[byte]]::new($bSsml), [System.Net.WebSockets.WebSocketMessageType]::Text, $true, $cts.Token).Wait()

    $buf = New-Object byte[] 32768
    while ($ws.State -eq [System.Net.WebSockets.WebSocketState]::Open) {
      $seg = [System.ArraySegment[byte]]::new($buf)
      $res = $ws.ReceiveAsync($seg, $cts.Token).Result
      if ($res.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) { break }
      if ($res.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Binary -and $res.Count -gt 2) {
        $hdrLen = ([int]$buf[0] -shl 8) + [int]$buf[1]
        $dataStart = 2 + $hdrLen
        if ($res.Count -gt $dataStart) {
          $ms.Write($buf, $dataStart, $res.Count - $dataStart)
        }
      } elseif ($res.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Text) {
        $msgTxt = [System.Text.Encoding]::UTF8.GetString($buf, 0, $res.Count)
        if ($msgTxt -match 'Path:turn\.end') { break }
      }
    }
    return $ms.ToArray()
  } finally {
    $ms.Dispose()
    $cts.Dispose()
    $ws.Dispose()
  }
}

function Invoke-KairoNeuralTts {
  param(
    [string]$Text,
    [string]$VoiceId
  )

  $info = $VoiceMap[$VoiceId]
  if (-not $info) { $info = $VoiceMap['km_sreymom'] }

  $cleanText = ($Text -replace '[\x00-\x08\x0B\x0C\x0E-\x1F]', ' ').Trim()
  if ($cleanText.Length -gt 1200) { $cleanText = $cleanText.Substring(0, 1200) }
  if ([string]::IsNullOrWhiteSpace($cleanText)) { return [byte[]]@() }

  $cacheKey = "$($info.Voice)|$cleanText"
  if ($TtsCache.ContainsKey($cacheKey)) {
    return $TtsCache[$cacheKey]
  }

  for ($attempt = 1; $attempt -le 3; $attempt++) {
    try {
      $mp3 = Invoke-EdgeTtsOnce -CleanText $cleanText -Info $info
      if ($mp3 -and $mp3.Length -gt 128) {
        if ($TtsCache.Count -gt 120) { $TtsCache.Clear() }
        $TtsCache[$cacheKey] = $mp3
        return $mp3
      }
    } catch {
      if ($attempt -lt 3) { Start-Sleep -Milliseconds (180 * $attempt) }
    }
  }
  return [byte[]]@()
}

function Parse-QueryString {
  param([string]$RawQuery)
  $map = @{}
  if ([string]::IsNullOrEmpty($RawQuery)) { return $map }
  $q = $RawQuery.TrimStart('?')
  foreach ($pair in ($q -split '&')) {
    if (-not $pair) { continue }
    $kv = $pair -split '=', 2
    $k = [System.Uri]::UnescapeDataString(($kv[0] -replace '\+', ' '))
    $v = if ($kv.Count -gt 1) { [System.Uri]::UnescapeDataString(($kv[1] -replace '\+', ' ')) } else { '' }
    $map[$k] = $v
  }
  return $map
}

function Get-MimeType {
  param([string]$Path)
  switch ([System.IO.Path]::GetExtension($Path).ToLowerInvariant()) {
    '.html' { 'text/html; charset=utf-8' }
    '.js'   { 'application/javascript; charset=utf-8' }
    '.css'  { 'text/css; charset=utf-8' }
    '.json' { 'application/json; charset=utf-8' }
    '.svg'  { 'image/svg+xml' }
    '.png'  { 'image/png' }
    '.jpg'  { 'image/jpeg' }
    '.jpeg' { 'image/jpeg' }
    '.webp' { 'image/webp' }
    '.mp3'  { 'audio/mpeg' }
    default { 'application/octet-stream' }
  }
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()

Write-Host ""
Write-Host "  KAIRO Local Server Running: http://localhost:$Port/" -ForegroundColor Yellow
Write-Host "  Real Human Voices Ready (1.0x): Sreymom, Piseth, Xiaoxiao, Yunjian, Ava, Andrew" -ForegroundColor Green
Write-Host "  Press Ctrl+C or close this window to stop." -ForegroundColor Gray
Write-Host ""

try {
  while ($listener.IsListening) {
    $ctx = $null
    try {
      $ctx = $listener.GetContext()
    } catch {
      if (-not $listener.IsListening) { break }
      Start-Sleep -Milliseconds 100
      continue
    }

    $req = $ctx.Request
    $res = $ctx.Response

    $res.Headers.Add('Access-Control-Allow-Origin', '*')
    $res.Headers.Add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
    $res.Headers.Add('Access-Control-Allow-Headers', 'Content-Type')
    $res.Headers.Add('Cache-Control', 'no-cache, no-store, must-revalidate')

    try {
      if ($req.HttpMethod -eq 'OPTIONS' -or $req.Url.AbsolutePath -eq '/favicon.ico') {
        $res.StatusCode = 204
        $res.Close()
        continue
      }

      $path = $req.Url.AbsolutePath

      if ($path -eq '/api/health') {
        $payload = [System.Text.Encoding]::UTF8.GetBytes('{"ok":true,"engine":"kairo-omni-ai-v3"}')
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $payload.Length
        $res.OutputStream.Write($payload, 0, $payload.Length)
        $res.Close()
        continue
      }

      if ($path -eq '/api/calendar') {
        if (-not $script:CalCacheTime -or (([DateTime]::UtcNow - $script:CalCacheTime).TotalMinutes -ge 5) -or -not $script:CalCacheJson) {
          $calEvents = New-Object System.Collections.Generic.List[object]
          try {
            $ff = Invoke-RestMethod -Uri 'https://nfs.faireconomy.media/ff_calendar_thisweek.json' -TimeoutSec 5 -ErrorAction Stop
            $bkkTz = [TimeZoneInfo]::FindSystemTimeZoneById('SE Asia Standard Time')
            foreach ($ev in $ff) {
              if ($ev.country -eq 'USD' -and ($ev.impact -eq 'High' -or $ev.impact -eq 'Medium')) {
                $localStr = [string]$ev.date
                try {
                  $dto = [DateTimeOffset]::Parse([string]$ev.date)
                  $bkkDt = [TimeZoneInfo]::ConvertTime($dto, $bkkTz)
                  $localStr = $bkkDt.ToString('yyyy-MM-dd HH:mm') + ' GMT+7'
                } catch {}
                $calEvents.Add(@{
                  title    = [string]$ev.title
                  impact   = [string]$ev.impact
                  time     = $localStr
                  forecast = [string]$ev.forecast
                  previous = [string]$ev.previous
                })
              }
            }
          } catch {}
          $script:CalCacheJson = (@{ ok = ($calEvents.Count -gt 0); events = $calEvents } | ConvertTo-Json -Depth 4 -Compress)
          $script:CalCacheTime = [DateTime]::UtcNow
        }
        $calBytes = [System.Text.Encoding]::UTF8.GetBytes($script:CalCacheJson)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $calBytes.Length
        $res.OutputStream.Write($calBytes, 0, $calBytes.Length)
        $res.Close()
        continue
      }

      if ($path -eq '/api/image') {
        $q = Parse-QueryString $req.Url.Query
        $prompt = if ($q.ContainsKey('prompt')) { $q['prompt'].Trim() } else { '' }
        $w = if ($q.ContainsKey('w') -and ($q['w'] -match '^\d+$')) { [Math]::Max(256, [Math]::Min(1280, [int]$q['w'])) } else { 768 }
        $h = if ($q.ContainsKey('h') -and ($q['h'] -match '^\d+$')) { [Math]::Max(256, [Math]::Min(1280, [int]$q['h'])) } else { 768 }
        $seed = if ($q.ContainsKey('seed') -and ($q['seed'] -match '^\d+$')) { $q['seed'] } else { (Get-Random -Maximum 999999) }
        $imgOk = $false
        $imgBytes = [byte[]]@()
        $imgCt = 'image/jpeg'

        if ($prompt) {
          $keysFile = Join-Path $RootDir 'kairo_keys.json'
          if (Test-Path -LiteralPath $keysFile) {
            try {
              $kCfg = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
              if ($kCfg.hf_token) {
                $hfBody = [System.Text.Encoding]::UTF8.GetBytes((@{ inputs = $prompt; parameters = @{ width = $w; height = $h } } | ConvertTo-Json -Compress))
                $hfReq = [System.Net.HttpWebRequest]::Create('https://router.huggingface.co/hf-inference/models/black-forest-labs/FLUX.1-schnell')
                $hfReq.Method = 'POST'
                $hfReq.Headers.Add('Authorization', "Bearer $($kCfg.hf_token)")
                $hfReq.ContentType = 'application/json'
                $hfReq.Timeout = 28000
                $s = $hfReq.GetRequestStream(); $s.Write($hfBody, 0, $hfBody.Length); $s.Close()
                $hfResp = $hfReq.GetResponse()
                $ms = New-Object System.IO.MemoryStream
                $hfResp.GetResponseStream().CopyTo($ms)
                $arr = $ms.ToArray()
                if ($arr.Length -gt 4096) { $imgBytes = $arr; $imgCt = $hfResp.ContentType; $imgOk = $true }
                $ms.Dispose(); $hfResp.Close()
              }
            } catch {}
          }

          if (-not $imgOk) {
            try {
              $pUrl = "https://image.pollinations.ai/prompt/" + [System.Uri]::EscapeDataString($prompt) + "?width=${w}&height=${h}&nologo=true&seed=${seed}"
              $pReq = [System.Net.HttpWebRequest]::Create($pUrl)
              $pReq.Timeout = 16000
              $pResp = $pReq.GetResponse()
              $ms2 = New-Object System.IO.MemoryStream
              $pResp.GetResponseStream().CopyTo($ms2)
              $arr2 = $ms2.ToArray()
              if ($arr2.Length -gt 4096 -and ($pResp.ContentType -like 'image/*')) {
                $imgBytes = $arr2; $imgCt = $pResp.ContentType; $imgOk = $true
              }
              $ms2.Dispose(); $pResp.Close()
            } catch {}
          }
        }

        if ($imgOk) {
          $res.StatusCode = 200
          $res.ContentType = $imgCt
          $res.ContentLength64 = $imgBytes.Length
          $res.OutputStream.Write($imgBytes, 0, $imgBytes.Length)
        } else {
          $res.StatusCode = 503
          $errBytes = [System.Text.Encoding]::UTF8.GetBytes('{"error":"image_service_busy"}')
          $res.ContentType = 'application/json; charset=utf-8'
          $res.ContentLength64 = $errBytes.Length
          $res.OutputStream.Write($errBytes, 0, $errBytes.Length)
        }
        $res.Close()
        continue
      }

      if ($path -eq '/api/search') {
        $q = Parse-QueryString $req.Url.Query
        $query = if ($q.ContainsKey('q')) { $q['q'].Trim() } else { '' }
        $snippets = New-Object System.Collections.Generic.List[string]
        if ($query) {
          $cleanQ = ($query -replace '^(តើ|អ្វីទៅជា|នរណាជា|ប្រាប់ពី|what is|who is|define|explain)\s*', '' -replace '\s*(គឺជាអ្វី|ជាអ្វី|ជានរណា|ដូចម្តេច)\s*[?？។]*$', '').Trim('?', '？', '។', ' ')
          if (-not $cleanQ) { $cleanQ = $query }
          $hasAscii = ($cleanQ -match '[A-Za-z]{2,}')
          $hasKhmer = ($cleanQ -match '[\u1780-\u17FF]')
          $hasChinese = ($cleanQ -match '[\u4E00-\u9FFF]')
          $wikiLangs = if ($hasAscii) { @('en') } elseif ($hasKhmer) { @('km', 'en') } elseif ($hasChinese) { @('zh', 'en') } else { @('en') }
          $wHeaders = @{ 'User-Agent' = 'KAIRO-AI/3.0 (https://localhost)' }
          foreach ($wl in $wikiLangs) {
            try {
              $wUrl = "https://${wl}.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=" + [System.Uri]::EscapeDataString($cleanQ) + "&gsrlimit=1&prop=extracts&exintro=1&explaintext=1&format=json"
              $wRes = Invoke-RestMethod -Uri $wUrl -Headers $wHeaders -TimeoutSec 3 -ErrorAction Stop
              if ($wRes.query -and $wRes.query.pages) {
                foreach ($prop in $wRes.query.pages.PSObject.Properties) {
                  $ext = [string]$prop.Value.extract
                  if ($ext -and $ext.Trim()) {
                    $snippets.Add($ext.Trim())
                    break
                  }
                }
              }
              if ($snippets.Count -gt 0) { break }
            } catch {}
          }
        }
        $outJson = (@{ ok = ($snippets.Count -gt 0); summary = ($snippets -join "`n") } | ConvertTo-Json -Compress)
        $outBytes = [System.Text.Encoding]::UTF8.GetBytes($outJson)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $outBytes.Length
        $res.OutputStream.Write($outBytes, 0, $outBytes.Length)
        $res.Close()
        continue
      }

      if ($path -eq '/api/chat' -and $req.HttpMethod -eq 'POST' -and $req.HasEntityBody) {
        $sr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
        try {
          $rawBody = $sr.ReadToEnd()
        } finally {
          $sr.Dispose()
        }
        $aiOk = $false
        $aiBytes = [byte[]]@()
        $aiErrStatus = 502
        $aiErrBody = '{"error":"upstream_unavailable"}'

        # 0) Check private server-side keys (kairo_keys.json) or Local Ollama Engine (http://127.0.0.1:11434)
        $keysFile = Join-Path $RootDir 'kairo_keys.json'
        if (Test-Path -LiteralPath $keysFile) {
          try {
            $kCfg = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
            if ($kCfg.groq_key) {
              $gBody = ($rawBody | ConvertFrom-Json)
              $gBody.model = if ($kCfg.groq_model) { [string]$kCfg.groq_model } else { 'llama-3.3-70b-versatile' }
              $gBody.stream = $false
              $gResp = Invoke-WebRequest -Uri 'https://api.groq.com/openai/v1/chat/completions' -Method POST -Headers @{ Authorization = "Bearer $($kCfg.groq_key)" } -Body ([System.Text.Encoding]::UTF8.GetBytes(($gBody | ConvertTo-Json -Depth 6 -Compress))) -ContentType 'application/json; charset=utf-8' -TimeoutSec 14 -UseBasicParsing -ErrorAction Stop
              if ($gResp.StatusCode -eq 200 -and $gResp.Content) {
                $aiBytes = [System.Text.Encoding]::UTF8.GetBytes($gResp.Content)
                $aiOk = $true
              }
            }
          } catch {}
        }

        if (-not $aiOk) {
          try {
            $tags = Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/tags' -TimeoutSec 1 -ErrorAction Stop
            if ($tags.models -and $tags.models.Count -gt 0) {
              $oModel = if ($env:KAIRO_LOCAL_MODEL) { $env:KAIRO_LOCAL_MODEL } else { [string]$tags.models[0].name }
              $oObj = ($rawBody | ConvertFrom-Json)
              $oObj.model = $oModel
              $oObj.stream = $false
              $oResp = Invoke-WebRequest -Uri 'http://127.0.0.1:11434/v1/chat/completions' -Method POST -Body ([System.Text.Encoding]::UTF8.GetBytes(($oObj | ConvertTo-Json -Depth 6 -Compress))) -ContentType 'application/json; charset=utf-8' -TimeoutSec 45 -UseBasicParsing -ErrorAction Stop
              if ($oResp.StatusCode -eq 200 -and $oResp.Content) {
                $aiBytes = [System.Text.Encoding]::UTF8.GetBytes($oResp.Content)
                $aiOk = $true
              }
            }
          } catch {}
        }

        if (-not $aiOk) {
          for ($attempt = 1; $attempt -le 2; $attempt++) {
            try {
              $resp = Invoke-WebRequest -Uri 'https://text.pollinations.ai/openai' -Method POST -Body ([System.Text.Encoding]::UTF8.GetBytes($rawBody)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 18 -UseBasicParsing -ErrorAction Stop
              if ($resp.StatusCode -eq 200 -and $resp.Content) {
                $aiBytes = [System.Text.Encoding]::UTF8.GetBytes($resp.Content)
                $aiOk = $true
                break
              }
            } catch {
              $code = 0
              $bodyTxt = ''
              if ($_.Exception.Response) {
                $code = [int]$_.Exception.Response.StatusCode
                try {
                  $esr = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
                  $bodyTxt = $esr.ReadToEnd()
                  $esr.Dispose()
                } catch {}
              }
              if ($code -eq 402 -or $code -eq 429 -or $code -eq 503 -or $code -eq 400) {
                $aiErrStatus = $code
                if ($bodyTxt) { $aiErrBody = $bodyTxt }
                break
              }
              if ($attempt -lt 2) { Start-Sleep -Milliseconds 600 }
            }
          }
        }
        if ($aiOk) {
          $res.StatusCode = 200
          $res.ContentType = 'application/json; charset=utf-8'
          $res.ContentLength64 = $aiBytes.Length
          $res.OutputStream.Write($aiBytes, 0, $aiBytes.Length)
        } else {
          $res.StatusCode = $aiErrStatus
          $res.ContentType = 'application/json; charset=utf-8'
          $errBytes = [System.Text.Encoding]::UTF8.GetBytes($aiErrBody)
          $res.ContentLength64 = $errBytes.Length
          $res.OutputStream.Write($errBytes, 0, $errBytes.Length)
        }
        $res.Close()
        continue
      }

      if ($path -eq '/api/tts') {
        $q = Parse-QueryString $req.Url.Query
        $voiceId = if ($q.ContainsKey('voice')) { $q['voice'] } else { 'km_sreymom' }
        $text = if ($q.ContainsKey('text')) { $q['text'] } else { '' }
        if ($req.HttpMethod -eq 'POST' -and $req.HasEntityBody) {
          $sr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
          try {
            $body = $sr.ReadToEnd() | ConvertFrom-Json
            if ($body.voice) { $voiceId = [string]$body.voice }
            if ($body.text) { $text = [string]$body.text }
          } finally {
            $sr.Dispose()
          }
        }

        $mp3 = Invoke-KairoNeuralTts -Text $text -VoiceId $voiceId
        if ($mp3 -and $mp3.Length -gt 0) {
          $res.StatusCode = 200
          $res.ContentType = 'audio/mpeg'
          $res.ContentLength64 = $mp3.Length
          $res.OutputStream.Write($mp3, 0, $mp3.Length)
        } else {
          $res.StatusCode = 502
          $errBytes = [System.Text.Encoding]::UTF8.GetBytes('TTS synthesis failed')
          $res.OutputStream.Write($errBytes, 0, $errBytes.Length)
        }
        $res.Close()
        continue
      }

      $rel = if ($path -eq '/' -or $path -eq '') { 'index.html' } else { $path.TrimStart('/').Replace('/', '\') }
      $fullPath = [System.IO.Path]::GetFullPath((Join-Path $RootDir $rel))
      if (-not $fullPath.StartsWith($RootDir, [System.StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $fullPath -PathType Leaf)) {
        $res.StatusCode = 404
        $notFound = [System.Text.Encoding]::UTF8.GetBytes('Not Found')
        $res.OutputStream.Write($notFound, 0, $notFound.Length)
        $res.Close()
        continue
      }

      $fileBytes = [System.IO.File]::ReadAllBytes($fullPath)
      $res.StatusCode = 200
      $res.ContentType = Get-MimeType $fullPath
      $res.ContentLength64 = $fileBytes.Length
      $res.OutputStream.Write($fileBytes, 0, $fileBytes.Length)
      $res.Close()
    } catch {
      try {
        $res.StatusCode = 500
        $err = [System.Text.Encoding]::UTF8.GetBytes($_.Exception.Message)
        $res.OutputStream.Write($err, 0, $err.Length)
        $res.Close()
      } catch {}
    }
  }
} finally {
  $listener.Stop()
  $listener.Close()
}
