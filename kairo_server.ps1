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
  'zh_xiaoxiao' = @{ Voice = 'zh-CN-XiaoxiaoNeural';           Alt = 'zh-CN-XiaoyiNeural';  Lang = 'zh-CN' }
  'zh_yunxi'    = @{ Voice = 'zh-CN-YunjianNeural';            Lang = 'zh-CN' }
  'zh_yunjian'  = @{ Voice = 'zh-CN-YunjianNeural';            Lang = 'zh-CN' }
  'en_bubble'   = @{ Voice = 'en-US-JennyNeural';              Alt = 'en-US-AriaNeural';    Lang = 'en-US' }
  'en_andrew'   = @{ Voice = 'en-US-AndrewMultilingualNeural'; Alt = 'en-US-AndrewNeural';  Lang = 'en-US' }
  'en_ember'    = @{ Voice = 'en-US-BrianMultilingualNeural';  Alt = 'en-US-GuyNeural';     Lang = 'en-US' }
  'ja_f'        = @{ Voice = 'ja-JP-NanamiNeural';             Lang = 'ja-JP' }
  'ja_m'        = @{ Voice = 'ja-JP-KeitaNeural';              Lang = 'ja-JP' }
  'ko_f'        = @{ Voice = 'ko-KR-SunHiNeural';              Lang = 'ko-KR' }
  'ko_m'        = @{ Voice = 'ko-KR-InJoonNeural';             Lang = 'ko-KR' }
  'fr_f'        = @{ Voice = 'fr-FR-YvetteNeural';             Lang = 'fr-FR' }
  'fr_m'        = @{ Voice = 'fr-FR-YvesNeural';               Lang = 'fr-FR' }
  'de_f'        = @{ Voice = 'de-DE-TanjaNeural';              Lang = 'de-DE' }
  'de_m'        = @{ Voice = 'de-DE-ChristophNeural';          Lang = 'de-DE' }
  'es_f'        = @{ Voice = 'es-ES-ElviraNeural';             Lang = 'es-ES' }
  'es_m'        = @{ Voice = 'es-ES-AlvaroNeural';             Lang = 'es-ES' }
  'it_f'        = @{ Voice = 'it-IT-ElsaNeural';               Lang = 'it-IT' }
  'it_m'        = @{ Voice = 'it-IT-DiegoNeural';              Lang = 'it-IT' }
  'pt_f'        = @{ Voice = 'pt-BR-FranciscaNeural';          Lang = 'pt-BR' }
  'pt_m'        = @{ Voice = 'pt-BR-AntonioNeural';            Lang = 'pt-BR' }
  'nl_f'        = @{ Voice = 'nl-NL-FennaNeural';              Lang = 'nl-NL' }
  'nl_m'        = @{ Voice = 'nl-NL-MaartenNeural';            Lang = 'nl-NL' }
  'pl_f'        = @{ Voice = 'pl-PL-ZofiaNeural';              Lang = 'pl-PL' }
  'pl_m'        = @{ Voice = 'pl-PL-MarekNeural';              Lang = 'pl-PL' }
  'ru_f'        = @{ Voice = 'ru-RU-SvetlanaNeural';           Lang = 'ru-RU' }
  'ru_m'        = @{ Voice = 'ru-RU-DmitryNeural';             Lang = 'ru-RU' }
  'tr_f'        = @{ Voice = 'tr-TR-EmelNeural';               Lang = 'tr-TR' }
  'tr_m'        = @{ Voice = 'tr-TR-AhmetNeural';              Lang = 'tr-TR' }
  'ar_f'        = @{ Voice = 'ar-SA-ZariyahNeural';            Lang = 'ar-SA' }
  'ar_m'        = @{ Voice = 'ar-SA-HamedNeural';              Lang = 'ar-SA' }
  'th_f'        = @{ Voice = 'th-TH-PremwadeeNeural';          Lang = 'th-TH' }
  'th_m'        = @{ Voice = 'th-TH-NiwatNeural';              Lang = 'th-TH' }
  'vi_f'        = @{ Voice = 'vi-VN-HoaiMyNeural';             Lang = 'vi-VN' }
  'vi_m'        = @{ Voice = 'vi-VN-NamMinhNeural';            Lang = 'vi-VN' }
  'id_f'        = @{ Voice = 'id-ID-GadisNeural';              Lang = 'id-ID' }
  'id_m'        = @{ Voice = 'id-ID-ArdiNeural';               Lang = 'id-ID' }
  'hi_f'        = @{ Voice = 'hi-IN-SwaraNeural';              Lang = 'hi-IN' }
  'hi_m'        = @{ Voice = 'hi-IN-MadhurNeural';             Lang = 'hi-IN' }
  'bn_f'        = @{ Voice = 'bn-BD-NabanitaNeural';           Lang = 'bn-BD' }
  'bn_m'        = @{ Voice = 'bn-BD-PradeepNeural';            Lang = 'bn-BD' }
  'ur_f'        = @{ Voice = 'ur-IN-GulNeural';                Lang = 'ur-PK' }
  'ur_m'        = @{ Voice = 'ur-PK-AsadNeural';               Lang = 'ur-PK' }
}

$TtsCache = @{}
$SearchCache = @{}
$BrainFile = Join-Path $RootDir 'kairo_brain.json'

function Load-KairoBrain {
  $brain = [ordered]@{
    version      = 7
    updatedAt    = (Get-Date).ToString('o')
    autoDigestAt = ''
    learnCount   = 0
    notes        = @()
    facts        = @{}
    journal      = @()
    world        = @{}
  }
  if (Test-Path -LiteralPath $BrainFile) {
    try {
      $loaded = Get-Content -Raw -Encoding UTF8 $BrainFile | ConvertFrom-Json
      if ($loaded) {
        if ($loaded.learnCount) { $brain.learnCount = [int]$loaded.learnCount }
        if ($loaded.updatedAt) { $brain.updatedAt = [string]$loaded.updatedAt }
        if ($loaded.autoDigestAt) { $brain.autoDigestAt = [string]$loaded.autoDigestAt }
        if ($loaded.notes) { $brain.notes = @($loaded.notes) }
        if ($loaded.journal) { $brain.journal = @($loaded.journal) }
        if ($loaded.facts) {
          foreach ($p in $loaded.facts.PSObject.Properties) {
            $brain.facts[$p.Name] = $p.Value
          }
        }
        if ($loaded.world) {
          foreach ($p in $loaded.world.PSObject.Properties) {
            $brain.world[$p.Name] = $p.Value
          }
        }
      }
    } catch {}
  }
  return $brain
}

$script:KairoBrain = Load-KairoBrain
$script:LastAutoDigestUtc = [DateTime]::MinValue
$script:AutoDigestHandle = $null
$script:AutoDigestPs = $null
$script:AutoNoteJobs = New-Object System.Collections.Generic.List[object]

function Save-KairoBrain {
  try {
    $script:KairoBrain.updatedAt = (Get-Date).ToString('o')
    $json = ($script:KairoBrain | ConvertTo-Json -Depth 6 -Compress)
    [System.IO.File]::WriteAllText($BrainFile, $json, [System.Text.Encoding]::UTF8)
  } catch {}
}

function Extract-BrainKeywords {
  param([string]$Text)
  $set = New-Object System.Collections.Generic.HashSet[string]
  foreach ($m in ([regex]::Matches(([string]$Text).ToLowerInvariant(), '[a-z0-9]{3,}|[\u1780-\u17FF]{3,}|[\u4E00-\u9FFF\u3040-\u30FF\uAC00-\uD7AF]{2,}'))) {
    $w = $m.Value
    if ($w -notin @('the','and','for','that','with','this','from','what','how','why','who','are','was','about','explain','write')) {
      [void]$set.Add($w)
      if ($set.Count -ge 18) { break }
    }
  }
  return @($set)
}

