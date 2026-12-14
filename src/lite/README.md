# qtconsult-lite

量潮咨询的 **lite Web 端**：只读的方案文档站。首页是方案目录，方案走 `/solutions/<name>`，一页读完一篇文档。

- **这里**：方案清单 + 方案文档（正文四段渲染，验收标准列成清单）
- **不做**：认领、本企业接入填报、验收判定——那些在 Studio 里做；Lite 没有表单，也没有登录
- **正本**：方案契约住 qtcloud-consult 数据面（`GET /solutions` 裸数组），四字段形状见 `quanttide-tech-toolkit` 的 `ConsultSolution`

## 开发

```bash
npm install
npm test        # vitest
npm run lint    # eslint
npm run build   # tsc -b && vite build（正式构建必须给 QTCLOUD_CONSULT_PROVIDER_URL）
```

## 排版口径

正文 16px / 行高 1.95 / 列宽 600px（约 38 字）；节标题与正文同号加粗、上方细线分段；验收标准不用勾选框，方框只表示「一条可核对的条目」。

## 许可

随仓库许可。
