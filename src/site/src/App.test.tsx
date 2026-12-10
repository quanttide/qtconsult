import '@testing-library/jest-dom/vitest'
import {
  cleanup,
  fireEvent,
  render,
  screen,
  waitFor,
} from '@testing-library/react'
import { MemoryRouter } from 'react-router-dom'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { AppRoutes } from './App'
import Layout from './components/Layout'
import type { Solution } from './services/solutions'

const { fetchSolutionsMock } = vi.hoisted(() => ({
  fetchSolutionsMock: vi.fn(),
}))

// criteriaOf 用真实现：验收标准从正文的「验收」段取，不给桩
vi.mock('./services/solutions', async (importOriginal) => {
  const actual = await importOriginal<typeof import('./services/solutions')>()
  return { ...actual, fetchSolutions: fetchSolutionsMock }
})

const makeSolution = (over: Partial<Solution> = {}): Solution => ({
  slug: 'ai-coding',
  title: 'AI 编程',
  description: '全程不需要老员工在旁指点',
  content: [
    '## 需求',
    '',
    '新员工进项目，先要读得懂仓库。',
    '',
    '## 意图',
    '',
    '新员工接入后自己读写代码。',
    '',
    '## 方案',
    '',
    '1. 新员工用本人账号加入企业仓库。',
    '',
    '## 验收',
    '',
    '- [ ] 新员工能让 AI 读到自己有权限的仓库内容',
    '- [ ] 改动提交后在自己分支上看得到',
  ].join('\n'),
  ...over,
})

function renderPage(path = '/') {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <Layout>
        <AppRoutes />
      </Layout>
    </MemoryRouter>,
  )
}

describe('首页', () => {
  beforeEach(() => {
    fetchSolutionsMock.mockReset()
  })

  afterEach(() => {
    cleanup()
  })

  it('定位在第一屏，结果陈列验收标准', async () => {
    fetchSolutionsMock.mockResolvedValue([makeSolution()])

    renderPage()

    expect(
      screen.getByRole('heading', { name: '提高团队使用 AI 的协作效率' }),
    ).toBeInTheDocument()
    expect(
      await screen.findByText('全程不需要老员工在旁指点'),
    ).toBeInTheDocument()
    expect(
      screen.getByText('新员工能让 AI 读到自己有权限的仓库内容'),
    ).toBeInTheDocument()
    expect(screen.getByRole('link', { name: '去 Lite 认领方案' })).toHaveAttribute(
      'href',
      'https://lite.consult.quanttide.com',
    )
  })

  it('拉不到给重试，重试后恢复', async () => {
    fetchSolutionsMock
      .mockRejectedValueOnce(new Error('offline'))
      .mockResolvedValueOnce([makeSolution()])

    renderPage()

    expect(
      await screen.findByText(/方案没拉到，检查网络后重试/),
    ).toBeInTheDocument()

    fireEvent.click(screen.getByRole('button', { name: '重新拉取' }))

    expect(
      await screen.findByText('全程不需要老员工在旁指点'),
    ).toBeInTheDocument()
    await waitFor(() => expect(fetchSolutionsMock).toHaveBeenCalledTimes(2))
  })

  it('未知路径回首页', () => {
    fetchSolutionsMock.mockResolvedValue([makeSolution()])

    renderPage('/nope')

    expect(
      screen.getByRole('heading', { name: '提高团队使用 AI 的协作效率' }),
    ).toBeInTheDocument()
  })

  it('导航带 Lite 与 Studio 两个站外入口', () => {
    fetchSolutionsMock.mockResolvedValue([makeSolution()])

    renderPage()

    expect(
      screen.getAllByRole('link', { name: 'Lite' }).length,
    ).toBeGreaterThan(0)
    expect(
      screen.getAllByRole('link', { name: 'Studio' }).length,
    ).toBeGreaterThan(0)
    expect(screen.getByRole('link', { name: '去 Lite 认领方案' })).toHaveAttribute(
      'href',
      'https://lite.consult.quanttide.com',
    )
  })
})
