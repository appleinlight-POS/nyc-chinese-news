# 纽约华人社区新闻播报

每天两次（纽约时间 6:00 早间版、22:00 晚间版）自动汇总纽约华人社区相关的
**财经、科技、移民政策、社区犯罪与安全** 新闻，生成播报页面并推送到 GitHub Pages。

- 在线阅读：https://appleinlight-POS.github.io/nyc-chinese-news/
- 语音播报：每期页面顶部内置播放器（MP3）
- 播客 RSS：https://appleinlight-POS.github.io/nyc-chinese-news/feed.xml （可在 Apple Podcasts / Overcast / Pocket Casts 等 App 中订阅）
- 每日更新由 OpenCode 定时任务完成
- 内容由 AI 汇总公开新闻源（世界日报、纽约时报中文网、Gothamist、The City、QNS、
  amNewYork、Documented、USCIS、亚美联合会等），以原始报道为准

## 目录结构

```
index.html                      最新一期
archive/index.html              往期归档
archive/YYYY-MM-DD-am.html      某日早间版
archive/YYYY-MM-DD-pm.html      某日晚间版
assets/style.css                样式
assets/player.js                锁屏媒体信息（mediaSession）
assets/cover.jpg                播客封面 / 主屏图标
assets/audio/*.mp3              每期语音播报
feed.xml                        播客 RSS（自动生成）
tools/txt2html.ps1              播报纯文本 → HTML 片段
tools/make_audio.py             播报纯文本 → 语音 MP3（edge-tts + ffmpeg）
tools/make_feed.py              扫描归档 + MP3 → feed.xml
tools/publish.ps1               发布：归档页 + 首页 + 归档索引 + feed + git push
```

## 手动发布（示例）

```powershell
# 1. 文案保存为 UTF-8 文本，按播报格式（一、财经 / 二、科技 / 三、移民政策 / 四、社区犯罪与安全）
# 2. 生成语音（默认音色 zh-CN-XiaoxiaoNeural，语速 -5%；约 30-60 秒）
python tools\make_audio.py --text draft.txt --out assets\audio\2026-12-25-am.mp3
# 3. 转为 HTML 片段
powershell -NoProfile -File tools\txt2html.ps1 -InFile draft.txt -OutFile draft.html
# 4. 发布（默认当天日期；早间版 -Edition am，晚间版 -Edition pm）
#    publish 自动识别 assets\audio\<日期>-<版本>.mp3，加播放器并重建 feed.xml
powershell -NoProfile -File tools\publish.ps1 -Edition am -Headline "当天头条" -BodyHtmlFile draft.html
```

语音可选参数：`--voice zh-CN-YunyangNeural`（男声新闻腔）、`--rate -10%`（更慢）等。
若语音生成失败，可直接跳过第 2 步发布文字版，页面不会出现播放器。
