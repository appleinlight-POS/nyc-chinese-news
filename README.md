# 纽约华人社区新闻播报

每天两次（纽约时间 6:00 早间版、22:00 晚间版）自动汇总纽约华人社区相关的
**财经、科技、移民政策、社区犯罪与安全** 新闻，生成播报页面并推送到 GitHub Pages。

- 在线阅读：https://appleinlight-POS.github.io/nyc-chinese-news/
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
tools/txt2html.ps1              播报纯文本 → HTML 片段
tools/publish.ps1               发布：归档页 + 首页 + 归档索引 + git push
```

## 手动发布（示例）

```powershell
# 1. 文案保存为 UTF-8 文本，按播报格式（一、财经 / 二、科技 / 三、移民政策 / 四、社区犯罪与安全）
# 2. 转为 HTML 片段
powershell -NoProfile -File tools\txt2html.ps1 -InFile draft.txt -OutFile draft.html
# 3. 发布（默认当天日期；早间版 -Edition am，晚间版 -Edition pm）
powershell -NoProfile -File tools\publish.ps1 -Edition am -Headline "当天头条" -BodyHtmlFile draft.html
```
