import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// 打正式包必须有后端基址：线上产物带着 localhost 兜底发出去，页面只会报 Failed to fetch。
// 在构建这一层拦住，而不是等用户在浏览器里发现。
function requireApiBaseUrl() {
  return {
    name: 'require-api-base-url',
    apply: 'build' as const,
    configResolved(config: { mode: string }) {
      const base = process.env.VITE_QTCONSULT_API_BASE_URL
      if (!base || base.trim() === '') {
        throw new Error(
          `缺 VITE_QTCONSULT_API_BASE_URL：正式构建必须给后端基址（如 https://api.quanttide.com/qtconsult），` +
            `否则产物会退回 localhost 兜底。当前 mode=${config.mode}`,
        )
      }
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), requireApiBaseUrl()],
})
