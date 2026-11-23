import { test, expect } from '@playwright/test'
import fs from 'node:fs'
import path from 'node:path'
import { loginAsAdmin } from './helpers/accounts'

const ROOT = path.resolve(process.cwd(), '..')
const CONVERSATIONS = path.join(ROOT, 'super-agent', 'conversations')
const FIXTURE_ID = 'test-archive-fixture'
const FIXTURE_TITLE = '归档功能测试用的临时对话'

test.use({
  channel: 'chrome',
  viewport: { width: 1600, height: 950 },
})

// 测试自己造一条临时对话，不拿真实历史对话开刀。
function writeFixture() {
  fs.mkdirSync(CONVERSATIONS, { recursive: true })
  const record = {
    timestamp: '2026-11-20T10:00:00+08:00',
    mode: 'chat',
    user: FIXTURE_TITLE,
    timeline: [{ kind: 'text', text: '临时内容' }],
  }
  fs.writeFileSync(path.join(CONVERSATIONS, `${FIXTURE_ID}.jsonl`), `${JSON.stringify(record)}\n`, 'utf8')
}

function dropFixture() {
  fs.rmSync(path.join(CONVERSATIONS, `${FIXTURE_ID}.jsonl`), { force: true })
}

test('归档按钮把对话收进历史任务，能再放回来', async ({ page }) => {
  const errors = []
  page.on('pageerror', (error) => errors.push(error.message))
  page.on('console', (message) => {
    if (message.type() === 'error') errors.push(message.text())
  })

  writeFixture()
  try {
    const login = await loginAsAdmin(page)
    expect(login.ok()).toBeTruthy()

    await page.goto('http://127.0.0.1:3000/agent')
    await page.waitForTimeout(1500)

    const entry = page.locator('.rail-list .entry', { hasText: FIXTURE_TITLE })
    await expect(entry).toHaveCount(1)
    const archivedBefore = Number((await page.locator('.rail-foot .count').innerText()).trim())

    // 归档：这条对话从历史对话里消失，计数加一。
    await entry.locator('.entry-act').click()
    await page.waitForTimeout(800)
    await expect(entry).toHaveCount(0)
    await expect(page.locator('.rail-foot .count')).toHaveText(String(archivedBefore + 1))

    // 历史任务里能看到它，还能放回来。
    await page.locator('.rail-foot').click()
    await page.waitForTimeout(500)
    await expect(page.locator('.rail-title')).toHaveText('历史任务')
    const archived = page.locator('.rail-list .entry', { hasText: FIXTURE_TITLE })
    await expect(archived).toHaveCount(1)
    await page.screenshot({ path: 'test-results/conversation-archive.png', fullPage: false })

    await archived.locator('.entry-act').click()
    await page.waitForTimeout(800)
    await expect(page.locator('.rail-foot .count')).toHaveText(String(archivedBefore))

    await page.locator('.rail-foot').click()
    await page.waitForTimeout(500)
    await expect(entry).toHaveCount(1)
    await page.screenshot({ path: 'test-results/conversation-list.png', fullPage: false })
    expect(errors).toEqual([])
  } finally {
    // 收尾：临时对话删掉，归档索引里的记录一并清掉。
    await page.request.delete(`http://127.0.0.1:3000/api/agent/conversations/${FIXTURE_ID}`)
    dropFixture()
  }
})
