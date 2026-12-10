import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest'
import { render, screen, cleanup, fireEvent } from '@testing-library/react'
import '@testing-library/jest-dom/vitest'
import App from './App'

const solutions = [
  {
    slug: 'ai-coding',
    name: 'AI 编程',
    summary: '代码仓库 + AI 编程客户端 + 仓库连接器，让新员工自己接手代码。',
    problem: '新员工进项目，先要读得懂仓库、改得动代码。',
    conclusion: '新员工接入后自己读写代码。',
    slots: { storage: '存储单元', compute: '计算单元', connector: '连接器' },
    goal: '新员工让 AI 读到仓库代码、改一处、提交上来。',
    steps: ['第一步', '第二步', '换一个新员工自己走一遍'],
    acceptance: [{ id: 'read', standard: '读得到有权限的仓库。' }],
  },
  {
    slug: 'vibe-working',
    name: 'AI 办公平台选择',
    summary: '存储单元 + 计算单元 + 连接器，服务一个企业的 AI 办公升级改造。',
    problem: '企业 AI 办公升级改造的平台选型。',
    conclusion: '三个单元组合，用于 AI 办公升级改造。',
    slots: { storage: '存储单元', compute: '计算单元', connector: '连接器' },
    goal: '员工让 AI 读到并改写文档，全程不需要顾问在场。',
    steps: ['登录存储平台', '装计算单元客户端', '换一个员工自己走一遍'],
    acceptance: [{ id: 'read', standard: '读得到自己有权限的文档。' }],
  },
]

function okResponse(data: unknown) {
  return { ok: true, json: async () => data } as Response
}

beforeEach(() => {
  vi.stubGlobal(
    'fetch',
    vi.fn().mockResolvedValue(okResponse({ solutions })),
  )
})

afterEach(() => {
  cleanup()
  vi.unstubAllGlobals()
})

describe('页面渲染冒烟', () => {
  it('首页渲染主标题与方案卡', async () => {
    window.history.pushState({}, '', '/')
    render(<App />)
    expect(screen.getByText('一件事，做到换个人也能跑通')).toBeInTheDocument()
    expect((await screen.findAllByText('AI 编程')).length).toBeGreaterThan(0)
  })

  it('解剖区渲染目标、步骤与验收标准', async () => {
    window.history.pushState({}, '', '/')
    render(<App />)
    expect(
      await screen.findByText('新员工让 AI 读到仓库代码、改一处、提交上来。'),
    ).toBeInTheDocument()
    expect(screen.getByText('换一个新员工自己走一遍')).toBeInTheDocument()
    expect(screen.getByText('读得到有权限的仓库。')).toBeInTheDocument()
  })

  it('点方案卡切换解剖对象', async () => {
    window.history.pushState({}, '', '/')
    render(<App />)
    const card = await screen.findByRole('button', { name: /AI 办公平台选择/ })
    fireEvent.click(card)
    expect(
      await screen.findByText('AI 办公平台选择 · 解剖'),
    ).toBeInTheDocument()
  })

  it('拉不到给重试，不静默降级', async () => {
    const fetchMock = vi
      .fn()
      .mockRejectedValueOnce(new Error('network'))
      .mockResolvedValueOnce(okResponse({ solutions }))
    vi.stubGlobal('fetch', fetchMock)

    window.history.pushState({}, '', '/')
    render(<App />)
    expect(
      (await screen.findAllByText(/方案没拉到，检查网络后重试/)).length,
    ).toBe(1)

    fireEvent.click(screen.getByRole('button', { name: '重试' }))
    expect((await screen.findAllByText('AI 编程')).length).toBeGreaterThan(0)
    expect(fetchMock).toHaveBeenCalledTimes(2)
  })

  it('未知路径重定向到首页', async () => {
    window.history.pushState({}, '', '/whatever')
    render(<App />)
    expect(screen.getByText('一件事，做到换个人也能跑通')).toBeInTheDocument()
  })

  it('导航与页脚含 Lite、Studio 连接引用', () => {
    window.history.pushState({}, '', '/')
    render(<App />)
    const lite = screen.getAllByRole('link', { name: 'Lite' })
    for (const link of lite) {
      expect(link).toHaveAttribute('href', 'https://lite.consult.quanttide.com')
      expect(link).toHaveAttribute('target', '_blank')
    }
    const studio = screen.getAllByRole('link', { name: 'Studio' })
    for (const link of studio) {
      expect(link).toHaveAttribute(
        'href',
        'https://studio.consult.quanttide.com',
      )
      expect(link).toHaveAttribute('target', '_blank')
    }
  })
})
