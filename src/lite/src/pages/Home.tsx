import { Link } from 'react-router-dom'
import { useSolutions } from '../components/solutionsContext'

export default function Home() {
  const { solutions } = useSolutions()

  return (
    <section className="liteList">
      <h1 className="liteHero">解决方案</h1>
      <p className="liteNote">
        量潮咨询在做的方案，一篇文档写清：要解决什么、怎么做、怎么算做完。
      </p>
      <div className="grid">
        {solutions.map((solution) => (
          <article key={solution.id} className="card">
            <Link
              to={`/solutions/${solution.name}`}
              className="cardButton"
              aria-label={`查看 ${solution.title}`}
            >
              <span className="cardTitle">{solution.title}</span>
              <span className="description">{solution.description}</span>
              <span className="cardMore">查看详情 ›</span>
            </Link>
          </article>
        ))}
      </div>
    </section>
  )
}
