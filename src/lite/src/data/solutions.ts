/**
 * 方案注册表：加一个方案 = 加一条记录再发版（lite/v0.x.y）。
 * 首页只列打包单元，详情走 /solutions/<slug>。
 *
 * 方案固定的是槽位与验收，产品名不进方案——产品只出现在「本企业接入」里。
 */

export interface SolutionMeta {
  slug: string
  name: string
  summary: string
}

/** 验收标准：一条一个可判定结果，全勾才可交付 */
export interface AcceptanceCriterion {
  id: string
  standard: string
}

/** 三个槽位：方案固定这三个位置，具体产品由企业自己填 */
export interface Slots {
  storage: string
  compute: string
  connector: string
}

/** 本企业接入：换一家企业只改这一段，目标与验收标准不动 */
export interface Deployment {
  storage: string
  compute: string
  connector: string
}

export interface SolutionDetail extends SolutionMeta {
  problem: string
  conclusion: string
  slots: Slots
  deployment: Deployment
  goal: string
  steps: string[]
  acceptance: AcceptanceCriterion[]
  source?: string
}

const SLOTS: Slots = { storage: '存储单元', compute: '计算单元', connector: '连接器' }

export const solutionDetails: SolutionDetail[] = [
  {
    slug: 'vibe-working',
    name: 'AI 办公平台选择',
    summary: '存储单元 + 计算单元 + 连接器，服务一个企业的 AI 办公升级改造。',
    problem: '企业 AI 办公升级改造的平台选型：用什么平台组合把 AI 装进日常办公。',
    conclusion: '存储单元 + 计算单元 + 连接器，用于一个企业的 AI 办公升级改造。',
    slots: SLOTS,
    deployment: { storage: '飞书云文档', compute: 'WorkBuddy', connector: '飞书连接器' },
    goal: '员工在自己的电脑上、用自己已登录的文档平台，就能让 AI 读到并改写文档，全程不需要顾问在场。',
    steps: [
      '员工用本人账号登录本企业的存储平台，建一份测试文档，正文写两句——存储单元就位。',
      '员工在自己电脑上装本企业的计算单元客户端，登录本人账号——计算单元就位。',
      '在客户端里按界面提示接入存储平台，并确认授权的账号是员工本人——接入由人做，AI 接不了。',
      '接入后让计算单元读一次测试文档的第一句，读得到才算接上；读不到按界面提示补权限。',
      '换一个没参与部署的员工，只看这份手册自己走一遍。',
    ],
    acceptance: [
      { id: 'read', standard: '员工能让 AI 读到自己文档的正文，且读不到自己没权限的文档。' },
      { id: 'write', standard: '改写写回文档后刷新还在，内容不会串到别人的文档里。' },
      { id: 'handover', standard: '换一个没参与部署的员工，不看说明自己跑一遍就能跑通。' },
    ],
    source:
      'https://github.com/quanttide/quanttide-profile-of-consulting-management/blob/main/vibe-working/platform-decision/index.md',
  },
  {
    slug: 'ai-coding',
    name: 'AI 编程',
    summary: '代码仓库 + AI 编程客户端 + 仓库连接器，让新员工自己接手代码。',
    problem: '新员工进项目，先要读得懂仓库、改得动代码、改完别人看得到——靠老员工手把手带不过来。',
    conclusion: '代码仓库 + AI 编程客户端 + 仓库连接器，新员工接入后自己读写代码。',
    slots: SLOTS,
    deployment: { storage: 'GitHub', compute: 'AI 编程客户端（本企业自选）', connector: 'GitHub 连接器' },
    goal: '新员工在自己的电脑上、用自己已登录的代码仓库平台，让 AI 读到仓库代码、改一处、提交上来，全程不需要老员工在旁指点。',
    steps: [
      '新员工用本人账号加入企业仓库，能看到代码——存储单元就位。',
      '在自己电脑上装本企业的 AI 编程客户端，登录本人账号——计算单元就位。',
      '在客户端里按界面提示接入代码仓库平台，并确认授权是本人账号、对目标仓库有读写权限——接入由人做，AI 接不了。',
      '接入后让 AI 读一次仓库里的一个文件，读得到才算接上；读不到按界面提示补权限。',
      '让 AI 改一处并提交到本人分支，在仓库平台上看到这次提交。',
      '换一个新员工，只看这份手册自己走一遍。',
    ],
    acceptance: [
      { id: 'read', standard: '新员工能让 AI 读到自己有权限的仓库内容，且读不到自己没权限的仓库。' },
      { id: 'write', standard: '改动提交后在自己分支上看得到，别人分支没被碰。' },
      { id: 'handover', standard: '换一个新员工，不看说明自己走一遍就能跑通。' },
    ],
  },
]

export const solutions: SolutionMeta[] = solutionDetails.map(({ slug, name, summary }) => ({
  slug,
  name,
  summary,
}))

export function findSolution(slug: string): SolutionMeta | undefined {
  return solutions.find((s) => s.slug === slug)
}

export function findSolutionDetail(slug: string): SolutionDetail | undefined {
  return solutionDetails.find((s) => s.slug === slug)
}
