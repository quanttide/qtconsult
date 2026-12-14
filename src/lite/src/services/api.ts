// 后端基址的唯一来源：qtcloud-consult 数据面地址，构建时注入。
const injected: string | undefined = import.meta.env.QTCLOUD_CONSULT_PROVIDER_URL

// 空串与未设同义：缺配置时退回本地开发地址，而不是拼出相对路径
export const API_BASE_URL: string =
  injected && injected.trim() !== '' ? injected : 'http://localhost:8080'
