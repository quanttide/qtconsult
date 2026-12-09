// 认领服务：方案认领与验收判定。
// 身份走后端（provider 拿 Bearer 回查身份云核对），本端不解析 token、不猜用户 id——
// 认领人由服务端回填；判定记录也由服务端盖章（谁、什么时候）。
export const API_BASE_URL: string =
  import.meta.env.VITE_QTCONSULT_API_BASE_URL ?? 'http://localhost:8080'

export interface Mark {
  passed: boolean
  by: string
  at: string
}

export interface Claim {
  solution: string
  org: string
  storage: string
  compute: string
  connector: string
  owner: string
  username: string
  created_at: string
  marks: Record<string, Mark>
}

export interface ClaimInput {
  solution: string
  org: string
  storage: string
  compute: string
  connector: string
}

/** 认领异常：未登录、身份服务不可用、记录没写进去等；message 直接可展示 */
export class ClaimError extends Error {
  constructor(
    message: string,
    readonly status?: number,
  ) {
    super(message)
  }
}

async function request(path: string, token: string, init?: RequestInit): Promise<unknown> {
  const resp = await fetch(`${API_BASE_URL}${path}`, {
    ...init,
    headers: {
      ...(init?.headers ?? {}),
      Authorization: `Bearer ${token}`,
      ...(init?.body ? { 'Content-Type': 'application/json' } : {}),
    },
  })
  if (!resp.ok) {
    throw new ClaimError(messageOf(resp.status), resp.status)
  }
  return resp.json()
}

function messageOf(status: number): string {
  switch (status) {
    case 401:
      return '登录已失效，请重新登录'
    case 404:
      return '这个认领记录不存在了，刷新页面看看'
    case 502:
    case 503:
    case 504:
      return '身份服务正在唤醒，稍后再试'
    default:
      return '没保存成功，请稍后再试'
  }
}

/** 我的认领列表（判断「已认领」与验收进度用） */
export async function listClaims(token: string): Promise<Claim[]> {
  const body = (await request('/claims', token)) as { claims?: Claim[] }
  if (!Array.isArray(body.claims)) {
    throw new ClaimError('认领数据格式不对')
  }
  return body.claims
}

/** 认领一个方案；重复认领不报错，服务端返回既有记录 */
export async function claimSolution(token: string, input: ClaimInput): Promise<Claim> {
  const body = (await request('/claims', token, {
    method: 'POST',
    body: JSON.stringify(input),
  })) as { claim?: Claim }
  if (!body.claim) {
    throw new ClaimError('认领数据格式不对')
  }
  return body.claim
}

/** 给一条验收标准落结论 */
export async function markCriterion(
  token: string,
  solution: string,
  criterion: string,
  passed: boolean,
): Promise<Claim> {
  const body = (await request(`/claims/${solution}/acceptance`, token, {
    method: 'PUT',
    body: JSON.stringify({ criterion, passed }),
  })) as { claim?: Claim }
  if (!body.claim) {
    throw new ClaimError('认领数据格式不对')
  }
  return body.claim
}
