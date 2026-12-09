// 方案契约服务：目标、步骤、验收标准由 provider 下发（改标准 = 传 OSS，不发版）。
// 本端只渲染，不写死任何标准——写死一份，改一次就得发版。
import { API_BASE_URL } from './api'

export interface Criterion {
  id: string
  standard: string
}

export interface Slots {
  storage: string
  compute: string
  connector: string
}

export interface Solution {
  slug: string
  name: string
  summary: string
  problem: string
  conclusion: string
  slots: Slots
  goal: string
  steps: string[]
  acceptance: Criterion[]
  source?: string
}

/** 契约异常：网关不可用、载荷不是合法契约 */
export class SolutionError extends Error {
  constructor(
    message: string,
    readonly status?: number,
  ) {
    super(message)
  }
}

/** 一次读全：方案数量少，读全量比逐个取省一次往返 */
export async function listSolutions(): Promise<Solution[]> {
  const resp = await fetch(`${API_BASE_URL}/solutions`)
  if (!resp.ok) {
    throw new SolutionError('方案清单拉不到，稍后再试', resp.status)
  }
  const body = (await resp.json()) as { solutions?: Solution[] }
  if (!Array.isArray(body.solutions)) {
    throw new SolutionError('方案数据格式不对')
  }
  return body.solutions
}
