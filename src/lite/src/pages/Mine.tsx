import LoginGate from '../components/LoginGate'

export default function Mine() {
  return (
    <section className="mePage">
      <h1 className="liteHero">我的</h1>
      <p className="liteNote">查看当前登录的账号。</p>
      <LoginGate />
    </section>
  )
}