function Learn-KairoTopic {
  param([string]$Topic, [string]$Summary, [string]$Kind = 'fact', [string[]]$Keywords = @())
  if ([string]::IsNullOrWhiteSpace($Topic) -or [string]::IsNullOrWhiteSpace($Summary)) { return }
  $tClean = $Topic.Trim()
  $sClean = $Summary.Trim()
  if ($tClean.Length -lt 2 -or $sClean.Length -lt 8) { return }
  if ($Kind -eq 'note') {
    $entry = if ($tClean -eq 'Direct') { $sClean } else { "$tClean`: $sClean" }
    $exists = $false
    foreach ($n in $script:KairoBrain.notes) {
      if (([string]$n).ToLowerInvariant() -eq $entry.ToLowerInvariant()) { $exists = $true; break }
    }
    if (-not $exists) {
      $list = New-Object System.Collections.Generic.List[string]
      foreach ($n in $script:KairoBrain.notes) { $list.Add([string]$n) }
      $list.Add($entry)
      while ($list.Count -gt 60) { $list.RemoveAt(0) }
      $script:KairoBrain.notes = @($list.ToArray())
      $script:KairoBrain.learnCount = [int]$script:KairoBrain.learnCount + 1
      Save-KairoBrain
    }
  } else {
    $k = $tClean.ToLowerInvariant()
    if ($k.Length -gt 80) { $k = $k.Substring(0, 80) }
    if ($sClean.Length -gt 2000) { $sClean = $sClean.Substring(0, 2000) + '...' }
    $mergedKw = New-Object System.Collections.Generic.HashSet[string]
    foreach ($kw in $Keywords) {
      if ($kw -and $kw.Trim().Length -ge 2) { [void]$mergedKw.Add($kw.Trim().ToLowerInvariant()) }
    }
    foreach ($ak in (Extract-BrainKeywords -Text ($tClean + ' ' + $sClean.Substring(0, [Math]::Min(320, $sClean.Length))))) {
      [void]$mergedKw.Add($ak)
    }
    $script:KairoBrain.facts[$k] = @{
      topic    = $tClean
      keywords = @($mergedKw | Select-Object -First 24)
      summary  = $sClean
      learned  = (Get-Date).ToString('yyyy-MM-dd HH:mm')
    }
    if ($script:KairoBrain.facts.Count -gt 350) {
      $firstKey = $script:KairoBrain.facts.Keys | Select-Object -First 1
      if ($firstKey) { $script:KairoBrain.facts.Remove($firstKey) }
    }
    $script:KairoBrain.learnCount = [int]$script:KairoBrain.learnCount + 1
    Save-KairoBrain
  }
}

function Get-KairoBrainRecall {
  param([string]$Query)
  $out = New-Object System.Collections.Generic.List[string]
  if ($script:KairoBrain.notes -and $script:KairoBrain.notes.Count -gt 0) {
    $recentNotes = $script:KairoBrain.notes | Select-Object -Last 6
    $out.Add("Long-Term Learned Rules & User Memory:`n- " + ($recentNotes -join "`n- "))
  }
  $ql = ([string]$Query).ToLowerInvariant()
  $isCodeReq = ($Query -match '(?i)(code|html|css|javascript|python|website|webpage|app|game|calculator|\u1780\u17BC\u178A|\u179C\u17C1\u1794\u179F\u17B6\u1799|\u1780\u1798\u17D2\u1798\u179C\u17B7\u1792\u17B8)')
  $qTokens = Extract-BrainKeywords -Text $Query
  $wantsNewsOrMarket = (-not $isCodeReq) -and ($Query -match '(?i)(news|world|today|gold|xau|buy|sell|price|fx|dollar|market|\u1796\u17D0\u178F\u17CC\u1798\u17B6\u1793|\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780|\u1798\u17B6\u179F|\u1790\u17D2\u1784\u17C3\u1793\u17C1\u17C7)')

  if (-not $isCodeReq -and $Query -and $script:KairoBrain.facts -and $script:KairoBrain.facts.Count -gt 0) {
    $scored = New-Object System.Collections.Generic.List[object]
    foreach ($kv in $script:KairoBrain.facts.GetEnumerator()) {
      $k = [string]$kv.Key
      $v = $kv.Value
      $sum = if ($v -is [hashtable] -or ($v -and $v.PSObject.Properties['summary'])) { [string]$v.summary } else { [string]$v }
      $kws = if ($v -is [hashtable] -and $v.ContainsKey('keywords')) { @($v.keywords) } elseif ($v -and $v.PSObject.Properties['keywords']) { @($v.keywords) } else { @() }
      $score = 0
      if ($k.Length -ge 3 -and ($ql.Contains($k) -or $k.Contains($ql))) { $score += 8 }
      foreach ($kw in $kws) {
        $kwStr = [string]$kw
        if ($kwStr.Length -ge 2 -and $ql.Contains($kwStr)) { $score += 4 }
      }
      $sumLow = $sum.ToLowerInvariant()
      foreach ($qt in $qTokens) {
        if ($sumLow.Contains($qt)) { $score += 2 }
      }
      if ($wantsNewsOrMarket -and $k.StartsWith('daily world digest')) { $score += 7 }
      if ($score -gt 0 -and $sum) {
        $scored.Add([PSCustomObject]@{ Key = $k; Sum = $sum; Score = $score })
      }
    }
    foreach ($hit in ($scored | Sort-Object -Property Score -Descending | Select-Object -First 4)) {
      $sTxt = $hit.Sum
      $out.Add("Brain Memory [$($hit.Key)]: $($sTxt.Substring(0, [Math]::Min(900, $sTxt.Length)))")
    }
  }
  if ($wantsNewsOrMarket -and $script:KairoBrain.journal -and $script:KairoBrain.journal.Count -gt 0) {
    $closed = @($script:KairoBrain.journal | Where-Object { $_.status -and $_.status -ne 'OPEN' } | Select-Object -Last 3)
    if ($closed.Count -gt 0) {
      $jLines = $closed | ForEach-Object { "- $($_.time): $($_.action) Entry `$$($_.entryLow)-`$$($_.entryHigh) -> $($_.status) ($($_.lesson))" }
      $out.Add("Recent XAU/USD Self-Review Lessons:`n" + ($jLines -join "`n"))
    }
  }
  return ($out -join "`n`n")
}

