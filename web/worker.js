import { review } from './analysis.mjs'

self.onmessage = ({ data: { base, head, locale, strict } }) => {
  try {
    self.postMessage(JSON.parse(review(base, head, locale, strict)))
  } catch {
    self.postMessage({ error: '分析器运行失败，请减少文件大小或重试。' })
  }
}
