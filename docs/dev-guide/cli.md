# CLI

CLI 有两组子命令：四阶段转换把顾问写的 Markdown 记录转成结构化 JSON，给看板与归档用；`solution` 对接 provider 的 `/solutions` 接口维护方案契约。都实现在 `src/cli/src/main.rs` 单文件里。

## 四阶段与命令

阶段名取自[介绍](../intro/index.md)里的四阶段作业流，命令名是它们的直译：

| 子命令 | 阶段 | 提示词要求产出的字段 |
|---|---|---|
| `requirement` | 需求澄清 | 客户诉求、现状、确认状态 |
| `research` | 调研分析 | 调研发现、领域归属、因果与依赖 |
| `decision` | 决策方案 | 候选方案、对比维度、客户倾向、沟通记录 |
| `execution` | 执行跟踪 | 任务、责任人、进度、阻塞 |

字段不是凭空列的，每一组都能在介绍页的用户旅程里找到对应动作：需求澄清记「要什么」与「现状是什么」并标确认状态，调研分析把发现按领域归组并串因果，决策方案并排对比候选、标客户倾向、记沟通，执行跟踪拆任务落责任人推进度。

**与看板的命名不一致，这一处不要自行统一。** provider 的任务卡 `type` 取值是 `clarify` / `research` / `decide` / `execute`（`src/provider/internal/model/project.go` 的 `TaskTypes`），CLI 的子命令是 `requirement` / `research` / `decision` / `execution`。两套词指同四个阶段，哪个为准由用户定；改哪一侧都要同步看板数据、`TaskTypes` 定义、本仓文档三处，不是改个字符串。`TaskTypes` 的注释说这四个值的顺序即 OODA 循环——这是既定含义，改名时一并考虑。

## 一次转换怎么走

```bash
qtconsult requirement -i <记录.md> -o <requirement.json>
```

clap 解析出子命令 → `md_to_file` 读入 Markdown → `run_llm` 以「将以下 Markdown 解析为 JSON `<阶段>` 字段：<字段清单>，只输出结果」调 DeepSeek（`DEEPSEEK_API_KEY` 必需）→ 建父目录、写文件、把内容打到标准输出。

四个子命令的代码路径完全相同，唯一差别是传给 `run_llm` 的那段字段描述。新增阶段就是加一个枚举分支加一段字段描述，不要在 `md_to_file` 里加分叉。

模型是 `deepseek-v4-flash`，`temperature` 固定 0.1——转换是抽取，不是创作，不需要发散。

## 方案维护怎么走

```bash
qtconsult solution list                       # GET /solutions，匿名
qtconsult solution get vibe-coding            # GET /solutions/{name}，匿名
qtconsult solution update ai-coding --file ai-coding.json
qtconsult solution delete ai-coding
```

`update` 与 `delete` 先换 token 再发：设了 `QTCONSULT_TOKEN` 直接用，否则拿 `QTCONSULT_USERNAME` 与 `QTCONSULT_PASSWORD` 走身份云口令模式（`POST {auth}/oauth/token`，与 Studio 登录同一条路），再 `PUT /solutions/{name}` 整体覆盖或 `DELETE /solutions/{name}` 删除——都不合并。字段必填与 `name` 一致性由服务端校验，CLI 只把服务端的 `error.message` 原样转印；读不需要凭据。

删除只动契约对象，认领与实施反馈是独立记录，不随之删。样例方案（代码包 `fixtures/` 里的）删掉后冷启动会被种子补回，正式删除要同步重打代码包——与改名同一规矩。

基址：`QTCONSULT_API_BASE_URL` 默认 `https://api.quanttide.com/qtconsult`（与 API 参考的基址一致）；身份云基址默认取它的源拼 `/qtcloud-auth`，`QTCONSULT_AUTH_BASE_URL` 可覆盖——本地起栈时两个都要指到本地端口。失败先看回显的状态码：401 是凭据问题，404 是 `name`、基址或网关路由不对（线上 DELETE 路由还没配，见 [部署](./deployment.md) 的待补）。

方案没有删除与改名的接口：删方案、改 `name` 要直传 OSS 删或搬对象并重打代码包，见 [Provider](./provider.md) 的部署节。

## 为什么不带状态

CLI 不读缓存、不记历史、不校验产出形状。输入路径与输出路径都由调用方给全，输出写哪儿、写什么名，CLI 不管。

