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
      <ul className="liteItems">
        {solutions.map((solution) => (
          <li key={solution.name}>
            <Link to={`/solutions/${solution.name}`} className="liteItemLink">
              <h2 className="liteItemTitle">{solution.title}</h2>
              <p className="liteItemDesc">{solution.description}</p>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  )
}
