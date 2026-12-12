# Provider

provider 是 qtconsult 的数据面：Go 标准库单二进制，部署到函数计算，数据落 OSS 桶。对外三组接口——方案契约、认领与验收判定、实施反馈。

## 身份

客户端带身份云 `access_token`，provider 回查 `qtcloud-auth/userinfo` 认人。认领人 `owner`、判定人 `by`、反馈提交人 `submitted_by` 与提交时间 `submitted_at` 由服务端盖章，请求体只能填内容。provider 不签发令牌，认证一律走身份云。

权限目前只有两档：登录与未登录。顾问、合作者、客户的角色模型没有落地，凡登录用户都能读全部反馈与全部工作区；按工作区或按人限权要等角色模型。

## 数据落桶

事实源是 OSS 桶 `qtconsult-provider`，对象键与本地目录同构，`file` 驱动跑同一套路径：

```text
board/<workspace>/<project>.json         看板（工作区 / 项目 / 任务卡）
solution/<name>.json                     方案契约（标题 / 描述 / 正文四段）
solution/claims/<owner>/<solution>.json  认领与验收判定
feedback/<id>.json                       实施反馈（效果 / 成果 / 问题）
```

一级目录按业务域分，看板给看板客户端，契约给 Lite 与 Site，认领与反馈给 Studio。分组成型之前的老键 `<prefix>/<workspace>/<project>.json` 仍可读，写入一律落新键，桶里已有对象不搬家。

`internal/store` 只暴露一个 `Store` 接口，`file`（开发与测试）与 `oss`（生产）两个实现同构；新增一类资源要同时落两边。读方法返回 error：对象存储会失联，读不到与读到空在接口层分开表达，读不到回 500。`oss` 驱动的测试用内存假桶跑，不连真桶。

## 认领与判定

同一人同一方案只留一条记录，重复认领返回既有记录并标 `created=false`，企业名与三样产品不被后来的请求覆盖。验收判定是追加式的：`marks` 记当前结论，`history` 每判一次追加一条，改判不覆盖。验收是否通过由记录里的判定算。

## 实施反馈

一条反馈挂一个方案，记企业名、实际效果、成果文档链接与问题。它和认领分开存，认领按人一条、反馈按次一条，一个方案被多家企业试用时各自留档。

反馈按 id 定键（时间前缀加随机后缀），详情按 id 直取；列表规模小，按方案过滤在读取时做。`solution` 与 `enterprise` 都是文本字段，方案不必已存在、企业名可以空着，先把原文收进来，事后再对齐契约。

请求与响应形状见 [API参考](../api-references/provider.md)。

## 看板数据

看板是 provider 最早的资源：工作区、项目、任务卡三层。任务卡的 `type` 标明阶段（`clarify` / `research` / `decide` / `execute`），固定字段之外的键原样保留，读写往返不丢字段。

看板状态放在进程内存里，启动时由样例与桶内对象预热，写操作落盘后才算成功。这组接口没有挂到 API 网关，Studio 只用其中的工作区与项目列表。

## 存储与运维

`qtconsult-provider` 是业务主桶，应用读写；`qtconsult-archive` 是归档桶，接收同区域复制过来的对象，并留出别的业务系统归档用的前缀（`platform/` 等）。两个桶都开版本控制。

读对象历史版本、恢复误删与误改都靠版本号：

```bash
# 列全部历史版本
ossutil list oss://qtconsult-provider/<路径> --all-versions

# 误删：恢复最近一个被删的版本
ossutil restore oss://qtconsult-provider/<路径>

# 误改：取回指定版本再上传
ossutil cp oss://qtconsult-provider/<路径> /tmp/restored --version-id <VersionId>
ossutil cp /tmp/restored oss://qtconsult-provider/<路径>
```

归档桶接到主桶的同区域复制，不同步删除标记——主桶删数据不影响归档；桶内对象 90 天后转归档存储类，且不授予日常 DeleteObject 权限，防止误删蔓延。

```hcl
resource "alicloud_oss_bucket_replication" "archive" {
  bucket = alicloud_oss_bucket.provider.id
  rules {
    status               = "Enabled"
    delete_marker_status = "Disabled"
    destination {
      bucket = alicloud_oss_bucket.archive.id
    }
  }
}

resource "alicloud_oss_bucket" "archive" {
  bucket     = "qtconsult-archive"
  acl        = "private"
  versioning { status = "Enabled" }

  lifecycle_rules {
    id      = "archive-to-cold"
    enabled = true
    prefix  = ""
    transitions {
      storage_class = "Archive"
      days          = 90
    }
  }
}
```
