# 维护方案契约

方案契约住 qtcloud-consult 数据面：改正文、加方案都是写数据面，方案站与官网下次刷新就能看到，不用发版。`qtconsult provider` 的 `/solutions` 以同形五动词契约把读写转给数据面。方案站、官网与工作台不提供上传入口，走命令行或接口。

## 备一份契约

字段与标准库 `Solution` 同口径：

- `id` 全局唯一标识，UUID；新建时可省，数据面生成。
- `name` 标识：顶层用目录名，子方案用 `{parent}-{child}`，如 `ai-coding`、`devops-engineering-delivery`；它同时是方案站地址与认领的关联键，定好就别改。
- `parent` 父方案；顶层方案不填。
- `title` 标题与 `description` 一句话：方案站列表一行靠这两个。
- `content` 正文：固定四段 `## 需求`、`## 意图`、`## 方案`、`## 验收`，一段讲一件事；验收段把标准写成任务列表条目 `- [ ] 原文`，一条一句、不重复。

正文不写本企业接入的产品，产品只落在认领记录上。验收标准按原文记账：改了原文，按旧原文落下的判定不再计数。

骨架如下，照着填：

```json
{
  "name": "ai-coding",
  "title": "AI 编程",
  "description": "一个人把代码改动从自己电脑发到线上，不用人在旁边教。",
  "content": "## 需求\n\n…\n\n## 意图\n\n…\n\n## 方案\n\n…\n\n## 验收\n\n- [ ] …\n"
}
```

## 用命令行上传与改动

`qtconsult solution` 默认走自己的 provider `https://api.quanttide.com/qtconsult`（与 `qtcloud-consult solution` 同一套命令形状，后者默认走数据面 `https://api.quanttide.com/qtcloud-consult`）：

```bash
qtconsult solution create ai-coding.json                  # 新建（id 可省）
qtconsult solution update ai-coding ai-coding.json        # 整条替换（目标接受 name 或 id）
qtconsult solution delete ai-coding                       # 下架
qtconsult solution get ai-coding                          # 回读核对
```

写操作要登录：有身份云共享登录状态就直接用（`~/.config/quanttide/credentials.json`，与 `qtcloud-consult` 命令行共用），否则设 `QTCONSULT_TOKEN`，或给 `QTCONSULT_USERNAME` 与 `QTCONSULT_PASSWORD` 走身份云口令模式。provider 与身份云地址用 `--provider` / `--auth` 或 `QTCONSULT_PROVIDER_URL` / `QTCONSULT_AUTH_URL` 改，默认 `https://api.quanttide.com/qtconsult` 与 `https://api.quanttide.com/qtcloud-auth`。`update` 是整条替换，不是打补丁：文件就是替换后的完整方案；文件里的 `id` 与目标不一致会直接报错，缺 `id` 时补目标 `id`。`delete` 只删这一条，子方案不跟着删。

## 走接口

1. 用量潮账号换一个身份云 token：

   ```bash
   curl -X POST https://api.quanttide.com/qtcloud-auth/oauth/token \
     -H 'Content-Type: application/x-www-form-urlencoded' \
     -d 'grant_type=password&username=<账号>&password=<密码>'
   ```

   取响应里的 `access_token`。

2. 新建走 `POST /solutions`，返回 201 与带 `id` 的方案；整条替换走 `PUT /solutions/{id}`，返回 200：

   ```bash
   curl -X POST https://api.quanttide.com/qtconsult/solutions \
     -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
     -d @ai-coding.json

   curl -X PUT https://api.quanttide.com/qtconsult/solutions/<id> \
     -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
     -d @ai-coding.json
   ```

读公开：`GET /solutions` 返回裸数组，`GET /solutions/{id}` 返回单条。写失败时：没带或已失效的 token 是 401，字段不合法是 400，同 id 重复新建是 409，身份云不可用是 502。

## 传完核对

1. 回读一次：`qtconsult solution get ai-coding`，字段都在。
2. 打开方案站首页刷新，列表多出一行；点进去四段齐全，验收清单一条一句。
3. 需要批量迁移旧 provider 存量方案时，按接入指南的六步走：导出 → 逐条 `POST` 新数据面 → 落 `legacy_name → id` 映射 → 回读对账 → 切读写。provider 的旧 name 寻址兼容壳已退役，换成与数据面同形的五动词 id 寻址契约。
