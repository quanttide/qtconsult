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

/** 本企业接入：换一家企业只改这一段，目标与验收标准不动 */
export interface Deployment {
  storage: string
  compute: string
  connector: string
}

export const solutions: SolutionMeta[] = [
  {
    slug: 'vibe-working',
    name: 'AI 办公平台选择',
    summary: '存储单元 + 计算单元 + 连接器，服务一个企业的 AI 办公升级改造。',
  },
]

export function findSolution(slug: string): SolutionMeta | undefined {
  return solutions.find((s) => s.slug === slug)
}

/** vibe-working 打包单元的详情载荷 */
export const vibeWorking = {
  name: 'AI 办公平台选择',
  problem: '企业 AI 办公升级改造的平台选型：用什么平台组合把 AI 装进日常办公。',
  conclusion: '存储单元 + 计算单元 + 连接器，用于一个企业的 AI 办公升级改造。',
  slots: { storage: '存储单元', compute: '计算单元', connector: '连接器' },
  decidedAt: '2026-11-24',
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
  ] as AcceptanceCriterion[],
  source:
    'https://github.com/quanttide/quanttide-profile-of-consulting-management/blob/main/vibe-working/platform-decision/index.md',
}

/** 本企业接入：我们自己这套用飞书，换企业只改这里 */
export const vibeWorkingDeployment: Deployment = {
  storage: '飞书云文档',
  compute: 'WorkBuddy',
  connector: '飞书连接器',
}
