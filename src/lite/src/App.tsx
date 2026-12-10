import { useMemo } from 'react'
import { BrowserRouter, Link, Navigate, Routes, Route } from 'react-router-dom'
import { AuthProvider } from 'react-quanttide-auth'
import { AuthClient } from 'quanttide-auth'
import { ClaimProvider } from './components/ClaimProvider'
import { SolutionsProvider } from './components/SolutionsProvider'
import Home from './pages/Home'
import SolutionDetail from './pages/SolutionDetail'
import Mine from './pages/Mine'
import { ROUTE_PATHS } from './routes'
import './App.css'

// 路由表单独导出，便于测试
export function AppRoutes() {
  return (
    <Routes>
      <Route path={ROUTE_PATHS.home} element={<Home />} />
      <Route path={ROUTE_PATHS.solutionItem} element={<SolutionDetail />} />
      <Route path={ROUTE_PATHS.mine} element={<Mine />} />
      <Route path="*" element={<Navigate to={ROUTE_PATHS.home} replace />} />
    </Routes>
  )
}

// 外壳：品牌顶栏 + 页面；登录态与认领名单各包一次，页面只读
function App() {
  // 身份云基址构建时注入（无前缀命名），空串与未设同义退回包内默认；
  // 不走包内 VITE_ 环境变量读法，那条路在构建产物里拿不到无前缀变量
  const authClient = useMemo(() => {
    const baseUrl = import.meta.env.QTCONSULT_AUTH_BASE_URL
    return new AuthClient(baseUrl && baseUrl.trim() !== '' ? { baseUrl } : {})
  }, [])

  return (
    <AuthProvider client={authClient}>
      <BrowserRouter>
        <SolutionsProvider>
          <ClaimProvider>
            <div className="liteApp">
              <header className="liteHeader">
                <Link to={ROUTE_PATHS.home} className="liteBrand">
                  量潮咨询 Lite
                </Link>
                <Link to={ROUTE_PATHS.mine} className="liteFeedbackLink">
                  我的
                </Link>
              </header>
              <main className="liteMain">
                <AppRoutes />
              </main>
            </div>
          </ClaimProvider>
        </SolutionsProvider>
      </BrowserRouter>
    </AuthProvider>
  )
}

export default App