这是刻意的：先让「Markdown 进、JSON 出」这条通路成立，再谈目录结构。目标结构（`data/consult/<client>/` 下的四份文件与 `execution/tasks/`）写在 `src/cli/ROADMAP.md`，没进代码。在那之前不要顺手把默认路径写进 CLI——默认路径一旦存在，调用方传参的行为就会分叉，落盘规则会散在 CLI 和调用脚本两处。

不校验产出形状同理：LLM 返回什么就写什么，原样打到标准输出。字段对不对由人看，CLI 不做裁判。

## 字段集是契约

字段清单在 `src/cli/src/main.rs` 的 `main()` 里，以字符串字面量传给 `run_llm`。改字段要同时改三处，少一处就自相矛盾：

1. `src/cli/src/main.rs` 的提示词字段描述——真正生效的那份；
2. `src/cli/README.md` 的命令结构注释；
3. `src/cli/ROADMAP.md`「达成标志」里对该阶段产出字段的要求。

README 与 ROADMAP 不是提示词的复述，是验收依据：路线图要求的是「样例文件作证据」，不是「提示词已要求」。

## 依赖与技术选型

Rust，`edition = "2024"`，包名 `qtconsult-cli`，bin 名 `qtconsult`。

依赖五项：`clap` 4（derive 特性）、`quanttide-agent`、`serde`、`serde_json`、`ureq` 2。LLM 客户端走 `quanttide-agent` 这个 crates.io 上的公共 crate，不自己拼 HTTP 请求；本仓用到的是 `llm::LLM`、`llm::CompleteOptions`、`message::Message` 三个类型。`solution` 对接 provider 用 `ureq`：provider 没有对应的客户端 crate，而 `ureq` 本来就在 `quanttide-agent` 的依赖树里（`Cargo.lock` 同版本），加成直接依赖不新增编译面，HTTPS 走同一套 rustls。

`Cargo.toml` 写 `quanttide-agent = "0.1.0"`，`Cargo.lock` 实际锁到 0.1.2。要升大版本时改 Cargo.toml 并重跑 `cargo build` 更新 lock，不要手改 lock。

本仓根是 Python（`pyproject.toml` + uv），CLI 是仓库里唯一的 Rust 组件，没有 workspace，`src/cli/` 自成一体。不要为了「统一技术栈」把它改写成 Python：`quanttide-agent` 是 Rust crate，本仓 Python 侧没有对应的 LLM 客户端封装，改写就意味着自己拼 HTTP。

## 发布与安装

tag 前缀 `cli/`，与本仓 `docs/` `lite/` `provider/` `site/` `studio/` 的 scope 前缀一致：

```bash
git tag cli/v0.1.0-alpha.1 && git push origin cli/v0.1.0-alpha.1
gh release create cli/v0.1.0-alpha.1 --prerelease
```

版本号写在 `src/cli/Cargo.toml` 的 `version`，CHANGELOG 标题跟着走，两者一致才能发。预发布一律标 `--prerelease`。

**不发 crates.io**，只发 GitHub tag。原因是安装方式已经够用：cargo 会扫描仓库子目录找目标包，仓库根没有 `Cargo.toml` 也能装。

```bash
cargo install --git https://github.com/quanttide/qtconsult --tag cli/v0.1.0-alpha.1 qtconsult-cli
```

发版后按这条命令实装一次再宣布完事——`--tag` 指错、版本没升、编译不过，都只有实装才暴露。装上后跑 `qtconsult --help` 确认四个子命令在。

## 已知边界

- 没有 `workspace` 参数，输出路径全由 `--output` 指定；
- 四阶段转换没有测试，只有手工验证：拿一份真实 Markdown 跑一遍，看字段是否落全；`solution` 的基址派生有单元测试，写入通路靠本地栈手工验（注册 → 口令登录 → PUT → 回读）；
- `solution` 是 `list` / `get` / `update` / `delete`：没有改名接口——改名 = 新 `name` `update` 一份再 `delete` 旧的，且样例方案要重打代码包；`update` 整体覆盖不合并；
- 不认 CUE，只出 JSON——数据侧的 CLI 有 CUE 输出，咨询侧没有对应场景；
- 顾问侧的批量入口还没有，CLI 目前只能一条一条转。

待办与达成标志见 `src/cli/ROADMAP.md`。
