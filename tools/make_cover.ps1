Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$W = 1400; $H = 1400
$bmp = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

$dark = [System.Drawing.Color]::FromArgb(24, 24, 27)
$red  = [System.Drawing.Color]::FromArgb(179, 38, 30)
$gold = [System.Drawing.Color]::FromArgb(255, 207, 138)
$gray = [System.Drawing.Color]::FromArgb(190, 190, 195)
$white = [System.Drawing.Color]::White
$g.Clear($dark)
$redBrush = New-Object System.Drawing.SolidBrush($red)
$g.FillRectangle($redBrush, 0, 0, $W, 24)
$g.FillRectangle($redBrush, 0, 690, $W, 320)
$g.FillRectangle($redBrush, 0, 1376, $W, 24)

function Draw-Centered([string]$text, [float]$sizePx, [System.Drawing.FontStyle]$style, [System.Drawing.Color]$color, [float]$y, [float]$height) {
  $font = New-Object System.Drawing.Font('Microsoft YaHei', $sizePx, $style, [System.Drawing.GraphicsUnit]::Pixel)
  $brush = New-Object System.Drawing.SolidBrush($color)
  $sf = New-Object System.Drawing.StringFormat
  $sf.Alignment = [System.Drawing.StringAlignment]::Center
  $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
  $rect = New-Object System.Drawing.RectangleF(0, $y, $W, $height)
  $g.DrawString($text, $font, $brush, $rect, $sf)
  $font.Dispose(); $brush.Dispose(); $sf.Dispose()
}

Draw-Centered '每 日 语 音 播 报' 56 ([System.Drawing.FontStyle]::Bold) $gold 240 90
Draw-Centered '纽约华人社区' 172 ([System.Drawing.FontStyle]::Bold) $white 360 230
Draw-Centered '新闻播报' 224 ([System.Drawing.FontStyle]::Bold) $white 715 270
Draw-Centered '财经 · 科技 · 移民政策 · 社区安全' 58 ([System.Drawing.FontStyle]::Regular) $gray 1080 90
Draw-Centered '每天 6:00 · 22:00（纽约时间）' 48 ([System.Drawing.FontStyle]::Regular) $gray 1180 76
Draw-Centered 'appleinlight-pos.github.io/nyc-chinese-news' 34 ([System.Drawing.FontStyle]::Regular) ([System.Drawing.Color]::FromArgb(140, 140, 146)) 1290 60

$out = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\assets\cover.jpg'))
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]92)
$bmp.Save($out, $enc, $ep)
$g.Dispose(); $bmp.Dispose(); $redBrush.Dispose()
Write-Output ("cover: " + $out + " (" + (Get-Item $out).Length + " bytes)")
