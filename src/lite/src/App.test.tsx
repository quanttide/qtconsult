import '@testing-library/jest-dom/vitest'
import { cleanup, render, screen, within } from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

// 认证状态可变：方案页不碰登录，「我的」页才按登录态切换表单与账号卡
const auth = {
  token: null as string | null,
  info: null as { sub?: string; username?: string; nickname?: string } | null,
  infoError: null,
  login: vi.fn(),
  register: vi.fn(),
  logout: vi.fn(),
  reload: vi.fn(),
}

vi.mock('react-quanttide-auth', () => ({
  useAuth: () => auth,
  AuthProvider: ({ children }: { children: React.ReactNode }) => children,
}))

import { AppShell } from './App'
import { splitContent, type Solution } from './services/solutions'

/** 契约样例：结构对齐 qtcloud-consult 数据面下发的方案（正文四段，反馈段含验收标准任务列表） */
const SOLUTIONS: Solution[] = [
  {
    id: '6f1c2a9e-3b4d-4c8a-9e2f-7a5b1d3c6e8f',
    name: 'vibe-working',
    title: 'AI 办公平台选择',
    description: '存储单元 + 计算单元 + 连接器，服务一个企业的 AI 办公升级改造。',
    content: [
      '## 困境',
      '',
      '企业 AI 办公升级改造的平台选型。',
      '',
      '## 原因',
      '',
      '员工在自己的电脑上、用自己已登录的文档平台，就能让 AI 读到并改写文档。',
      '',
      '## 处方',
      '',
      '1. 员工登录本企业的存储平台，建一份测试文档。',
      '2. 装上本企业的计算单元客户端。',
      '',
      '## 反馈',
      '',
      '- [ ] 员工能让 AI 读到自己文档的正文。',
      '- [ ] 改写写回后刷新还在，不串到别人的文档。',
      '- [ ] 换一个员工不看说明就能跑通。',
    ].join('\n'),
  },
  {
    id: '75439bbd-6949-40b3-955c-c9ded90be30c',
    name: 'ai-coding',
    title: 'AI 编程',
    description: '本地工作副本经客户端推到云端仓库，流水线自动构建上线。',
    content: [
      '## 困境',
      '',
      '新员工要读得懂仓库、改得动代码。',
      '',
      '## 原因',
      '',
      '主链：本地 Git → 计算单元客户端 → 云端仓库 → 流水线 → 发布渠道。',
      '',
      '## 处方',
      '',
      '1. 用本人账号加入企业仓库。',
      '',
      '## 反馈',
      '',
      '- [ ] 新员工能让 AI 读到自己有权限的仓库内容。',
      '- [ ] 改动提交后在自己分支上看得到。',
    ].join('\n'),
  },
]

/** 契约接口的桩：只认 GET /solutions，其余请求一律报错 */
function stubApi() {
  const mock = vi.fn(async (url: string) => {
    const path = String(url)
    if (path.endsWith('/solutions')) {
      return { ok: true, status: 200, json: async () => SOLUTIONS }
    }
    throw new Error(`未预期的请求：${path}`)
  })
  vi.stubGlobal('fetch', mock)
  return mock
}

function renderAt(path: string) {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <AppShell />
    </MemoryRouter>,
  )
}

beforeEach(() => {
  auth.token = null
  auth.info = null
  vi.unstubAllGlobals()
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('解决方案 lite', () => {
  it('顶部只有居中标题「量潮咨询」，首页卡片来自 provider 契约并链到详情', async () => {
    stubApi()
    renderAt('/')

    expect(screen.getByRole('heading', { level: 1, name: '量潮咨询' })).toBeInTheDocument()
    expect(await screen.findByRole('link', { name: /AI 办公平台选择/ })).toHaveAttribute(
      'href',
      '/solutions/vibe-working',
    )
    expect(screen.getByRole('link', { name: /AI 编程/ })).toHaveAttribute(
      'href',
      '/solutions/ai-coding',
    )
    SOLUTIONS.forEach((solution) =>
      expect(screen.getByText(solution.description)).toBeInTheDocument(),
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

    expect(await screen.findByRole('link', { name: /AI 办公平台选择/ })).toBeInTheDocument()
  })

  it('详情页不摆表单：没有认领与企业接入的输入框和按钮', async () => {
    stubApi()
    renderAt('/solutions/ai-coding')

    expect(await screen.findByRole('heading', { level: 1, name: 'AI 编程' })).toBeInTheDocument()
    const detail = await screen.findByRole('article')
    expect(within(detail).queryByRole('button')).not.toBeInTheDocument()
    expect(within(detail).queryByRole('textbox')).not.toBeInTheDocument()
    expect(within(detail).queryByRole('checkbox')).not.toBeInTheDocument()
  })

  describe.each(SOLUTIONS.map((s) => [s.name, s] as const))('%s', (_name, solution) => {
    it('详情按契约渲染标题、描述、正文四段与反馈清单', async () => {
      stubApi()
      renderAt(`/solutions/${solution.name}`)

      expect(
        await screen.findByRole('heading', { level: 1, name: solution.title }),
      ).toBeInTheDocument()
      expect(screen.getByText(solution.description)).toBeInTheDocument()
      ;['困境', '原因', '处方', '反馈'].forEach((section) =>
        expect(screen.getByRole('heading', { level: 2, name: section })).toBeInTheDocument(),
      )
      splitContent(solution.content).criteria.forEach((standard) =>
        expect(screen.getByText(standard)).toBeInTheDocument(),
      )
    })
  })
})

describe('底部导航与我的', () => {
  it('默认停在「方案」，底部有「方案」与「我的」两个入口', async () => {
    stubApi()
    renderAt('/')

    await screen.findByRole('link', { name: /AI 办公平台选择/ })
    const nav = screen.getByRole('navigation', { name: '主导航' })
    expect(within(nav).getByRole('link', { name: '方案' })).toHaveAttribute('aria-current', 'page')
    expect(within(nav).getByRole('link', { name: '我的' })).toHaveAttribute('href', '/mine')
    expect(screen.queryByLabelText('用户名')).not.toBeInTheDocument()
  })

  it('详情页底部导航隐藏，顶部给返回按钮', async () => {
    stubApi()
    renderAt('/solutions/ai-coding')

    await screen.findByRole('heading', { level: 1, name: 'AI 编程' })
    expect(screen.queryByRole('navigation', { name: '主导航' })).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: '返回' })).toBeInTheDocument()
  })

  it('未登录进「我的」只给登录表单，不拉清单', () => {
    const fetchMock = vi.fn()
    vi.stubGlobal('fetch', fetchMock)
    renderAt('/mine')

    expect(screen.getByRole('heading', { name: '登录' })).toBeInTheDocument()
    expect(screen.getByLabelText('用户名')).toBeInTheDocument()
    expect(screen.getByLabelText('密码')).toBeInTheDocument()
    expect(fetchMock).not.toHaveBeenCalled()
  })

  it('已登录的「我的」显示账号卡与退出', () => {
    auth.token = 'test-token'
    auth.info = { sub: 'u_test', username: 'tester', nickname: '测试员' }
    renderAt('/mine')

    expect(screen.getByText('测试员')).toBeInTheDocument()
    expect(screen.getByText('@tester')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: '退出' })).toBeInTheDocument()
    expect(screen.queryByLabelText('用户名')).not.toBeInTheDocument()
  })
})
