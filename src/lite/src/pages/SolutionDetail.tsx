// 方案详情：标题、一句话描述与 markdown 正文；正文固定需求、意图、方案、验收四段。
// 只读——认领与验收判定在 Studio 做，这里不摆表单。
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import { Link, Navigate, useParams } from 'react-router-dom'
import { useSolutions } from '../components/solutionsContext'
import { splitContent } from '../services/solutions'

export default function SolutionDetail() {
  const { name } = useParams()
  const { find, solutions } = useSolutions()

  const solution = name ? find(name) : undefined
  if (!solution) {
    // 契约清单里有别的方案时，未知 name 回首页；清单为空说明读取出了问题，交给 gate 处理
    if (solutions.length === 0) return <p className="liteMuted">方案清单为空。</p>
    return <Navigate to="/" replace />
  }

  const { body, criteria } = splitContent(solution.content)

  return (
    <article className="liteDoc">
      <Link to="/" className="liteBack">
        ← 解决方案
      </Link>
      <h1 className="liteDocTitle">{solution.title}</h1>
      <p className="liteDocLead">{solution.description}</p>
      <div className="markdown">
        <ReactMarkdown remarkPlugins={[remarkGfm]}>{body}</ReactMarkdown>
      </div>
      {criteria.length > 0 && (
        <section className="liteSection">
          <h2 className="liteSectionHead">验收</h2>
          <ul className="liteStandards">
            {criteria.map((standard) => (
              <li key={standard}>{standard}</li>
            ))}
          </ul>
        </section>
      )}
    </article>
  )
}
