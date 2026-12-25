param(
  [string]$Date = (Get-Date -Format 'yyyy-MM-dd'),
  [ValidateSet('am','pm','special')][string]$Edition = 'am',
  [string]$Headline = '',
  [Parameter(Mandatory=$true)][string]$BodyHtmlFile,
  [string]$AudioFile = '',
  [switch]$NoPush
)
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$SiteName = '纽约华人社区新闻播报'
$RepoUrl  = 'https://github.com/appleinlight-POS/nyc-chinese-news'
$SiteUrl  = 'https://appleinlight-POS.github.io/nyc-chinese-news/'

$Labels = @{ am = '早间版'; pm = '晚间版'; special = '特刊' }
$EditionLabel = $Labels[$Edition]
$DateObj = [datetime]::ParseExact($Date, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
$DateCn  = '{0}年{1}月{2}日' -f $DateObj.Year, $DateObj.Month, $DateObj.Day

$Body = [System.IO.File]::ReadAllText((Resolve-Path $BodyHtmlFile), [System.Text.Encoding]::UTF8).Trim()

# audio (optional): auto-detect assets/audio/<date>-<edition>.mp3
if ($AudioFile -eq '') {
  $autoAudio = Join-Path $RepoRoot ("assets\audio\{0}-{1}.mp3" -f $Date, $Edition)
  if (Test-Path -LiteralPath $autoAudio) { $AudioFile = $autoAudio }
}
$HasAudio = ($AudioFile -ne '' -and (Test-Path -LiteralPath $AudioFile))
$AudioName = if ($HasAudio) { Split-Path -Leaf $AudioFile } else { '' }

if ($Headline -ne '') { $H1 = $Headline } else { $H1 = $SiteName }
$PageTitle = "$DateCn$EditionLabel · $H1"

function Build-Page([string]$root) {
  $playerBlock = ''
  if ($HasAudio) {
    $audioHref = "${root}assets/audio/$AudioName"
    $h1Attr = [System.Net.WebUtility]::HtmlEncode($H1)
    $playerBlock = @"
  <section class="player">
    <div class="player-title">🎧 语音播报 <span class="player-hint">戴上耳机，点一下就能听</span></div>
    <audio controls preload="metadata" src="$audioHref" data-title="$h1Attr" data-date="$DateCn · $EditionLabel" data-cover="${root}assets/cover.jpg">
      <source src="$audioHref" type="audio/mpeg">
      您的浏览器不支持音频播放，<a href="$audioHref">点此下载 MP3</a>。
    </audio>
    <div class="player-links"><a href="$audioHref" download>下载 MP3</a> · <a href="${root}feed.xml">播客 RSS 订阅</a></div>
  </section>
  <script src="${root}assets/player.js" defer></script>
"@
  }
  $h = @"
<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$PageTitle</title>
<meta name="description" content="纽约华人社区每日新闻播报：财经、科技、移民政策、社区犯罪与安全。">
<link rel="alternate" type="application/rss+xml" title="纽约华人社区新闻播报 · 播客" href="${root}feed.xml">
<link rel="icon" href="${root}assets/cover.jpg">
<link rel="apple-touch-icon" href="${root}assets/cover.jpg">
<link rel="stylesheet" href="${root}assets/style.css">
</head>
<body>
<header class="site-header">
  <div class="wrap">
    <a class="brand" href="${root}index.html">$SiteName</a>
    <nav>
      <a href="${root}index.html">最新</a>
      <a href="${root}archive/index.html">往期归档</a>
      <a href="$RepoUrl" target="_blank" rel="noopener">GitHub</a>
    </nav>
  </div>
</header>
<main class="wrap">
  <div class="issue-head">
    <span class="badge">$EditionLabel</span>
    <h1>$H1</h1>
    <div class="issue-date">$DateCn · $EditionLabel</div>
  </div>
$playerBlock
  <article class="content">
$Body
  </article>
  <p class="issue-foot">本期播报由 AI 汇总公开新闻源自动生成，内容以原始报道为准 · <a href="$SiteUrl">$SiteUrl</a></p>
</main>
<footer class="site-footer"><div class="wrap">$SiteName · <a href="${root}archive/index.html">往期归档</a> · <a href="${root}feed.xml">播客订阅</a> · <a href="$RepoUrl">源仓库</a></div></footer>
</body>
</html>
"@
  return $h
}

$archiveDir = Join-Path $RepoRoot 'archive'
New-Item -ItemType Directory -Force -Path $archiveDir | Out-Null

# 1) archive edition page
$archiveFile = Join-Path $archiveDir ("{0}-{1}.html" -f $Date, $Edition)
[System.IO.File]::WriteAllText($archiveFile, (Build-Page '../'), $Utf8NoBom)

# 2) latest issue as index.html
[System.IO.File]::WriteAllText((Join-Path $RepoRoot 'index.html'), (Build-Page ''), $Utf8NoBom)

# 3) rebuild archive index
$order = @{ 'pm' = 3; 'am' = 2; 'special' = 1 }
$items = @()
Get-ChildItem -LiteralPath $archiveDir -Filter '*.html' -File | Where-Object { $_.Name -ne 'index.html' } | ForEach-Object {
  if ($_.BaseName -match '^(\d{4}-\d{2}-\d{2})(?:-(am|pm|special))?$') {
    $d = $Matches[1]
    $e = if ($Matches[2]) { $Matches[2] } else { 'special' }
    $content = [System.IO.File]::ReadAllText($_.FullName, [System.Text.Encoding]::UTF8)
    $t = ''
    if ($content -match '<h1>(.*?)</h1>') { $t = $Matches[1] }
    $items += [pscustomobject]@{
      File  = $_.Name
      Date  = $d
      Ed    = $e
      Order = $order[$e]
      Label = $Labels[$e]
      Title = $t
      Audio = (Test-Path -LiteralPath (Join-Path $RepoRoot ("assets\audio\{0}.mp3" -f $_.BaseName)))
    }
  }
}
$items = $items | Sort-Object Date -Descending | Sort-Object Ed -Descending -ErrorAction SilentlyContinue
# stable two-key sort: date desc, then edition order desc
$sorted = $items | Sort-Object @{ Expression = { $_.Date }; Descending = $true }, @{ Expression = { $_.Order }; Descending = $true }

$liSb = New-Object System.Text.StringBuilder
foreach ($it in $sorted) {
  $t = [System.Net.WebUtility]::HtmlEncode($it.Title)
  $mark = if ($it.Audio) { '<span class="aicon" title="含语音播报">🎧</span>' } else { '' }
  [void]$liSb.AppendLine("    <li><span class=`"d`">$($it.Date) · $($it.Label)</span><a class=`"t`" href=`"$($it.File)`">$mark$t</a></li>")
}
$count = @($sorted).Count
$archiveHtml = @"
<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>往期归档 · $SiteName</title>
<link rel="stylesheet" href="../assets/style.css">
</head>
<body>
<header class="site-header">
  <div class="wrap">
    <a class="brand" href="../index.html">$SiteName</a>
    <nav>
      <a href="../index.html">最新</a>
      <a href="index.html">往期归档</a>
      <a href="$RepoUrl" target="_blank" rel="noopener">GitHub</a>
    </nav>
  </div>
</header>
<main class="wrap">
  <div class="issue-head">
    <h1>往期归档</h1>
    <div class="issue-date">共 $count 期 · 每天 6:00（早间版）与 22:00（晚间版）更新，纽约时间 · <a href="../feed.xml">播客 RSS</a></div>
  </div>
  <ul class="archive-list">
$($liSb.ToString().TrimEnd())
  </ul>
</main>
<footer class="site-footer"><div class="wrap">$SiteName · <a href="../index.html">返回首页</a></div></footer>
</body>
</html>
"@
[System.IO.File]::WriteAllText((Join-Path $archiveDir 'index.html'), $archiveHtml, $Utf8NoBom)

Write-Output ("publish: wrote archive/{0}-{1}.html, index.html, archive/index.html ({2} issues total) audio={3}" -f $Date, $Edition, $count, $(if ($HasAudio) { $AudioName } else { 'none' }))

# 4) rebuild podcast feed (feed.xml)
$feedBuilder = Join-Path $PSScriptRoot 'make_feed.py'
if (Test-Path -LiteralPath $feedBuilder) {
  & python $feedBuilder
  if ($LASTEXITCODE -ne 0) { Write-Output "publish: WARNING feed builder failed (exit $LASTEXITCODE)" }
}

# 5) commit & push
if (-not $NoPush) {
  & git -C $RepoRoot add -A
  & git -C $RepoRoot diff --cached --quiet
  if ($LASTEXITCODE -ne 0) {
    & git -C $RepoRoot commit -m ("publish: {0} {1}" -f $Date, $Edition)
    & git -C $RepoRoot push origin main
    if ($LASTEXITCODE -ne 0) { throw "git push failed (exit $LASTEXITCODE)" }
    Write-Output "publish: pushed to origin/main"
  } else {
    Write-Output "publish: nothing new to commit"
  }
}
