import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// 打正式包必须有后端基址：线上产物带着 localhost 兜底发出去，页面只会报 Failed to fetch。
// 在构建这一层拦住，而不是等用户在浏览器里发现。
function requireApiBaseUrl() {
  return {
    name: 'require-api-base-url',
    apply: 'build' as const,
    configResolved(config: { mode: string }) {
      const base = process.env.QTCONSULT_API_BASE_URL
      if (!base || base.trim() === '') {
        throw new Error(
          `缺 QTCONSULT_API_BASE_URL：正式构建必须给后端基址（如 https://api.quanttide.com/qtconsult），` +
            `否则产物会退回 localhost 兜底。当前 mode=${config.mode}`,
        )
      }
    },
  }
}

// 环境变量不带 VITE_ 前缀（仓库约定）：构建期把进程环境映射进 import.meta.env；
// 缺省与未设同义，源码侧退回包内/本地默认
function injectEnv() {
  return {
    name: 'inject-env',
    apply: 'build' as const,
    config() {
      return {
        define: {
          'import.meta.env.QTCONSULT_API_BASE_URL': JSON.stringify(
            process.env.QTCONSULT_API_BASE_URL ?? '',
          ),
          'import.meta.env.QTCONSULT_AUTH_BASE_URL': JSON.stringify(
            process.env.QTCONSULT_AUTH_BASE_URL ?? '',
          ),
        },
      }
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), requireApiBaseUrl(), injectEnv()],
})
