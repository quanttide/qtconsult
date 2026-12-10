import { Link } from 'react-router-dom'
import { useClaims } from '../components/claimsContext'
import { useSolutions } from '../components/solutionsContext'

export default function Home() {
  const { claimed } = useClaims()
  const { solutions } = useSolutions()

  return (
    <section className="liteList">
      <h1>解决方案</h1>
      <p className="liteNote">在研发中的咨询方案，按打包单元上架；点进去看结论、步骤与验收标准。</p>
      <ul>
        {solutions.map((s) => (
          <li key={s.slug} className="liteItem">
            <Link to={`/solutions/${s.slug}`}>
              <h2>{s.title}</h2>
              <p>{s.description}</p>
              {claimed.includes(s.slug) && <p className="liteItemTag">已认领</p>}
            </Link>
          </li>
        ))}
      </ul>
    </section>
  )
}
