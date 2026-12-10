// 方案详情：标题、一句话描述与 markdown 正文；正文固定需求、意图、方案、验收四段，
// 验收段由判定列表渲染（任务列表条目即标准，判定按原文落服务端 key）。
// 三个槽位名固定，具体产品由企业认领时填——方案侧不写产品名。
import { useState } from 'react'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import { Link, Navigate, useParams } from 'react-router-dom'
import { useAuth } from 'react-quanttide-auth'
import LoginDialog from '../components/LoginDialog'
import { progressOf, useClaims } from '../components/claimsContext'
import { useSolutions } from '../components/solutionsContext'
import { splitContent } from '../services/solutions'

/** 本企业接入的三个槽位名：方案共用，产品由认领时填 */
const SLOTS = [
  { field: 'storage', label: '存储单元', placeholder: '企业已用的代码仓库或文档平台' },
  { field: 'compute', label: '计算单元', placeholder: '企业的 AI 客户端' },
  { field: 'connector', label: '连接器', placeholder: '客户端里的接入器' },
] as const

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

  const { body, criteria } = splitContent(solution.content)
  const mine = claims.find((row) => row.solution === solution.slug)
  const { done, passed } = progressOf(mine, criteria)
  const verdict = passed ? '可交付' : `待验 ${done}/${criteria.length}`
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
      <h1>{solution.title}</h1>
      <p>{solution.description}</p>
      <div className="liteBadge">{mine ? verdict : '未认领'}</div>
      <div className="liteContent">
        <ReactMarkdown remarkPlugins={[remarkGfm]}>{body}</ReactMarkdown>
      </div>
      <section className="liteSection">
        <h2>验收</h2>
        <ul className="liteCheckList">
          {criteria.map((standard) => {
            const markRow = mine?.marks?.[standard]
            return (
              <li key={standard} className="liteCheck">
                <label>
                  <input
                    type="checkbox"
                    checked={Boolean(markRow?.passed)}
                    disabled={!mine || busy}
                    onChange={(event) => void onMark(standard, event.target.checked)}
                  />
                  {standard}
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
      <section className="liteSection">
        <h2>本企业接入</h2>
        {mine ? (
          <dl className="liteDeployment">
            {SLOTS.map((slot) => (
              <div key={slot.field}>
                <dt>{slot.label}</dt>
                <dd>{mine[slot.field]}</dd>
              </div>
            ))}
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
            {SLOTS.map((slot) => (
              <label key={slot.field}>
                {slot.label}
                <input
                  value={form[slot.field]}
                  onChange={(event) => setForm({ ...form, [slot.field]: event.target.value })}
                  placeholder={slot.placeholder}
                />
              </label>
            ))}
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
      {loginOpen && <LoginDialog onClose={() => setLoginOpen(false)} />}
    </section>
  )
}
