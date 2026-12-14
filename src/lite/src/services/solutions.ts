// 方案契约服务：标题、一句话描述与 markdown 正文由 qtcloud-consult 数据面下发（改正文 = 写数据面，不发版）。
// 本端只渲染，不写死任何标准——写死一份，改一次就得发版。
import { criteriaOf, type Solution } from 'quanttide-consult'
import { API_BASE_URL } from './api'

export type { Solution }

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
  const body = (await resp.json()) as unknown
  if (!Array.isArray(body)) {
    throw new SolutionError('方案数据格式不对')
  }
  return body as Solution[]
}

// 反馈段的渲染拆两半：反馈段之前的正文照常渲染 markdown，验收标准交给判定列表。
const FEEDBACK_HEADING = /^##\s*反馈\s*$/

export interface SolutionContent {
  /** 反馈段之前的正文，照常渲染 markdown */
  body: string
  /** 反馈段里的验收标准原文，顺序与正文一致（标准库 criteriaOf 提取） */
  criteria: string[]
}

/** 正文拆两半：反馈段交给判定列表渲染，其余照常渲染 */
export function splitContent(content: string): SolutionContent {
  const lines = content.split('\n')
  const at = lines.findIndex((line) => FEEDBACK_HEADING.test(line.trim()))
  const body = at < 0 ? content : lines.slice(0, at).join('\n').trimEnd()
  return { body, criteria: criteriaOf(content) }
}
