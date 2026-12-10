import '@testing-library/jest-dom/vitest'
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AuthProvider } from 'react-quanttide-auth'
import { AppRoutes } from './App'
import { ClaimProvider } from './components/ClaimProvider'
import { SolutionsProvider } from './components/SolutionsProvider'
import type { Claim } from './services/claims'
import { splitContent, type Solution } from './services/solutions'

const USERINFO = { sub: 'sub-1', username: 'zhangsan', email: '', phone: '', nickname: '张三' }

/** 契约样例：结构对齐 provider 下发的 solutions（正文含验收标准任务列表） */
const SOLUTIONS: Solution[] = [
  {
    slug: 'vibe-working',
    title: 'AI 办公平台选择',
    description: '存储单元 + 计算单元 + 连接器，服务一个企业的 AI 办公升级改造。',
    content: [
      '## 需求',
      '',
      '企业 AI 办公升级改造的平台选型。',
      '',
      '## 意图',
      '',
      '员工在自己的电脑上、用自己已登录的文档平台，就能让 AI 读到并改写文档。',
      '',
      '## 方案',
      '',
      '1. 员工登录本企业的存储平台，建一份测试文档。',
      '2. 装上本企业的计算单元客户端。',
      '',
      '## 验收',
      '',
      '- [ ] 员工能让 AI 读到自己文档的正文。',
      '- [ ] 改写写回后刷新还在，不串到别人的文档。',
      '- [ ] 换一个员工不看说明就能跑通。',
    ].join('\n'),
  },
  {
    slug: 'ai-coding',
    title: 'AI 编程',
    description: '本地工作副本经客户端推到云端仓库，流水线自动构建上线。',
    content: [
      '## 需求',
      '',
      '新员工要读得懂仓库、改得动代码。',
      '',
      '## 意图',
      '',
      '新员工在本人电脑的工作副本上改一处，流水线自动构建并发布到线上。',
      '',
      '## 方案',
      '',
      '1. 用本人账号加入企业仓库。',
      '2. 装上本企业的 AI 编程客户端。',
      '',
      '## 验收',
      '',
      '- [ ] 新员工能让 AI 读到自己有权限的仓库内容。',
      '- [ ] 改动提交后在自己分支上看得到。',
      '- [ ] 换一个新员工不看说明就能跑通。',
    ].join('\n'),
  },
]

/** 按路径分派的 fetch 桩：契约、身份、认领名单、认领、判定五类请求 */
function stubApi(rows: Claim[] = []) {
  const claims = [...rows]
  const mock = vi.fn(async (url: string, init?: RequestInit) => {
    const path = String(url)
    const method = init?.method ?? 'GET'
    if (path.endsWith('/solutions')) {
      return { ok: true, status: 200, json: async () => ({ solutions: SOLUTIONS }) }
    }
    if (path.endsWith('/userinfo')) {
      return { ok: true, status: 200, json: async () => USERINFO }
    }
    if (path.endsWith('/claims') && method === 'GET') {
      return { ok: true, status: 200, json: async () => ({ claims }) }
    }
    if (path.endsWith('/claims') && method === 'POST') {
      const input = JSON.parse(String(init?.body)) as Omit<
        Claim,
        'owner' | 'username' | 'created_at' | 'marks'
      >
      const row: Claim = {
        ...input,
        owner: USERINFO.sub,
        username: USERINFO.username,
        created_at: '2026-12-09T00:00:00Z',
        marks: {},
      }
      claims.push(row)
      return { ok: true, status: 201, json: async () => ({ claim: row, created: true }) }
    }
    if (path.includes('/acceptance') && method === 'PUT') {
      const solution = path.split('/claims/')[1].split('/acceptance')[0]
      const { criterion, passed } = JSON.parse(String(init?.body)) as {
        criterion: string
        passed: boolean
      }
      const row = claims.find((c) => c.solution === solution)!
      row.marks = { ...row.marks, [criterion]: { passed, by: '张三', at: '2026-12-09T00:00:00Z' } }
      return { ok: true, status: 200, json: async () => ({ claim: row }) }
    }
    throw new Error(`未预期的请求：${method} ${path}`)
  })
  vi.stubGlobal('fetch', mock)
  return { mock, claims }
}

function renderAt(path: string) {
  return render(
    <AuthProvider>
      <MemoryRouter initialEntries={[path]}>
        <SolutionsProvider>
          <ClaimProvider>
            <AppRoutes />
          </ClaimProvider>
        </SolutionsProvider>
      </MemoryRouter>
    </AuthProvider>,
  )
}

function login() {
  localStorage.setItem('quanttide-auth-jwt', 'fake-token')
}

