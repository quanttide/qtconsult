# qtconsult-lite

量潮咨询的 **lite Web 端**：只读的方案文档站。底部两个导航：**方案**公开看清单，**我的**登录后看账号；方案走 `/solutions/<name>`，一页读完一篇文档。

- **这里**：方案卡片 + 方案文档（正文困境、原因、处方、反馈四段渲染，反馈段验收标准列成清单）
- **不做**：认领、本企业接入填报、验收判定——那些在 Studio 里做；Lite 无表单
- **正本**：方案契约住 qtcloud-consult 数据面（`GET /solutions` 裸数组），模型与验收标准提取见 `quanttide-consult` 的 `Solution` / `criteriaOf`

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
