// 认领状态的单一落点：登录后问一次服务端「我认领了哪些方案」，认领与判定成功即时并入。
// 首页方案卡、详情页验收进度、「我的」页共用同一份名单——
// 写完没人接的一类问题，第一次落点就把它接住。
import { createContext, useContext } from 'react'
import type { Claim, ClaimInput } from '../services/claims'

export interface ClaimsContextValue {
  /** 已认领的方案 name */
  claimed: string[]
  /** 名单本体：详情页按 name 取验收进度 */
  claims: Claim[]
  claim: (input: ClaimInput) => Promise<Claim>
  mark: (solution: string, criterion: string, passed: boolean) => Promise<Claim>
}

export const ClaimsContext = createContext<ClaimsContextValue | null>(null)

export function useClaims(): ClaimsContextValue {
  const ctx = useContext(ClaimsContext)
  if (!ctx) throw new Error('useClaims 必须在 ClaimProvider 内使用')
  return ctx
}

/** 验收进度：正文里当前的标准中已判定几条、是否全部通过 */
export function progressOf(
  claim: Claim | undefined,
  criteria: string[],
): { done: number; passed: boolean } {
  if (!claim) return { done: 0, passed: false }
  const marks = claim.marks ?? {}
  const done = criteria.filter((criterion) => marks[criterion] !== undefined).length
  const passed = criteria.length > 0 && criteria.every((criterion) => marks[criterion]?.passed)
  return { done, passed }
}
