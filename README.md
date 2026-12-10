# 量潮咨询

## 文档

产品文档站：<https://docs.consult.quanttide.com>（源文件在 `docs/`，推 `docs/*` tag 自动发布）。本地预览：

```bash
cd docs && npx mystmd build --html   # 产物在 docs/_build/html
```

## 业务数据

`data/` 目录用于存放本地业务数据（如客户项目数据），该目录已加入 `.gitignore`，不会提交到仓库，避免敏感信息泄漏。使用方式：

1. 将客户数据文件放入 `data/` 目录
2. 应用代码通过相对路径 `data/` 读取

## 测试

三层，越往下越慢、越接近真实：

```bash
cd src/provider && go test ./...     # provider 单元
cd src/lite && npm test              # lite 单元 / 组件
cd src/studio && flutter test        # studio 单元 / 组件
./tests/run-e2e.sh                   # 端到端：真身份云 → 真 provider → 真落盘 → 真浏览器
```

端到端场景与栈拓扑见 [tests/README.md](./tests/README.md)。
