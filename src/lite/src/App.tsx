import { BrowserRouter, Link, Navigate, Routes, Route } from 'react-router-dom'
import { AuthProvider } from 'react-quanttide-auth'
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
  return (
    <AuthProvider>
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
