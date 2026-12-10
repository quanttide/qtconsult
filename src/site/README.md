# 量潮咨询站点

量潮咨询服务门面站，基于 React + TypeScript + Vite 构建，参照简单心理的信息结构。

## 功能

- 首页 `/`：定位「提高团队使用 AI 的协作效率」+ 方案一句话描述引用 + 验收标准陈列（取正文「验收」段的任务列表条目）——只做定位与结果，方案正文与操作不重复，全在 Lite；数据与 Lite 同源，读 provider 的 `GET /solutions`，拉不到给重试
- 站外连接：Lite（客户认领入口）、Studio（咨询团队台账）

三端 scope 见仓库根 [ROADMAP.md](../../ROADMAP.md)。

## 开发

```bash
# 安装依赖
npm install

# 启动开发服务器
npm run dev

# 构建生产版本
npm run build

# 运行测试
npm test

# 代码检查
npm run lint
```

## 技术栈

- React 19
- TypeScript
- Vite
- React Router
- Vitest

## 项目结构

```
src/
├── App.tsx              # 路由装配（/，未知回首页）
├── routes.ts            # 路由路径与站外连接（lite、studio）
├── main.tsx             # 入口文件
├── App.css / index.css  # 样式
├── components/
│   └── Layout.tsx       # 站点外框（导航 + 内容区 + 页脚）
├── pages/
│   └── Home.tsx         # 首页（定位 / 方案描述 / 验收标准）
└── services/
    └── solutions.ts     # 方案契约类型与 GET /solutions（与 Lite 同源）
```

## 数据源

方案数据是事实源在 provider 桶里的契约（`<prefix>/solution/<name>.json`，样例 `assets/fixtures/solutions/`），Lite 与本站读同一个接口；改正文 = 传 OSS，不发版。构建时注入 `QTCONSULT_API_BASE_URL`（deploy-site.yml，仓库变量 `QTCONSULT_API_BASE_URL` 可覆盖；环境变量不带 `VITE_` 前缀，构建时经 vite `define` 映射进 `import.meta.env`）。
