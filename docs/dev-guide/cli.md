# CLI

CLI 有两组子命令：四阶段转换把顾问写的 Markdown 记录转成结构化 JSON，给看板与归档用；`solution` 走 qtcloud-consult 数据面维护方案。转换在 `src/cli/src/main.rs`，命令树与 `solution` 子在 `src/cli/src/lib.rs`。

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

方案管理已改走 qtcloud-consult 数据面：命令形状、执行、排版与错误语义来自标准库 `quanttide-consult` 的 `cli` feature（`SolutionCommand` + `execute`），报文序列化走 `serde` feature，HTTP 仓储来自 `qtcloud-consult` 的库 `HttpSolutionRepository`。本仓不再另写 HTTP、模型、命令树、渲染与错误类型。

```bash
qtconsult solution list [--parent <name>]    # 列清单（读公开）
qtconsult solution get <target>              # 看一条：id 或 name（读公开）
qtconsult solution create <file>             # 新建
qtconsult solution update <target> <file>    # 整条替换
qtconsult solution delete <target>           # 删除
```

写操作先换 token：设了 `QTCONSULT_TOKEN` 直接用；否则读身份云的共享登录凭据 `~/.config/quanttide/credentials.json`（`QTCLOUD_CREDENTIALS` 可改路径，按 `--auth` 地址取对应的 token，与 `qtcloud-consult` 命令行共用）；再退回 `QTCONSULT_USERNAME` 与 `QTCONSULT_PASSWORD` 走身份云口令模式（`POST {auth}/oauth/token`，与 Studio 登录同一条路），取不到直接报错；读命令不取 token。写命令拿到 token 后交给 `HttpSolutionRepository`，再由 `execute` 统一编排输入、应用、渲染与退出码。文件入参是位置参数（`-f` 已退役）；`create` 与 `update` 先过领域校验再发请求，`update` 文件 id 与目标不一致回校验错，缺 id 补目标 id。

配置：数据面与身份云地址用 `--provider` / `--auth` 或 `QTCLOUD_CONSULT_PROVIDER_URL` / `QTCLOUD_CONSULT_AUTH_URL`，默认 `https://api.quanttide.com/qtcloud-consult` 与 `https://api.quanttide.com/qtcloud-auth`。旧 `QTCONSULT_API_BASE_URL` / `QTCONSULT_AUTH_BASE_URL` 不再用于 `solution`。

方案管理的旧 `/solutions` 四支路由保留在 qtconsult provider 上做兼容壳，内部转给 qtcloud-consult 数据面；看板、认领与实施反馈仍走原 provider。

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

Rust，`edition = "2024"`，包名 `qtconsult-cli`，lib 名 `qtconsult`，bin 名 `qtconsult`。

依赖：`clap` 4（derive、env 特性）、`quanttide-agent`、`quanttide-consult`（标准库，显式直接依赖，启用 `serde` 与 `cli` feature）、`qtcloud-consult-cli`（crates.io 版本依赖 `0.1.0`，用它的 `HttpSolutionRepository`；不走 git 依赖）、`serde_json`、`ureq` 2。LLM 客户端走 `quanttide-agent`；`ureq` 只用于身份云口令登录取 token；`solution` 的 HTTP 请求都经 qtcloud-consult 的仓储，不在本仓拼请求。

`Cargo.toml` 写 `quanttide-agent = "0.1.0"`，`Cargo.lock` 实际锁到 0.1.2。要升大版本时改 Cargo.toml 并重跑 `cargo build` 更新 lock，不要手改 lock。

本仓根是 Python（`pyproject.toml` + uv），CLI 是仓库里唯一的 Rust 组件，没有 workspace，`src/cli/` 自成一体。不要为了「统一技术栈」把它改写成 Python：`quanttide-agent` 是 Rust crate，本仓 Python 侧没有对应的 LLM 客户端封装，改写就意味着自己拼 HTTP。

## 发布与安装

标签前缀 `cli/`，与本仓 `docs/` `lite/` `provider/` `site/` `studio/` 的 scope 前缀一致。推送 tag 触发 `.github/workflows/release-cli.yml`：版本门禁与质量闸（含 crates.io 打包校验）→ publish 到 crates.io → 三平台交叉编译 → 建 Release 并上传二进制；预发布自动标 prerelease。也可 `workflow_dispatch` 指定 tag 补跑。

```bash
git tag cli/v0.1.0-alpha.2 && git push origin cli/v0.1.0-alpha.2
```

版本号写在 `src/cli/Cargo.toml` 的 `version`，CHANGELOG 标题跟着走，两者一致才能发。预发布一律标 `--prerelease`。

**发 crates.io**：publish job 随 tag 把本包发到 crates.io（凭据 `CRATES_API_TOKEN`，与标准库同一枚）——依赖必须走 crate、禁止 git 依赖，本包作为被依赖方同样走 crate 分发。预发布版要显式版本安装，裸 `cargo install qtconsult-cli` 不选 prerelease：

```bash
cargo install qtconsult-cli --version 0.1.0-alpha.3
```

发版后按安装命令实装一次再宣布完事——tag 指错、版本没升、编译不过，都只有实装才暴露。装上后跑 `qtconsult --help` 确认命令树在。

## 已知边界

- 没有 `workspace` 参数，输出路径全由 `--output` 指定；
- 四阶段转换没有测试，只有手工验证：拿一份真实 Markdown 跑一遍，看字段是否落全；`solution` 有命令形状测试（`tests/command.rs`）与 Adapter 契约测试（`tests/adapter.rs`：本地桩服务跑真实二进制，覆盖 HTTP 映射、令牌、校验前置与错误文案）；
- `solution` 五个动词与 qtcloud-consult 命令行一致（`list` / `get` / `create` / `update` / `delete`）；`update` 整体替换不合并，`-f` 已改成位置参数；
- 不认 CUE，只出 JSON——数据侧的 CLI 有 CUE 输出，咨询侧没有对应场景；
- 顾问侧的批量入口还没有，CLI 目前只能一条一条转。

待办与达成标志见 `src/cli/ROADMAP.md`。
