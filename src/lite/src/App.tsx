import { useMemo } from 'react'
import { BrowserRouter, Link, Navigate, Outlet, Route, Routes, useLocation } from 'react-router-dom'
import { AuthClient } from 'quanttide-auth'
import { AuthProvider } from 'react-quanttide-auth'
import { SolutionsProvider } from './components/SolutionsProvider'
import Home from './pages/Home'
import Mine from './pages/Mine'
import SolutionDetail from './pages/SolutionDetail'
import { ROUTE_PATHS } from './routes'
import './App.css'

// 路由表单独导出，便于测试
export function AppRoutes() {
  return (
    <Routes>
      <Route element={<SolutionsLayout />}>
        <Route path={ROUTE_PATHS.home} element={<Home />} />
        <Route path={ROUTE_PATHS.solutionItem} element={<SolutionDetail />} />
      </Route>
      <Route path={ROUTE_PATHS.mine} element={<Mine />} />
      <Route path="*" element={<Navigate to={ROUTE_PATHS.home} replace />} />
    </Routes>
  )
}

// 方案相关的页共用一份清单；「我的」不经过清单，数据面挂了也能登录看账号
function SolutionsLayout() {
  return (
    <SolutionsProvider>
      <Outlet />
    </SolutionsProvider>
  )
}

function BottomNav() {
  const { pathname } = useLocation()
  const solutionsActive = pathname === ROUTE_PATHS.home || pathname.startsWith('/solutions/')
  const mineActive = pathname === ROUTE_PATHS.mine

  return (
    <nav className="tabBar" aria-label="底部导航">
      <Link
        to={ROUTE_PATHS.home}
        className={solutionsActive ? 'tab tabActive' : 'tab'}
        aria-current={solutionsActive ? 'page' : undefined}
      >
        <svg viewBox="0 0 24 24" aria-hidden="true">
          <path d="M5 4.5h14A1.5 1.5 0 0 1 20.5 6v12a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18V6A1.5 1.5 0 0 1 5 4.5Z" />
          <path d="M7.5 9h9M7.5 12.5h9M7.5 16h5.5" />
        </svg>
        <span>方案</span>
      </Link>
      <Link
        to={ROUTE_PATHS.mine}
        className={mineActive ? 'tab tabActive' : 'tab'}
        aria-current={mineActive ? 'page' : undefined}
      >
        <svg viewBox="0 0 24 24" aria-hidden="true">
          <path d="M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8Z" />
          <path d="M4.5 20a7.5 7.5 0 0 1 15 0" />
        </svg>
        <span>我的</span>
      </Link>
    </nav>
  )
}

// 外壳：底部双导航 + 页面。Lite 只读方案文档——认领与判定在 Studio，这里没有表单。
export function AppShell() {
  return (
    <div className="liteApp">
      <header className="topBar">
        <span className="topBarTitle">量潮咨询</span>
      </header>
      <main className="liteMain">
        <AppRoutes />
      </main>
      <BottomNav />
    </div>
  )
}

function App() {
  const authClient = useMemo(() => {
    const baseUrl = import.meta.env.QTCONSULT_AUTH_BASE_URL?.trim()
    return baseUrl ? new AuthClient({ baseUrl }) : undefined
  }, [])

  return (
    <AuthProvider client={authClient}>
      <BrowserRouter>
        <AppShell />
      </BrowserRouter>
    </AuthProvider>
  )
}

export default App