function Start-KairoAutoDigestJob {
  if ($script:AutoDigestHandle) { return }
  $keysFile = Join-Path $RootDir 'kairo_keys.json'
  $gemKey = ''
  $gemModels = @('gemini-flash-lite-latest', 'gemini-flash-latest')
  if (Test-Path -LiteralPath $keysFile) {
    try {
      $kc = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
      if ($kc.gemini_key) { $gemKey = [string]$kc.gemini_key }
      if ($kc.gemini_models) { $gemModels = @($kc.gemini_models) }
    } catch {}
  }
  $ps = [powershell]::Create()
  [void]$ps.AddScript({
    param($gKey, $gModels)
    $fxMap = @{}
    $headlines = New-Object System.Collections.Generic.List[string]
    $calNotes = New-Object System.Collections.Generic.List[string]
    try {
      $fx = Invoke-RestMethod -Uri 'https://open.er-api.com/v6/latest/USD' -TimeoutSec 4 -ErrorAction Stop
      if ($fx -and $fx.rates) {
        foreach ($c in @('KHR','THB','CNY','EUR','JPY','GBP')) {
          if ($fx.rates.$c) { $fxMap[$c] = [Math]::Round([double]$fx.rates.$c, 3) }
        }
      }
    } catch {}
    foreach ($rssUrl in @(
      'https://feeds.bbci.co.uk/news/world/rss.xml',
      'https://news.google.com/rss/search?q=gold+price+OR+federal+reserve+OR+world+economy+when:2d&hl=en-US&gl=US&ceid=US:en'
    )) {
      try {
        [xml]$doc = (Invoke-WebRequest -Uri $rssUrl -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop).Content
        $cnt = 0
        foreach ($n in $doc.SelectNodes('//item')) {
          $tn = $n.SelectSingleNode('title')
          if ($tn -and $tn.InnerText) {
            $headlines.Add($tn.InnerText.Trim())
            $cnt++; if ($cnt -ge 5) { break }
          }
        }
      } catch {}
    }
    try {
      $ff = Invoke-RestMethod -Uri 'https://nfs.faireconomy.media/ff_calendar_thisweek.json' -TimeoutSec 4 -ErrorAction Stop
      foreach ($ev in $ff) {
        if ($ev.country -eq 'USD' -and $ev.impact -eq 'High') {
          $calNotes.Add("$($ev.title) ($($ev.date))")
          if ($calNotes.Count -ge 4) { break }
        }
      }
    } catch {}
    $rawBrief = "FX: " + (($fxMap.GetEnumerator() | ForEach-Object { "USD/$($_.Key)=$($_.Value)" }) -join ', ') + "`nHeadlines:`n- " + ($headlines -join "`n- ") + "`nUSD Calendar: " + ($calNotes -join '; ')
    $distilled = $rawBrief
    if ($gKey -and $headlines.Count -gt 0) {
      $payload = @{
        systemInstruction = @{ parts = @(@{ text = 'Distill a crisp, factual Daily World & Market Intelligence Briefing (max 160 words) covering global breaking events, macro/Fed/Gold drivers, and FX rates. Zero fluff.' }) }
        contents = @(@{ role = 'user'; parts = @(@{ text = $rawBrief }) })
        generationConfig = @{ temperature = 0.3; maxOutputTokens = 450 }
      }
      $bytes = [System.Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Depth 6 -Compress))
      foreach ($gm in $gModels) {
        try {
          $r = Invoke-RestMethod -Uri "https://generativelanguage.googleapis.com/v1beta/models/${gm}:generateContent" -Method POST -Headers @{ 'x-goog-api-key' = $gKey } -Body $bytes -ContentType 'application/json; charset=utf-8' -TimeoutSec 18 -ErrorAction Stop
          $txt = (($r.candidates[0].content.parts | ForEach-Object { $_.text }) -join '').Trim()
          if ($txt) { $distilled = $txt; break }
        } catch {}
      }
    }
    return @{ ok = ($headlines.Count -gt 0 -or $fxMap.Count -gt 0); fx = $fxMap; headlines = $headlines; summary = $distilled }
  }).AddArgument($gemKey).AddArgument($gemModels)
  $script:AutoDigestPs = $ps
  $script:AutoDigestHandle = $ps.BeginInvoke()
  $script:LastAutoDigestUtc = [DateTime]::UtcNow
}

function Start-KairoAutoNoteJob {
  param([string]$UserText)
  if ([string]::IsNullOrWhiteSpace($UserText) -or $UserText.Length -lt 10 -or $script:AutoNoteJobs.Count -ge 3) { return }
  $keysFile = Join-Path $RootDir 'kairo_keys.json'
  if (-not (Test-Path -LiteralPath $keysFile)) { return }
  try {
    $kc = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
    if (-not $kc.gemini_key) { return }
    $ps = [powershell]::Create()
    [void]$ps.AddScript({
      param($gKey, $uTxt)
      $sys = 'Look at the user message carefully. Extract ONLY a genuinely lasting user preference, name, personal fact, risk rule, goal, or correction (for example: "Preference: prefers short answers" or "User Fact: capital is $500"). If the message is just a general question or casual greeting with zero personal preference/correction/lasting rule, reply strictly with NONE.'
      $payload = @{
        systemInstruction = @{ parts = @(@{ text = $sys }) }
        contents = @(@{ role = 'user'; parts = @(@{ text = $uTxt }) })
        generationConfig = @{ temperature = 0.1; maxOutputTokens = 80 }
      }
      $bytes = [System.Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Depth 6 -Compress))
      try {
        $r = Invoke-RestMethod -Uri 'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-lite-latest:generateContent' -Method POST -Headers @{ 'x-goog-api-key' = $gKey } -Body $bytes -ContentType 'application/json; charset=utf-8' -TimeoutSec 12 -ErrorAction Stop
        return (($r.candidates[0].content.parts | ForEach-Object { $_.text }) -join '').Trim()
      } catch { return '' }
    }).AddArgument([string]$kc.gemini_key).AddArgument($UserText)
    $h = $ps.BeginInvoke()
    $script:AutoNoteJobs.Add([PSCustomObject]@{ Ps = $ps; Handle = $h })
  } catch {}
}

function Poll-KairoAsyncWorkers {
  if ($script:AutoDigestHandle -and $script:AutoDigestHandle.IsCompleted) {
    try {
      $res = $script:AutoDigestPs.EndInvoke($script:AutoDigestHandle)
      if ($res -and $res.Count -gt 0) {
        $d = $res[0]
        if ($d -and $d.ok -and $d.summary) {
          $dayKey = (Get-Date).ToString('yyyy-MM-dd')
          $bkkNow = (Get-Date).ToString('yyyy-MM-dd HH:mm') + ' GMT+7'
          Learn-KairoTopic -Topic "Daily World Digest $dayKey" -Summary ([string]$d.summary) -Kind 'fact' -Keywords @('world','news','daily','digest','gold','xau','fed','fx','today','economy','khr','usd')
          $script:KairoBrain.autoDigestAt = $bkkNow
          if ($d.fx -or $d.headlines) {
            $script:KairoBrain.world = @{ updatedAt = $bkkNow; fx = $d.fx; headlines = $d.headlines }
          }
          Save-KairoBrain
          Write-Host "  [Auto-Learner] Updated Daily World Digest ($bkkNow)" -ForegroundColor Cyan
        }
      }
    } catch {} finally {
      try { $script:AutoDigestPs.Dispose() } catch {}
      $script:AutoDigestPs = $null
      $script:AutoDigestHandle = $null
    }
  } elseif (-not $script:AutoDigestHandle) {
    $elapsedMin = ([DateTime]::UtcNow - $script:LastAutoDigestUtc).TotalMinutes
    if ($script:LastAutoDigestUtc -eq [DateTime]::MinValue) {
      # Kick off initial world digest 12s after startup
      $script:LastAutoDigestUtc = [DateTime]::UtcNow.AddMinutes(-29.8)
    } elseif ($elapsedMin -ge 30) {
      Start-KairoAutoDigestJob
    }
  }

  for ($i = $script:AutoNoteJobs.Count - 1; $i -ge 0; $i--) {
    $job = $script:AutoNoteJobs[$i]
    if ($job.Handle.IsCompleted) {
      try {
        $out = $job.Ps.EndInvoke($job.Handle)
        if ($out -and $out.Count -gt 0) {
          $noteTxt = ([string]$out[0]).Trim()
          if ($noteTxt -and ($noteTxt -notmatch '^(?i)none\b') -and $noteTxt.Length -ge 8 -and $noteTxt.Length -le 220) {
            Learn-KairoTopic -Topic 'Auto-Learned' -Summary $noteTxt -Kind 'note'
            Write-Host "  [Auto-Memory] Saved note: $noteTxt" -ForegroundColor DarkCyan
          }
        }
      } catch {} finally {
        try { $job.Ps.Dispose() } catch {}
        $script:AutoNoteJobs.RemoveAt($i)
      }
    }
  }
}

