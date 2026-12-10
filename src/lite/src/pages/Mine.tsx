// 我的：未登录展示登录卡（点开登录窗），已登录展示账号与我认领的方案。
// 认领名单来自 ClaimProvider，本页只管展示与弹窗。
import { useState } from 'react'
import { useAuth } from 'react-quanttide-auth'
import LoginDialog from '../components/LoginDialog'
import { progressOf, useClaims } from '../components/claimsContext'
import { useSolutions } from '../components/solutionsContext'
import { splitContent } from '../services/solutions'

function Mine() {
  const { token, info, logout } = useAuth()
  const { claims } = useClaims()
  const { find } = useSolutions()
  const [loginOpen, setLoginOpen] = useState(false)

  const loggedIn = token !== null
  const displayName = info?.nickname || info?.username || ''

  return (
    <section>
      {loggedIn ? (
        <div className="liteCard mineCard">
          <p className="mineName">{displayName || '…'}</p>
          <p className="mineHint">用户名：{info?.username || '—'}</p>
          <button type="button" className="liteGhost" onClick={logout}>
            退出登录
          </button>
        </div>
      ) : (
        <div className="liteCard mineCard">
          <p className="mineName">未登录</p>
          <p className="mineHint">登录后才能认领方案、判定验收</p>
          <button type="button" onClick={() => setLoginOpen(true)}>
            登录
          </button>
        </div>
      )}

      <section className="liteSection">
        <h2>我认领的方案</h2>
        {claims.length === 0 ? (
          <p className="mineHint">还没有认领。回到解决方案列表挑一个。</p>
        ) : (
          <ul className="liteCheckList">
            {claims.map((claim) => {
              const solution = find(claim.solution)
              const criteria = solution ? splitContent(solution.content).criteria : []
              const { done, passed } = progressOf(claim, criteria)
              return (
                <li key={claim.solution} className="mineClaim">
                  <p className="mineClaimTitle">{solution?.title ?? claim.solution}</p>
                  <p className="mineHint">
                    {claim.org || '未填企业'} · {claim.storage} / {claim.compute} / {claim.connector}
                  </p>
                  <p className={passed ? 'mineVerdict passed' : 'mineVerdict'}>
                    {passed ? '可交付' : `待验 ${done}/${criteria.length}`}
                  </p>
                </li>
              )
            })}
          </ul>
        )}
      </section>

      {loginOpen && <LoginDialog onClose={() => setLoginOpen(false)} />}
    </section>
  )
}

export default Mine
