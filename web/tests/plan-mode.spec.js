import { test, expect } from '@playwright/test'
import { loginAsAdmin } from './helpers/accounts'

test.use({
  channel: 'chrome',
  viewport: { width: 1600, height: 950 },
})

test('plan mode shows the plan panel and keeps it editable', async ({ page }) => {
  const errors = []
  page.on('pageerror', (error) => errors.push(error.message))
  page.on('console', (message) => {
    if (message.type() === 'error') errors.push(message.text())
  })

  const login = await loginAsAdmin(page)
  expect(login.ok()).toBeTruthy()

  await page.goto('http://127.0.0.1:3000/agent')
  await page.waitForTimeout(1500)

  await page.getByRole('tab', { name: '计划' }).click()
  await page.waitForTimeout(800)
  await expect(page.locator('.plan-card')).toBeVisible()
  // 计划卡在对话流里，不另占一栏。
  await expect(page.locator('.agent-page')).not.toHaveClass(/planning/)
  await expect(page.locator('.feed .plan-card')).toBeVisible()

  await page.locator('.plan-card .head .ghost').first().click()
  await page.waitForTimeout(800)
  await expect(page.locator('.plan-card .field input').first()).toBeVisible()

  await page.screenshot({ path: 'test-results/plan-mode.png', fullPage: false })
  expect(errors).toEqual([])

  // 测试建的计划不留着。
  const plans = await page.evaluate(async () => {
    const response = await fetch('/api/agent/plans')
    return response.ok ? (await response.json()).plans : []
  })
  for (const item of plans) {
    await page.request.delete(`http://127.0.0.1:3000/api/agent/plans/${item.id}`)
  }
})