function Invoke-GeminiTeacherPrompt {
  param([string]$SystemText, [string]$UserText)
  $keysFile = Join-Path $RootDir 'kairo_keys.json'
  if (-not (Test-Path -LiteralPath $keysFile)) { return '' }
  try {
    $kCfg = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
    if (-not $kCfg.gemini_key) { return '' }
    $payload = @{
      systemInstruction = @{ parts = @(@{ text = $SystemText }) }
      contents          = @(@{ role = 'user'; parts = @(@{ text = $UserText }) })
      generationConfig  = @{ temperature = 0.4; maxOutputTokens = 1200 }
    }
    $bytes = [System.Text.Encoding]::UTF8.GetBytes(($payload | ConvertTo-Json -Depth 6 -Compress))
    $models = if ($kCfg.gemini_models) { @($kCfg.gemini_models) } else { @('gemini-flash-lite-latest', 'gemini-flash-latest', 'gemma-4-31b-it') }
    foreach ($gm in $models) {
      try {
        $resp = Invoke-RestMethod -Uri "https://generativelanguage.googleapis.com/v1beta/models/${gm}:generateContent" -Method POST -Headers @{ 'x-goog-api-key' = [string]$kCfg.gemini_key } -Body $bytes -ContentType 'application/json; charset=utf-8' -TimeoutSec 22 -ErrorAction Stop
        if ($resp.candidates -and $resp.candidates.Count -gt 0 -and $resp.candidates[0].content.parts) {
          $txt = (($resp.candidates[0].content.parts | ForEach-Object { $_.text }) -join '').Trim()
          if ($txt) { return $txt }
        }
      } catch {}
    }
  } catch {}
  return ''
}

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
    $tryInfo = if ($attempt -ge 2 -and $info.Alt) { @{ Voice = $info.Alt; Lang = $info.Lang } } else { $info }
    try {
      $mp3 = Invoke-EdgeTtsOnce -CleanText $cleanText -Info $tryInfo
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

$ctxTask = $null
try {
  while ($listener.IsListening) {
    $ctx = $null
    try {
      if (-not $ctxTask) { $ctxTask = $listener.GetContextAsync() }
      if (-not $ctxTask.Wait(800)) {
        Poll-KairoAsyncWorkers
        continue
      }
      $ctx = $ctxTask.GetAwaiter().GetResult()
      $ctxTask = $null
      Poll-KairoAsyncWorkers
    } catch {
      $ctxTask = $null
      if (-not $listener.IsListening) { break }
      Start-Sleep -Milliseconds 100
      continue
    }

    $req = $ctx.Request
    $res = $ctx.Response

    $res.Headers.Add('Access-Control-Allow-Origin', '*')
    $res.Headers.Add('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS')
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
        $keysFile = Join-Path $RootDir 'kairo_keys.json'
        $hasGemini = $false
        if (Test-Path -LiteralPath $keysFile) {
          try {
            $kc = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
            if ($kc.gemini_key) { $hasGemini = $true }
          } catch {}
        }
        $hp = (@{
          ok           = $true
          engine       = 'kairo-omni-ai-v7'
          gemini       = $hasGemini
          selfLearning = $true
          autoLearner  = $true
          autoDigestAt = $script:KairoBrain.autoDigestAt
          brainFacts   = $script:KairoBrain.facts.Count
          brainNotes   = $script:KairoBrain.notes.Count
          journalCount = $script:KairoBrain.journal.Count
          learnCount   = $script:KairoBrain.learnCount
        } | ConvertTo-Json -Compress)
        $payload = [System.Text.Encoding]::UTF8.GetBytes($hp)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $payload.Length
        $res.OutputStream.Write($payload, 0, $payload.Length)
        $res.Close()
        continue
      }

      if ($path -eq '/api/learn') {
        if ($req.HttpMethod -eq 'POST' -and $req.HasEntityBody) {
          $lsr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
          try { $lBody = $lsr.ReadToEnd() | ConvertFrom-Json } finally { $lsr.Dispose() }
          $act = if ($lBody.action) { [string]$lBody.action } else { '' }
          if ($act -eq 'world_digest') {
            $script:LastAutoDigestUtc = [DateTime]::UtcNow.AddMinutes(-31)
            Start-KairoAutoDigestJob
          } elseif ($act -eq 'delete_note' -and $null -ne $lBody.idx) {
            $idx = [int]$lBody.idx
            $arr = @($script:KairoBrain.notes)
            if ($idx -ge 0 -and $idx -lt $arr.Count) {
              $nl = New-Object System.Collections.Generic.List[string]
              for ($ni = 0; $ni -lt $arr.Count; $ni++) { if ($ni -ne $idx) { $nl.Add([string]$arr[$ni]) } }
              $script:KairoBrain.notes = @($nl.ToArray())
              Save-KairoBrain
            }
          } elseif ($lBody.mode -eq 'auto' -and $lBody.userText) {
            Start-KairoAutoNoteJob -UserText ([string]$lBody.userText)
          } else {
            $topic = if ($lBody.topic) { [string]$lBody.topic } else { 'Direct' }
            $summary = if ($lBody.summary) { [string]$lBody.summary } else { '' }
            $kind = if ($lBody.kind) { [string]$lBody.kind } else { 'note' }
            if ($summary) { Learn-KairoTopic -Topic $topic -Summary $summary -Kind $kind -Keywords $(if ($lBody.keywords) { @($lBody.keywords) } else { @() }) }
          }
        }
        $factItems = New-Object System.Collections.Generic.List[object]
        foreach ($kv in $script:KairoBrain.facts.GetEnumerator()) {
          $fv = $kv.Value
          $fSum = if ($fv -is [hashtable] -or ($fv -and $fv.PSObject.Properties['summary'])) { [string]$fv.summary } else { [string]$fv }
          $fTopic = if ($fv -is [hashtable] -or ($fv -and $fv.PSObject.Properties['topic'])) { [string]$fv.topic } else { [string]$kv.Key }
          $fDate = if ($fv -is [hashtable] -or ($fv -and $fv.PSObject.Properties['learned'])) { [string]$fv.learned } else { '' }
          $factItems.Add(@{ topic = $fTopic; learned = $fDate; preview = $fSum.Substring(0, [Math]::Min(140, $fSum.Length)) })
        }
        $lOut = (@{
          ok           = $true
          learnCount   = $script:KairoBrain.learnCount
          facts        = $script:KairoBrain.facts.Count
          notes        = $script:KairoBrain.notes
          factsList    = ($factItems | Select-Object -Last 20)
          journalCount = $script:KairoBrain.journal.Count
          autoDigestAt = $script:KairoBrain.autoDigestAt
          updatedAt    = $script:KairoBrain.updatedAt
        } | ConvertTo-Json -Depth 5 -Compress)
        $lBytes = [System.Text.Encoding]::UTF8.GetBytes($lOut)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $lBytes.Length
        $res.OutputStream.Write($lBytes, 0, $lBytes.Length)
        $res.Close()
        continue
      }

      if ($path -eq '/api/journal') {
        if ($req.HttpMethod -eq 'POST' -and $req.HasEntityBody) {
          $jsr = New-Object System.IO.StreamReader($req.InputStream, [System.Text.Encoding]::UTF8)
          try { $jBody = $jsr.ReadToEnd() | ConvertFrom-Json } finally { $jsr.Dispose() }
          $spot = if ($jBody.spot) { [double]$jBody.spot } else { 0 }
          $jList = New-Object System.Collections.Generic.List[object]
          foreach ($item in $script:KairoBrain.journal) { $jList.Add($item) }

          # Evaluate past OPEN signals against live Spot price
          if ($spot -gt 1000) {
            foreach ($entry in $jList) {
              if ($entry.status -eq 'OPEN') {
                $isBuy = ($entry.action -eq 'BUY')
                $tp1 = [double]$entry.tp1; $sl = [double]$entry.sl
                if (($isBuy -and $spot -ge $tp1) -or (-not $isBuy -and $spot -le $tp1)) {
                  $entry.status = 'WIN'
                  $entry.lesson = "$($entry.action) hit TP1 `$$tp1 at Spot `$$spot (Conf $($entry.conf)%)"
                  Learn-KairoTopic -Topic 'Trading Lesson' -Summary $entry.lesson -Kind 'note'
                } elseif (($isBuy -and $spot -le $sl) -or (-not $isBuy -and $spot -ge $sl)) {
                  $entry.status = 'LOSS'
                  $entry.lesson = "$($entry.action) hit SL `$$sl at Spot `$$spot (watch volatility)"
                  Learn-KairoTopic -Topic 'Trading Lesson' -Summary $entry.lesson -Kind 'note'
                }
              }
            }
          }

          if ($jBody.signal -and $jBody.signal.action) {
            $sig = $jBody.signal
            $lastOpen = $jList | Select-Object -Last 1
            $sameRecent = ($lastOpen -and $lastOpen.status -eq 'OPEN' -and $lastOpen.action -eq [string]$sig.action -and [Math]::Abs([double]$lastOpen.entryLow - [double]$sig.entryLow) -lt 2.0)
            if (-not $sameRecent) {
              $jList.Add(@{
                time      = (Get-Date).ToString('yyyy-MM-dd HH:mm')
                action    = [string]$sig.action
                entryLow  = [double]$sig.entryLow
                entryHigh = [double]$sig.entryHigh
                sl        = [double]$sig.sl
                tp1       = [double]$sig.tp1
                conf      = [int]$sig.confidence
                status    = 'OPEN'
                lesson    = ''
              })
              while ($jList.Count -gt 30) { $jList.RemoveAt(0) }
            }
          }
          $script:KairoBrain.journal = @($jList.ToArray())
          Save-KairoBrain
        }
        $jOut = (@{ ok = $true; journal = $script:KairoBrain.journal } | ConvertTo-Json -Depth 5 -Compress)
        $jBytes = [System.Text.Encoding]::UTF8.GetBytes($jOut)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $jBytes.Length
        $res.OutputStream.Write($jBytes, 0, $jBytes.Length)
        $res.Close()
        continue
      }

      if ($path -eq '/api/train') {
        $curriculum = @(
          @{ topic='XAU/USD Gold & Macro Mastery'; keywords=([regex]::Unescape('gold,xau,xauusd,smc,fvg,order block,liquidity,dxy,cpi,nfp,fed,fomc,\u1798\u17B6\u179F,\u1791\u17B7\u1789,\u179B\u1780\u17CB,\u1791\u17B8\u1795\u17D2\u179F\u17B6\u179A,\u179F\u17D2\u1790\u17B6\u1794\u17D0\u1793,\u9EC4\u91D1') -split ','); prompt='Distill the complete expert framework for XAU/USD trading: Fed rates, DXY, Real Yields, CPI/NFP volatility, Liquidity Sweeps, Order Blocks, FVG, session timing (Asia/London/NY), and strict 1-2% Lot/SL risk sizing. Be concise, dense, and factual.' },
          @{ topic='Cambodia Literature & Heritage'; keywords=([regex]::Unescape('cambodia,khmer,angkor,kolab pailin,pailin,nhok them,sophat,phka srapoun,\u17A2\u1784\u17D2\u1782\u179A,\u1781\u17D2\u1798\u17C2\u179A,\u1780\u1798\u17D2\u1796\u17BB\u1787\u17B6,\u1780\u17BB\u179B\u17B6\u1794\u1794\u17C9\u17C3\u179B\u17B7\u1793,\u1789\u17C9\u17BB\u1780 \u1790\u17C2\u1798,\u179F\u17BC\u1795\u17B6\u178F,\u1795\u17D2\u1780\u17B6\u179F\u17D2\u179A\u1796\u17C4\u1793,\u17A2\u1780\u17D2\u179F\u179A\u179F\u17B7\u179B\u17D2\u1794\u17CD') -split ','); prompt='Distill verified key facts of Cambodian history and literature: Angkor Empire & Angkor Wat (Suryavarman II, Jayavarman VII), classic Khmer novels (Kolab Pailin by Nhok Them -- characters Chau Chit & Khuon Neary, Phka Srapoun by Nou Hach, Sophat by Rim Kin) with accurate themes and dates.' },
          @{ topic='World History & Civilizations'; keywords=([regex]::Unescape('history,world,war,civilization,ancient,renaissance,industrial,empire,\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7\u179F\u17B6\u179F\u17D2\u178F\u17D2\u179A,\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780,\u179F\u1784\u17D2\u1782\u17D2\u179A\u17B6\u1798,\u17A2\u179A\u17B7\u1799\u1792\u1798\u17CC,\u5386\u53F2,\u4E16\u754C') -split ','); prompt='Distill key milestones of world history from Mesopotamia/Egypt/Greece/Rome, Silk Road, Renaissance, Industrial Revolution, WWI & WWII, Cold War, to the modern digital globalization era with verified dates and impacts.' },
          @{ topic='Modern Science, Physics & Space'; keywords=([regex]::Unescape('science,physics,quantum,relativity,dna,evolution,biology,chemistry,space,universe,planet,black hole,\u179C\u17B7\u1791\u17D2\u1799\u17B6\u179F\u17B6\u179F\u17D2\u178F\u17D2\u179A,\u179A\u17BC\u1794\u179C\u17B7\u1791\u17D2\u1799\u17B6,\u178F\u17B6\u179A\u17B6\u179F\u17B6\u179F\u17D2\u178F\u17D2\u179A,\u1797\u1796,\u1787\u17B8\u179C\u179C\u17B7\u1791\u17D2\u1799\u17B6,\u1782\u17B8\u1798\u17B8,\u79D1\u5B66,\u7269\u7406') -split ','); prompt='Distill core laws of science: Newton mechanics, Thermodynamics, Electromagnetism, Einstein Relativity, Quantum mechanics principles, Periodic Table, DNA/genetics, climate science, Solar System, and black holes/cosmology.' },
          @{ topic='Software Engineering & AI Systems'; keywords=([regex]::Unescape('code,programming,python,javascript,html,css,sql,api,ai,llm,algorithm,database,security,\u1780\u17BC\u178A,\u1780\u1798\u17D2\u1798\u179C\u17B7\u1792\u17B8,\u1794\u1785\u17D2\u1785\u17C1\u1780\u179C\u17B7\u1791\u17D2\u1799\u17B6,\u179F\u179A\u179F\u17C1\u179A\u1780\u17BC\u178A,\u7F16\u7A0B,\u4EE3\u7801') -split ','); prompt='Distill best practices for modern software & AI engineering: algorithms/Big-O, Python/JS/TS, REST/WebSocket APIs, SQL vs NoSQL, cybersecurity (OWASP, auth, secrets), and LLM RAG/Agentic reasoning architecture.' },
          @{ topic='Global Economics, Business & Finance'; keywords=([regex]::Unescape('economics,inflation,gdp,central bank,interest rate,stock,crypto,bitcoin,business,finance,currency,fx,\u179F\u17C1\u178A\u17D2\u178B\u1780\u17B7\u1785\u17D2\u1785,\u17A2\u178F\u17B7\u1795\u179A\u178E\u17B6,\u1792\u1793\u17B6\u1782\u17B6\u179A,\u17A0\u17B7\u179A\u1789\u17D2\u1789\u179C\u178F\u17D2\u1790\u17BB,\u17A2\u17B6\u1787\u17B8\u179C\u1780\u1798\u17D2\u1798,\u7ECF\u6D4E') -split ','); prompt='Distill core principles of macroeconomics & finance: supply/demand, GDP, inflation vs deflation, central bank monetary policy, yield curves, diversification, compound interest, entrepreneurship, and financial risk management.' },
          @{ topic='Mathematics, Logic & Problem Solving'; keywords=([regex]::Unescape('math,algebra,calculus,geometry,probability,statistics,logic,percent,formula,\u1782\u178E\u17B7\u178F,\u179A\u17BC\u1794\u1798\u1793\u17D2\u178F,\u1797\u17B6\u1782\u179A\u1799,\u1794\u17D2\u179A\u17BC\u1794\u17B6\u1794,\u178F\u1780\u17D2\u1780\u179C\u17B7\u1791\u17D2\u1799\u17B6,\u6570\u5B66') -split ','); prompt='Distill essential math & analytical reasoning tools: arithmetic, percentages, algebra, geometry, calculus concepts (derivatives/integrals), probability, statistics, Bayes reasoning, and step-by-step problem verification.' },
          @{ topic='Human Psychology, Health & Empathy'; keywords=([regex]::Unescape('health,mental,stress,anxiety,sad,depressed,sleep,nutrition,communication,philosophy,\u179C\u17B7\u1794\u178F\u17D2\u178F\u17B7,\u1795\u17D2\u179B\u17BC\u179C\u1785\u17B7\u178F\u17D2\u178F,\u179F\u17D2\u178F\u17D2\u179A\u17C1\u179F,\u1796\u17B7\u1794\u17B6\u1780\u1785\u17B7\u178F\u17D2\u178F,\u1780\u17BE\u178F\u1791\u17BB\u1780\u17D2\u1781,\u179F\u17BB\u1781\u1797\u17B6\u1796,\u1780\u17B6\u179A\u179F\u17B7\u1780\u17D2\u179F\u17B6,\u5FC3\u7406,\u5065\u5EB7') -split ','); prompt='Distill evidence-based guidance on mental health, emotional resilience, stress recovery, empathy/active listening, crisis compassion, sleep/nutrition science, and critical thinking/philosophy.' }
        )
        $trained = New-Object System.Collections.Generic.List[string]
        foreach ($mod in $curriculum) {
          $ans = Invoke-GeminiTeacherPrompt -SystemText 'You are Google Gemini Teacher Mode. Distill crystal-clear, verified, ultra-dense reference knowledge for KAIRO AI Memory Vault. Zero fluff.' -UserText $mod.prompt
          if ($ans) {
            Learn-KairoTopic -Topic $mod.topic -Summary $ans -Kind 'fact' -Keywords $mod.keywords
            $trained.Add($mod.topic)
          }
          Start-Sleep -Milliseconds 350
        }
        Learn-KairoTopic -Topic 'KAIRO Core Principles' -Summary 'Truth > Evidence > Verification; answer fluently in Khmer, English, or Chinese; cite live XAU/USD desk data & world feeds; write clean well-structured essays & code.' -Kind 'note'
        $tOut = (@{ ok = ($trained.Count -gt 0); trained = $trained; facts = $script:KairoBrain.facts.Count; notes = $script:KairoBrain.notes.Count; learnCount = $script:KairoBrain.learnCount } | ConvertTo-Json -Depth 4 -Compress)
        $tBytes = [System.Text.Encoding]::UTF8.GetBytes($tOut)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $tBytes.Length
        $res.OutputStream.Write($tBytes, 0, $tBytes.Length)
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

      if ($path -eq '/api/world') {
        if (-not $script:WorldCacheTime -or (([DateTime]::UtcNow - $script:WorldCacheTime).TotalMinutes -ge 2) -or -not $script:WorldCacheJson) {
          $fxMap = @{}
          $headlines = New-Object System.Collections.Generic.List[string]
          try {
            $fx = Invoke-RestMethod -Uri 'https://open.er-api.com/v6/latest/USD' -TimeoutSec 3 -ErrorAction Stop
            if ($fx -and $fx.rates) {
              foreach ($c in @('KHR','THB','CNY','EUR','JPY','GBP','VND','AUD','SGD')) {
                if ($fx.rates.$c) { $fxMap[$c] = [Math]::Round([double]$fx.rates.$c, 4) }
              }
            }
          } catch {}
          foreach ($rssUrl in @(
            'https://feeds.bbci.co.uk/news/world/rss.xml',
            'https://news.google.com/rss/search?q=world+economy+OR+gold+price+when:2d&hl=en-US&gl=US&ceid=US:en'
          )) {
            try {
              $xmlStr = (Invoke-WebRequest -Uri $rssUrl -TimeoutSec 4 -UseBasicParsing -ErrorAction Stop).Content
              [xml]$doc = $xmlStr
              $nodes = $doc.SelectNodes('//item')
              $count = 0
              foreach ($n in $nodes) {
                $tNode = $n.SelectSingleNode('title')
                if ($tNode -and $tNode.InnerText) {
                  $ttl = $tNode.InnerText.Trim()
                  if ($ttl -and -not $headlines.Contains($ttl)) {
                    $headlines.Add($ttl)
                    $count++
                    if ($count -ge 4) { break }
                  }
                }
              }
            } catch {}
          }
          $bkkNow = [TimeZoneInfo]::ConvertTime([DateTimeOffset]::UtcNow, [TimeZoneInfo]::FindSystemTimeZoneById('SE Asia Standard Time')).ToString('yyyy-MM-dd HH:mm') + ' GMT+7'
          $script:WorldCacheJson = (@{
            ok        = ($fxMap.Count -gt 0 -or $headlines.Count -gt 0)
            updatedAt = $bkkNow
            fx        = $fxMap
            headlines = $headlines
          } | ConvertTo-Json -Depth 4 -Compress)
          $script:WorldCacheTime = [DateTime]::UtcNow
          if ($fxMap.Count -gt 0 -or $headlines.Count -gt 0) {
            $script:KairoBrain.world = @{ updatedAt = $bkkNow; fx = $fxMap; headlines = $headlines }
            Save-KairoBrain
          }
        }
        $wBytes = [System.Text.Encoding]::UTF8.GetBytes($script:WorldCacheJson)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.ContentLength64 = $wBytes.Length
        $res.OutputStream.Write($wBytes, 0, $wBytes.Length)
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
        $resolvedTopic = $query

        if ($query) {
          $ckey = $query.ToLowerInvariant()
          if ($SearchCache.ContainsKey($ckey)) {
            $cachedBytes = [System.Text.Encoding]::UTF8.GetBytes($SearchCache[$ckey])
            $res.ContentType = 'application/json; charset=utf-8'
            $res.ContentLength64 = $cachedBytes.Length
            $res.OutputStream.Write($cachedBytes, 0, $cachedBytes.Length)
            $res.Close()
            continue
          }

          # Strip conversational request wrappers across Khmer, English, and Chinese to isolate the core subject
          $cleanQ = $query
          $cleanQ = $cleanQ -replace '(?i)^(please\s+|can you\s+|could you\s+|help me\s+)?(write an essay (about|on)|write about|explain in detail|explain|summarize|tell me about|what do you know about|what is|who is|who was|history of|biography of|define|describe)\s+', ''
          $cleanQ = $cleanQ -replace '^(\u179F\u17BC\u1798\u17A2\u17D2\u1793\u1780|\u179F\u17BC\u1798\u1787\u17BD\u1799|\u179F\u17BC\u1798|\u1787\u17BD\u1799|\u178F\u17BE\u17A2\u17D2\u1793\u1780\u17A2\u17B6\u1785)?\s*(\u179F\u179A\u179F\u17C1\u179A|\u179A\u17C0\u1794\u179A\u17B6\u1794\u17CB|\u1796\u1793\u17D2\u1799\u179B\u17CB|\u1794\u17D2\u179A\u17B6\u1794\u17CB|\u1794\u1780\u179F\u17D2\u179A\u17B6\u1799|\u179F\u1784\u17D2\u1781\u17C1\u1794)\s*', ''
          $cleanQ = $cleanQ -replace '^(\u179F\u17C6\u178E\u17C1\u179A\u1794\u17C2\u1794\u1796\u1793\u17D2\u1799\u179B\u17CB|\u179F\u17C6\u178E\u17C1\u179A\u17A2\u178F\u17D2\u1790\u17B6\u1792\u17B7\u1794\u17D2\u1794\u17B6\u1799|\u179F\u17C6\u178E\u17C1\u179A|\u17A2\u178F\u17D2\u1790\u1794\u1791|\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7\u179F\u1784\u17D2\u1781\u17C1\u1794|\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7|\u1787\u17B8\u179C\u1794\u17D2\u179A\u179C\u178F\u17D2\u178F\u17B7|\u17A2\u17C6\u1796\u17B8|\u1796\u17B8)\s*', ''
          $cleanQ = $cleanQ -replace '^(\u178F\u17BE|\u17A2\u17D2\u179C\u17B8\u1791\u17C5\u1787\u17B6|\u1793\u179A\u178E\u17B6\u1787\u17B6|\u1794\u17D2\u179A\u17B6\u1794\u17CB\u1796\u17B8)\s*', ''
          $cleanQ = $cleanQ -replace '^(\u8BF7\u5E2E\u6211|\u8BF7\u4F60|\u8BF7|\u5E2E\u6211)?(\u5199\u4E00\u7BC7\u5173\u4E8E|\u5199\u4E00\u4E0B|\u8BE6\u7EC6\u89E3\u91CA|\u89E3\u91CA\u4E00\u4E0B|\u4ECB\u7ECD\u4E00\u4E0B|\u4EC0\u4E48\u662F|\u8C01\u662F|\u5173\u4E8E)\s*', ''
          $cleanQ = $cleanQ -replace '\s*(\u178A\u17C4\u1799\u1795\u17D2\u17A2\u17C2\u1780\u179B\u17BE\u1780\u17B6\u179A\u1796\u17B7\u178F|\u17B1\u17D2\u1799\u1794\u17B6\u1793\u1785\u17D2\u1794\u17B6\u179F\u17CB|\u17B1\u17D2\u1799\u1794\u17B6\u1793\u179B\u1798\u17D2\u17A2\u17B7\u178F|\u1782\u17BA\u1787\u17B6\u17A2\u17D2\u179C\u17B8|\u1787\u17B6\u17A2\u17D2\u179C\u17B8|\u1787\u17B6\u1793\u179A\u178E\u17B6|\u178A\u17BC\u1785\u1798\u17D2\u178F\u17C1\u1785|\u1798\u17B6\u1793\u1793\u17D0\u1799\u178A\u17BC\u1785\u1798\u17D2\u178F\u17C1\u1785|\u7684\u4F5C\u6587|\u662F\u4EC0\u4E48|\u662F\u8C01)\s*[?\uFF1F\u17D4.\s]*$', ''
          $trimChars = [char[]]@('?', [char]0xFF1F, [char]0x17D4, '.', ' ', '"', "'", [char]0x00AB, [char]0x00BB)
          $cleanQ = $cleanQ.Trim($trimChars)
          if (-not $cleanQ) { $cleanQ = $query }
          $resolvedTopic = $cleanQ

          $variants = New-Object System.Collections.Generic.List[string]
          $variants.Add($cleanQ)
          if ($cleanQ -match '^\u179A\u17BF\u1784\s*(.+)$' -and $Matches[1].Trim().Length -ge 3) {
            $variants.Add($Matches[1].Trim())
          }

          $reqLang = if ($q.ContainsKey('lang') -and $q['lang'] -match '^[a-z]{2}$') { $q['lang'] } else { '' }
          $hasAscii = ($cleanQ -match '^[A-Za-z0-9\s\.\,\-\:\/]+$')
          $hasKhmer = ($cleanQ -match '[\u1780-\u17FF]')
          $hasChinese = ($cleanQ -match '[\u4E00-\u9FFF]')
          $hasJa = ($cleanQ -match '[\u3040-\u30FF]')
          $hasKo = ($cleanQ -match '[\uAC00-\uD7AF]')
          $wikiLangs = if ($hasJa) { @('ja', 'en') } elseif ($hasKo) { @('ko', 'en') } elseif ($hasKhmer) { @('km', 'en') } elseif ($hasChinese) { @('zh', 'en') } elseif ($reqLang -and $reqLang -ne 'en' -and -not $hasAscii) { @($reqLang, 'en') } else { @('en') }
          $wHeaders = @{ 'User-Agent' = 'KAIRO-AI/7.0 (https://localhost)' }
          $enBridgeTitles = New-Object System.Collections.Generic.List[string]

          foreach ($vQuery in $variants) {
            foreach ($wl in $wikiLangs) {
              try {
                $wUrl = "https://${wl}.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=" + [System.Uri]::EscapeDataString($vQuery) + "&gsrlimit=2&prop=extracts|langlinks&exchars=1800&explaintext=1&lllang=en&format=json"
                $wRes = Invoke-RestMethod -Uri $wUrl -Headers $wHeaders -TimeoutSec 3 -ErrorAction Stop
                if ($wRes.query -and $wRes.query.pages) {
                  foreach ($prop in $wRes.query.pages.PSObject.Properties) {
                    $pg = $prop.Value
                    $ext = [string]$pg.extract
                    if ($ext -and $ext.Trim().Length -gt 40) {
                      $t = [string]$pg.title
                      $trimExt = $ext.Trim()
                      if ($trimExt.Length -gt 1200) { $trimExt = $trimExt.Substring(0, 1200) + '...' }
                      $snippets.Add("[${wl}.wiki: $t] $trimExt")
                    }
                    if ($wl -ne 'en' -and $pg.langlinks) {
                      foreach ($ll in $pg.langlinks) {
                        $enT = [string]$ll.'*'
                        if ($enT -and -not $enBridgeTitles.Contains($enT)) { $enBridgeTitles.Add($enT) }
                      }
                    }
                  }
                }
                if ($snippets.Count -ge 2 -or $enBridgeTitles.Count -gt 0) { break }
              } catch {}
            }
            if ($snippets.Count -ge 2 -or $enBridgeTitles.Count -gt 0) { break }
          }

          # AI Query Planner: if local search missed, ask Gemini to rewrite topic into 2 crisp English Wikipedia/Search queries
          if ($snippets.Count -eq 0 -and $enBridgeTitles.Count -eq 0 -and $cleanQ.Length -ge 4) {
            $aiPlan = Invoke-GeminiTeacherPrompt -SystemText 'Convert the user question/topic into 1-2 short canonical English Wikipedia article titles or search queries separated by |. Output ONLY the keywords.' -UserText $query
            if ($aiPlan) {
              foreach ($subQ in ($aiPlan -split '\|' | Select-Object -First 2)) {
                $sq = $subQ.Trim()
                if ($sq.Length -ge 2) {
                  try {
                    $pUrl = "https://en.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=" + [System.Uri]::EscapeDataString($sq) + "&gsrlimit=1&prop=extracts&exchars=1600&explaintext=1&format=json"
                    $pRes = Invoke-RestMethod -Uri $pUrl -Headers $wHeaders -TimeoutSec 3 -ErrorAction Stop
                    if ($pRes.query -and $pRes.query.pages) {
                      foreach ($prop in $pRes.query.pages.PSObject.Properties) {
                        $pg = $prop.Value
                        $ext = [string]$pg.extract
                        if ($ext -and $ext.Trim().Length -gt 40) {
                          $trimExt = $ext.Trim()
                          if ($trimExt.Length -gt 1200) { $trimExt = $trimExt.Substring(0, 1200) + '...' }
                          $snippets.Add("[en.wiki: $($pg.title)] $trimExt")
                        }
                      }
                    }
                  } catch {}
                }
              }
            }
          }

          # Bridge localized Wikipedia subjects into full peer-reviewed English Wikipedia knowledge
          if ($enBridgeTitles.Count -gt 0) {
            try {
              $joinedTitles = ($enBridgeTitles | Select-Object -First 2 | ForEach-Object { [System.Uri]::EscapeDataString($_) }) -join '|'
              $enBridgeUrl = "https://en.wikipedia.org/w/api.php?action=query&titles=$joinedTitles&prop=extracts&exchars=1600&explaintext=1&format=json"
              $enRes = Invoke-RestMethod -Uri $enBridgeUrl -Headers $wHeaders -TimeoutSec 3 -ErrorAction Stop
              if ($enRes.query -and $enRes.query.pages) {
                foreach ($prop in $enRes.query.pages.PSObject.Properties) {
                  $pg = $prop.Value
                  $ext = [string]$pg.extract
                  if ($ext -and $ext.Trim().Length -gt 40) {
                    $trimExt = $ext.Trim()
                    if ($trimExt.Length -gt 1400) { $trimExt = $trimExt.Substring(0, 1400) + '...' }
                    $snippets.Add("[en.wiki: $($pg.title)] $trimExt")
                  }
                }
              }
            } catch {}
          }

          # Live Google News RSS headlines when query involves current world news, markets, prices, or empty wiki hits
          $wantsNews = ($query -match '(?i)(news|today|latest|current|price|world|global|president|war|economy|rate|sport|\u1796\u17D0\u178F\u17CC\u1798\u17B6\u1793|\u178A\u17C6\u178E\u17B9\u1784|\u1790\u17D2\u1784\u17C3\u1793\u17C1\u17C7|\u17A5\u17A1\u17BC\u179C|\u1790\u17D2\u1798\u17B8\u17D7|\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780|\u17A2\u1793\u17D2\u178F\u179A\u1787\u17B6\u178F\u17B7|\u178F\u1798\u17D2\u179B\u17C3|\u179F\u17C1\u178A\u17D2\u178B\u1780\u17B7\u1785\u17D2\u1785|\u65B0\u95FB|\u4ECA\u5929|\u6700\u65B0|\u4E16\u754C|\u56FD\u9645|\u4EF7\u683C)')
          if ($wantsNews -or $snippets.Count -eq 0) {
            try {
              $gnTopic = $cleanQ
              if ($gnTopic -match '\u1798\u17B6\u179F|XAU') { $gnTopic = 'gold price XAU USD market' }
              elseif ($gnTopic -match '\u1796\u17B7\u1797\u1796\u179B\u17C4\u1780|\u17A2\u1793\u17D2\u178F\u179A\u1787\u17B6\u178F\u17B7') { $gnTopic = 'world breaking news today' }
              $gnUrl = "https://news.google.com/rss/search?q=" + [System.Uri]::EscapeDataString($gnTopic) + "&hl=en-US&gl=US&ceid=US:en"
              $gnXml = (Invoke-WebRequest -Uri $gnUrl -Headers $wHeaders -TimeoutSec 4 -UseBasicParsing -ErrorAction Stop).Content
              [xml]$gDoc = $gnXml
              $gItems = $gDoc.SelectNodes('//item')
              $gList = New-Object System.Collections.Generic.List[string]
              foreach ($gi in $gItems) {
                $tN = $gi.SelectSingleNode('title')
                if ($tN -and $tN.InnerText) {
                  $gList.Add(([char]0x2022 + " ") + $tN.InnerText.Trim())
                  if ($gList.Count -ge 5) { break }
                }
              }
              if ($gList.Count -gt 0) {
                $snippets.Add("[Live Global News Headlines]`n" + ($gList -join "`n"))
              }
            } catch {}
          }

          # DuckDuckGo Instant Answer JSON fallback for entities, science, concepts, tech, and quick world facts
          if ($snippets.Count -eq 0) {
            try {
              $ddgUrl = "https://api.duckduckgo.com/?q=" + [System.Uri]::EscapeDataString($cleanQ) + "&format=json&no_html=1&skip_disambig=1"
              $ddg = Invoke-RestMethod -Uri $ddgUrl -Headers $wHeaders -TimeoutSec 3 -ErrorAction Stop
              if ($ddg.AbstractText) {
                $snippets.Add("[DDG: $($ddg.Heading)] $($ddg.AbstractText)")
              } elseif ($ddg.RelatedTopics -and $ddg.RelatedTopics.Count -gt 0 -and $ddg.RelatedTopics[0].Text) {
                $snippets.Add("[DDG] $($ddg.RelatedTopics[0].Text)")
              }
            } catch {}
          }
        }

        $joinedSummary = ($snippets -join "`n`n")
        if ($joinedSummary.Length -gt 2600) { $joinedSummary = $joinedSummary.Substring(0, 2600) }
        $outJson = (@{ ok = ($snippets.Count -gt 0); topic = $resolvedTopic; summary = $joinedSummary } | ConvertTo-Json -Compress)
        if ($query -and $snippets.Count -gt 0) {
          if ($SearchCache.Count -gt 150) { $SearchCache.Clear() }
          $SearchCache[$query.ToLowerInvariant()] = $outJson
          Learn-KairoTopic -Topic $resolvedTopic -Summary $joinedSummary -Kind 'fact'
        }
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

        # 0) Check private server-side keys (kairo_keys.json: Gemini / Groq) or Local Ollama Engine
        $keysFile = Join-Path $RootDir 'kairo_keys.json'
        $parsedReq = $null
        try { $parsedReq = ($rawBody | ConvertFrom-Json) } catch {}
        $lastUserMsg = ''
        if ($parsedReq -and $parsedReq.messages) {
          foreach ($m in $parsedReq.messages) {
            if ($m.role -eq 'user' -and $m.content) { $lastUserMsg = [string]$m.content }
          }
        }
        $brainRecall = Get-KairoBrainRecall -Query $lastUserMsg

        if (Test-Path -LiteralPath $keysFile) {
          try {
            $kCfg = Get-Content -Raw -Encoding UTF8 $keysFile | ConvertFrom-Json
            if ($kCfg.gemini_key -and $parsedReq -and $parsedReq.messages) {
              $sysParts = New-Object System.Collections.Generic.List[string]
              $gemContents = New-Object System.Collections.Generic.List[object]
              foreach ($m in $parsedReq.messages) {
                $rName = [string]$m.role
                $txt = [string]$m.content
                if (-not $txt) { continue }
                if ($rName -eq 'system') {
                  $sysParts.Add($txt)
                } else {
                  $gRole = if ($rName -eq 'assistant') { 'model' } else { 'user' }
                  $gemContents.Add(@{ role = $gRole; parts = @(@{ text = $txt }) })
                }
              }
              if ($brainRecall) { $sysParts.Add($brainRecall) }
              $gemPayload = @{
                contents         = $gemContents
                generationConfig = @{ temperature = 0.7; maxOutputTokens = 8192 }
              }
              if ($sysParts.Count -gt 0) {
                $gemPayload['systemInstruction'] = @{ parts = @(@{ text = ($sysParts -join "`n`n") }) }
              }
              $gemBodyBytes = [System.Text.Encoding]::UTF8.GetBytes(($gemPayload | ConvertTo-Json -Depth 8 -Compress))
              $modelsToTry = if ($kCfg.gemini_models) { @($kCfg.gemini_models) } else { @('gemini-flash-lite-latest', 'gemini-flash-latest', 'gemma-4-31b-it') }
              foreach ($gm in $modelsToTry) {
                try {
                  $gUri = "https://generativelanguage.googleapis.com/v1beta/models/${gm}:generateContent"
                  $gemResp = Invoke-RestMethod -Uri $gUri -Method POST -Headers @{ 'x-goog-api-key' = [string]$kCfg.gemini_key } -Body $gemBodyBytes -ContentType 'application/json; charset=utf-8' -TimeoutSec 38 -ErrorAction Stop
                  $replyTxt = ''
                  if ($gemResp.candidates -and $gemResp.candidates.Count -gt 0 -and $gemResp.candidates[0].content.parts) {
                    $replyTxt = (($gemResp.candidates[0].content.parts | ForEach-Object { $_.text }) -join '').Trim()
                  }
                  if ($replyTxt) {
                    $oaiJson = (@{
                      id       = 'kairo-' + ([Guid]::NewGuid().ToString('N').Substring(0, 10))
                      object   = 'chat.completion'
                      model    = $gm
                      provider = 'gemini'
                      choices  = @(@{ index = 0; message = @{ role = 'assistant'; content = $replyTxt }; finish_reason = 'stop' })
                    } | ConvertTo-Json -Depth 6 -Compress)
                    $aiBytes = [System.Text.Encoding]::UTF8.GetBytes($oaiJson)
                    $aiOk = $true
                    break
                  }
                } catch {
                  Write-Host ("  [Chat] Gemini $gm failed: " + $_.Exception.Message) -ForegroundColor DarkYellow
                }
              }
            }
            if (-not $aiOk -and $kCfg.groq_key) {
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
              $resp = Invoke-WebRequest -Uri 'https://text.pollinations.ai/openai' -Method POST -Body ([System.Text.Encoding]::UTF8.GetBytes($rawBody)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 26 -UseBasicParsing -ErrorAction Stop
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
  if ($script:AutoDigestPs) { try { $script:AutoDigestPs.Dispose() } catch {} }
  $listener.Stop()
  $listener.Close()
}
