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
  await page.getByRole('button', { name: '基板' }).waitFor()
  await page.getByRole('tab', { name: '计划' }).click()
  await page.screenshot({ path: 'test-results/pick-library.png', fullPage: false })
  await expect(page.locator('.library-choices')).toBeVisible()
  await expect(page.getByRole('button', { name: '总装' })).toBeVisible()
  await expect(page.getByRole('button', { name: '光元WMS' })).toBeVisible()
  await expect(page.getByRole('button', { name: '光元MES' })).toBeVisible()
  // 空对话不放任务卡。卡由助手写好后再出现。
  await expect(page.locator('.plan-card')).toHaveCount(0)
  await expect(page.getByRole('button', { name: '先开一张空计划' })).toHaveCount(0)

  await page.getByRole('button', { name: '基板' }).click()
  await expect(page.locator('.welcome')).toContainText('任务卡')
  await expect(page.locator('.plan-card')).toHaveCount(0)
  await expect(page.locator('.composer textarea')).toBeEnabled()

  await page.screenshot({ path: 'test-results/plan-mode.png', fullPage: false })
  expect(errors).toEqual([])
})
