import { useMemo } from 'react'
import {
  BrowserRouter,
  Link,
  Navigate,
  Outlet,
  Route,
  Routes,
  useLocation,
  useNavigate,
} from 'react-router-dom'
import { AuthClient } from 'quanttide-auth'
import { AuthProvider, useAuth } from 'react-quanttide-auth'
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

function AppBar() {
  const { pathname } = useLocation()
  const navigate = useNavigate()
  const { token, info } = useAuth()
  const isDetail = pathname.startsWith('/solutions/')

  return (
    <header className="appBar">
      {isDetail ? (
        <button
          type="button"
          className="appBarBack"
          aria-label="返回"
          onClick={() => {
            if ((window.history.state?.idx ?? 0) > 0) navigate(-1)
            else navigate(ROUTE_PATHS.home)
          }}
        >
          <svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true">
            <path
              d="M15 5l-7 7 7 7"
              fill="none"
              stroke="currentColor"
              strokeWidth="1.8"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          </svg>
        </button>
      ) : (
        <span className="appBarSlot" aria-hidden="true" />
      )}
      <h1 className="appBarTitle">量潮咨询</h1>
      <Link to={ROUTE_PATHS.mine} className="appBarMe" aria-label={token ? '我的' : '登录'}>
        {token ? (
          <span className="appBarAvatar">{(info?.nickname || info?.username || '人')[0]}</span>
        ) : (
          <span className="appBarLoginText">登录</span>
        )}
      </Link>
    </header>
  )
}

function BottomNav() {
  const { pathname } = useLocation()
  const isTab = pathname === ROUTE_PATHS.home || pathname === ROUTE_PATHS.mine
  if (!isTab) return null

  const solutionsActive = pathname === ROUTE_PATHS.home
  const mineActive = pathname === ROUTE_PATHS.mine

  return (
    <nav className="tabBar" aria-label="主导航">
      <Link
        to={ROUTE_PATHS.home}
        className={solutionsActive ? 'tabItem active' : 'tabItem'}
        aria-current={solutionsActive ? 'page' : undefined}
      >
        <span className="tabIcon">
          <svg viewBox="0 0 24 24" aria-hidden="true">
            <path d="M5 4.5h14A1.5 1.5 0 0 1 20.5 6v12a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18V6A1.5 1.5 0 0 1 5 4.5Z" />
            <path d="M7.5 9h9M7.5 12.5h9M7.5 16h5.5" />
          </svg>
        </span>
        <span className="tabLabel">方案</span>
      </Link>
      <Link
        to={ROUTE_PATHS.mine}
        className={mineActive ? 'tabItem active' : 'tabItem'}
        aria-current={mineActive ? 'page' : undefined}
      >
        <span className="tabIcon">
          <svg viewBox="0 0 24 24" aria-hidden="true">
            <path d="M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8Z" />
            <path d="M4.5 20a7.5 7.5 0 0 1 15 0" />
          </svg>
        </span>
        <span className="tabLabel">我的</span>
      </Link>
    </nav>
  )
}

// 外壳：顶部导航 + 底部双导航。Lite 只读方案文档——认领与判定在 Studio，这里没有表单。
export function AppShell() {
  return (
    <div className="liteApp">
      <AppBar />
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
