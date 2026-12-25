param(
  [Parameter(Mandatory=$true)][string]$InFile,
  [Parameter(Mandatory=$true)][string]$OutFile
)
$ErrorActionPreference = 'Stop'

$text = [System.IO.File]::ReadAllText((Resolve-Path $InFile), [System.Text.Encoding]::UTF8)
$lines = $text -split "`r?`n"
$out = New-Object System.Collections.Generic.List[string]
$inList = $false
$enc = [System.Net.WebUtility]
$firstSeen = $false

function Close-List {
  if ($script:inList) { $script:out.Add('</ul>'); $script:inList = $false }
}

foreach ($rawLine in $lines) {
  $line = $rawLine.Trim()
  if ($line -eq '') { Close-List; continue }
  if ($line -match '^[=\-]{5,}$') { Close-List; continue }

  # skip duplicated doc title / date line (the page header supplies them)
  if (-not $script:firstSeen) {
    $script:firstSeen = $true
    if ($line -match '纽约华人社区.*播报') { continue }
  }
  if ($line -match '^日期[：:]') { continue }

  $esc = $enc::HtmlEncode($line)

  if ($line -match '^[一二三四五六七八九十]+、') {
    Close-List
    $out.Add("<h2 class=`"sec`">$esc</h2>")
    continue
  }

  if ($line -match '^【([^】]+)】\s*(.*)$') {
    $tag = $enc::HtmlEncode($Matches[1])
    $rest = $enc::HtmlEncode($Matches[2])
    if ($rest -eq '') {
      Close-List
      $out.Add("<h2 class=`"sec`">$tag</h2>")
    } else {
      Close-List
      $out.Add("<h3><span class=`"tag`">$tag</span> $rest</h3>")
    }
    continue
  }

  if ($line -match '^[-•]\s*(.+)$') {
    if (-not $inList) { $out.Add('<ul>'); $script:inList = $true }
    $out.Add("<li>$($enc::HtmlEncode($Matches[1]))</li>")
    continue
  }

  Close-List
  if ($line -match '^信息来源[：:]') {
    $out.Add("<p class=`"sources`">$esc</p>")
  } else {
    $out.Add("<p>$esc</p>")
  }
}
Close-List

[System.IO.File]::WriteAllText($OutFile, ($out -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("txt2html: " + $OutFile + " (" + $out.Count + " lines)")
