import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// 环境变量不带 VITE_ 前缀（仓库约定）：构建期把进程环境映射进 import.meta.env；
// 缺省与未设同义，源码侧退回 localhost 兜底。
function injectEnv() {
  return {
    name: 'inject-env',
    apply: 'build' as const,
    config() {
      return {
        define: {
          'import.meta.env.QTCLOUD_CONSULT_PROVIDER_URL': JSON.stringify(
            process.env.QTCLOUD_CONSULT_PROVIDER_URL ?? '',
          ),
        },
      }
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), injectEnv()],
})
