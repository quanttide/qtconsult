// 方案详情：槽位与产品分开——方案固定三个槽位与验收标准（来自 provider 契约），
// 产品由企业认领时填。验收判定写服务端，页面按服务端记录渲染，不在本地记结论。
import { useState } from 'react'
import { Link, Navigate, useParams } from 'react-router-dom'
import { useAuth } from 'react-quanttide-auth'
import LoginDialog from '../components/LoginDialog'
import { progressOf, useClaims } from '../components/claimsContext'
import { useSolutions } from '../components/solutionsContext'

export default function SolutionDetail() {
  const { slug } = useParams()
  const { token } = useAuth()
  const { find, solutions } = useSolutions()
  const { claims, claim, mark } = useClaims()
  const [form, setForm] = useState({ org: '', storage: '', compute: '', connector: '' })
  const [busy, setBusy] = useState(false)
  const [notice, setNotice] = useState<string | null>(null)
  const [loginOpen, setLoginOpen] = useState(false)

  const solution = slug ? find(slug) : undefined
  if (!solution) {
    // 契约清单里有别的方案时，未知 slug 回首页；清单为空说明读取出了问题，交给 gate 处理
    if (solutions.length === 0) return <p className="mineHint">方案清单为空。</p>
    return <Navigate to="/" replace />
  }

  const standards = solution.acceptance
  const mine = claims.find((row) => row.solution === solution.slug)
  const { done, passed } = progressOf(mine, standards.length)
  const verdict = passed ? '可交付' : `待验 ${done}/${standards.length}`
  const loggedIn = token !== null

  const onClaim = async () => {
    setNotice(null)
    if (!loggedIn) {
      setLoginOpen(true)
      return
    }
    setBusy(true)
    try {
      await claim({
        solution: solution.slug,
        org: form.org.trim(),
        storage: form.storage.trim(),
        compute: form.compute.trim(),
        connector: form.connector.trim(),
      })
    } catch (err) {
      setNotice(err instanceof Error ? err.message : '认领没成功')
    } finally {
      setBusy(false)
    }
  }

  const onMark = async (criterion: string, next: boolean) => {
    setNotice(null)
    setBusy(true)
    try {
      await mark(solution.slug, criterion, next)
    } catch (err) {
      setNotice(err instanceof Error ? err.message : '判定没保存')
    } finally {
      setBusy(false)
    }
  }

  return (
    <section className="liteCard">
      <Link to="/" className="liteBack">
        ← 解决方案
      </Link>
      <p className="liteTag">solutions/{solution.slug}</p>
      <h1>{solution.name}</h1>
      <p>{solution.problem}</p>
      <div className="liteBadge">{mine ? verdict : '未认领'}</div>
      <p className="liteConclusion">{solution.conclusion}</p>
      <div className="liteModules">
        <span>{solution.slots.storage}</span>
        <span>{solution.slots.compute}</span>
        <span>{solution.slots.connector}</span>
      </div>
      <section className="liteSection">
        <h2>本企业接入</h2>
        {mine ? (
          <dl className="liteDeployment">
            <div>
              <dt>{solution.slots.storage}</dt>
              <dd>{mine.storage}</dd>
            </div>
            <div>
              <dt>{solution.slots.compute}</dt>
              <dd>{mine.compute}</dd>
            </div>
            <div>
              <dt>{solution.slots.connector}</dt>
              <dd>{mine.connector}</dd>
            </div>
          </dl>
        ) : (
          <div className="liteClaimBox">
            <label>
              企业名
              <input
                value={form.org}
                onChange={(event) => setForm({ ...form, org: event.target.value })}
                placeholder="认领这个方案的企业"
              />
            </label>
            <label>
              {solution.slots.storage}
              <input
                value={form.storage}
                onChange={(event) => setForm({ ...form, storage: event.target.value })}
                placeholder="客户已用的文档平台"
              />
            </label>
            <label>
              {solution.slots.compute}
              <input
                value={form.compute}
                onChange={(event) => setForm({ ...form, compute: event.target.value })}
                placeholder="客户的 AI 客户端"
              />
            </label>
            <label>
              {solution.slots.connector}
              <input
                value={form.connector}
                onChange={(event) => setForm({ ...form, connector: event.target.value })}
                placeholder="客户端里的接入器"
              />
            </label>
            <button type="button" onClick={() => void onClaim()} disabled={busy}>
              {loggedIn ? '认领这个方案' : '登录后认领'}
            </button>
          </div>
        )}
        {mine && (
          <p className="mineHint">
            已认领：{mine.org || '未填企业'} · 认领人 {mine.username}
          </p>
        )}
        {notice && <p className="liteError">{notice}</p>}
      </section>
      <section className="liteSection">
        <h2>目标</h2>
        <p className="liteGoal">{solution.goal}</p>
      </section>
      <section className="liteSection">
        <h2>步骤</h2>
        <ol className="liteSteps">
          {solution.steps.map((step) => (
            <li key={step}>{step}</li>
          ))}
        </ol>
      </section>
      <section className="liteSection">
        <h2>验收标准</h2>
        <ul className="liteCheckList">
          {standards.map((item) => {
            const markRow = mine?.marks?.[item.id]
            return (
              <li key={item.id} className="liteCheck">
                <label>
                  <input
                    type="checkbox"
                    checked={Boolean(markRow?.passed)}
                    disabled={!mine || busy}
                    onChange={(event) => void onMark(item.id, event.target.checked)}
                  />
                  {item.standard}
                </label>
                {markRow && (
                  <p className="liteMarkBy">
                    {markRow.by} · {markRow.at}
                  </p>
                )}
              </li>
            )
          })}
        </ul>
        {!mine && <p className="mineHint">认领之后才能逐条判定。</p>}
      </section>
      {solution.source && (
        <a className="liteSource" href={solution.source} target="_blank" rel="noopener">
          咨询档案 →
        </a>
      )}
      {loginOpen && <LoginDialog onClose={() => setLoginOpen(false)} />}
    </section>
  )
}
