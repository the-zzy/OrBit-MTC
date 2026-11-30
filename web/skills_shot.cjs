const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const payload = fs.readFileSync(path.join(__dirname, '..', 'var', 'skills.json'), 'utf-8');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1700, height: 1100 } });

  await page.route('**/api/session', (route) =>
    route.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify({ authenticated: true, role: 'admin' }) }));
  await page.route('**/api/workbench', (route) =>
    route.fulfill({ status: 200, contentType: 'application/json', body: payload }));

  await page.goto('http://127.0.0.1:3000/skills', { waitUntil: 'networkidle' });
  await page.waitForSelector('.lane', { timeout: 15000 });
  await page.waitForTimeout(800);

  console.log('LANES', await page.locator('.lane').count());
  console.log('CARDS', await page.locator('.station').count());
  console.log('WIRES_DEFAULT', await page.locator('.wire').count());
  await page.screenshot({ path: path.join(__dirname, '..', 'var', 'shot_default.png'), fullPage: true });

  // 点第三层的一张卡，看它的关系展开
  await page.locator('.station', { hasText: 'dev-api-interface' }).first().click();
  await page.waitForTimeout(600);
  console.log('WIRES_FOCUSED', await page.locator('.wire').count());
  await page.screenshot({ path: path.join(__dirname, '..', 'var', 'shot_focus.png'), fullPage: true });

  await browser.close();
})();