beforeEach(() => {
  localStorage.clear()
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('解决方案 lite', () => {
  it('首页方案列表来自 provider 契约', async () => {
    stubApi()
    renderAt('/')

    expect(await screen.findByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
    expect(await screen.findByRole('link', { name: /AI 办公平台选择/ })).toHaveAttribute(
      'href',
      '/solutions/vibe-working',
    )
    expect(screen.getByRole('link', { name: /AI 编程/ })).toHaveAttribute(
      'href',
      '/solutions/ai-coding',
    )
  })

  it('契约拉不到时给重试，不静默降级成空清单', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ ok: false, status: 503 })))
    renderAt('/')

    expect(await screen.findByRole('button', { name: '重试' })).toBeInTheDocument()
  })

  it('未知方案回首页', async () => {
    stubApi()
    renderAt('/solutions/nope')

    expect(await screen.findByRole('heading', { level: 1, name: '解决方案' })).toBeInTheDocument()
  })

  describe.each(SOLUTIONS.map((s) => [s.slug, s] as const))('%s', (_slug, solution) => {
    it('详情按契约渲染标题、描述与正文（需求、意图、方案、验收）', async () => {
      stubApi()
      renderAt(`/solutions/${solution.slug}`)

      expect(
        await screen.findByRole('heading', { level: 1, name: solution.title }),
      ).toBeInTheDocument()
      expect(screen.getByText(solution.description)).toBeInTheDocument()
      expect(screen.getByRole('heading', { level: 2, name: '需求' })).toBeInTheDocument()
      expect(screen.getByRole('heading', { level: 2, name: '意图' })).toBeInTheDocument()
      expect(screen.getByRole('heading', { level: 2, name: '方案' })).toBeInTheDocument()
      expect(screen.getByRole('heading', { level: 2, name: '验收' })).toBeInTheDocument()
      expect(screen.getByRole('heading', { level: 2, name: '本企业接入' })).toBeInTheDocument()
      splitContent(solution.content).criteria.forEach((standard) =>
        expect(screen.getByText(standard)).toBeInTheDocument(),
      )
    })

    it('未认领时按钮是登录后认领，勾选框不可用', async () => {
      stubApi()
      renderAt(`/solutions/${solution.slug}`)

      expect(await screen.findByRole('button', { name: '登录后认领' })).toBeInTheDocument()
      expect(screen.getByText('认领之后才能逐条判定。')).toBeInTheDocument()
      screen.getAllByRole('checkbox').forEach((box) => expect(box).toBeDisabled())
    })
  })

  it('已登录认领后勾满验收标准即标可交付，验收人由服务端盖章', async () => {
    login()
    stubApi()
    renderAt('/solutions/vibe-working')

    const claimButton = await screen.findByRole('button', { name: '认领这个方案' })
    fireEvent.change(screen.getByLabelText('企业名'), { target: { value: '量潮科技' } })
    fireEvent.change(screen.getByLabelText('存储单元'), { target: { value: '飞书云文档' } })
    fireEvent.change(screen.getByLabelText('计算单元'), { target: { value: 'WorkBuddy' } })
    fireEvent.change(screen.getByLabelText('连接器'), { target: { value: '飞书连接器' } })
    fireEvent.click(claimButton)

    await waitFor(() => expect(screen.queryByText('未认领')).not.toBeInTheDocument())
    expect(await screen.findByText('飞书云文档')).toBeInTheDocument()

    const boxes = screen.getAllByRole('checkbox')
    expect(boxes).toHaveLength(3)
    boxes.forEach((box) => expect(box).not.toBeDisabled())

    for (const box of boxes) {
      fireEvent.click(box)
      await waitFor(() => expect(box).toBeChecked())
    }

    expect(await screen.findByText('可交付')).toBeInTheDocument()
    expect(screen.getAllByText(/张三 · 2026-12-09/)).toHaveLength(3)
  })

  it('认领后首页卡片标已认领', async () => {
    login()
    stubApi()
    renderAt('/solutions/vibe-working')

    fireEvent.click(await screen.findByRole('button', { name: '认领这个方案' }))
    await waitFor(() => expect(screen.queryByText('未认领')).not.toBeInTheDocument())

    cleanup()
    renderAt('/')
    expect(await screen.findByText('已认领')).toBeInTheDocument()
  })

  it('我的页列出认领的方案与验收进度', async () => {
    login()
    stubApi()
    renderAt('/solutions/vibe-working')

    fireEvent.click(await screen.findByRole('button', { name: '认领这个方案' }))
    await waitFor(() => expect(screen.queryByText('未认领')).not.toBeInTheDocument())

    cleanup()
    renderAt('/mine')
    expect(await screen.findByText('我认领的方案')).toBeInTheDocument()
    expect(await screen.findByText('待验 0/3')).toBeInTheDocument()
  })
})
