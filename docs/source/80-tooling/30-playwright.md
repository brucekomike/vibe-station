# playwright — installation, browser cache, and interactive automation

Playwright drives Chromium, Firefox, and WebKit from Node.js or Python. Browser binaries are
stored in a shared per-user cache rather than inside each project's `node_modules/`.

## prerequisites

- **Node.js and npm** (for Node/TypeScript projects, e.g. `/opt/homebrew/bin/node` on macOS).
- Or **Python 3 + pip/uv** (for Python projects).

## installing playwright (node.js)

In a project directory (or a new directory):

```bash
npm init -y
npm install -D @playwright/test
```

Then download the browser binaries:

```bash
# Download all default browsers (Chromium, Firefox, WebKit)
npx playwright install

# Or download Chromium only (smaller, faster)
npx playwright install chromium
```

On Linux/Ubuntu, also install OS-level shared library dependencies:

```bash
npx playwright install-deps chromium
```

Verify the installation:

```bash
npx playwright --version
```

## installing playwright (python)

```bash
pip install playwright
playwright install chromium
```

## browser cache locations

`playwright install` downloads versioned browser directories into a per-user cache:

| platform | cache path |
| --- | --- |
| macOS | `~/Library/Caches/ms-playwright` |
| Linux | `~/.cache/ms-playwright` |
| Windows | `%USERPROFILE%\AppData\Local\ms-playwright` |

Override the cache location with `PLAYWRIGHT_BROWSERS_PATH`:

```bash
PLAYWRIGHT_BROWSERS_PATH=/path/to/browsers npx playwright install chromium
```

## interactive chromium & persistent sessions

To open a visible, interactive Chromium window and save cookies/localStorage on close:

```bash
npx playwright open --save-storage=auth.json https://example.com
```

Or launch with a persistent browser profile via Node.js (`headless: false`) so logins and
storage survive across runs:

```js
import { chromium } from 'playwright';

const context = await chromium.launchPersistentContext('./.pw-profile', {
  headless: false,
  viewport: null,
});
const page = context.pages()[0] || await context.newPage();
await page.goto('https://example.com');

// Keep open until the user closes the browser window
await new Promise((resolve) => context.on('close', resolve));
```

## screenshots, inspection, and interaction

### taking screenshots

```js
// Full-page screenshot
await page.screenshot({ path: 'shot.png', fullPage: true });

// Element-only screenshot
await page.locator('.target-box').screenshot({ path: 'element.png' });
```

### inspecting elements

Use ARIA snapshots for a compact accessibility tree, or locator queries for specific controls:

```js
// Accessibility tree snapshot
const tree = await page.locator('body').ariaSnapshot();

// List visible button labels
const buttons = await page.getByRole('button').allInnerTexts();
```

### clicking, typing, and iframes

Playwright auto-waits for elements to be visible and actionable before interacting:

```js
await page.getByRole('button', { name: 'Sign in' }).click();
await page.getByPlaceholder('Username').fill('alice');
await page.keyboard.press('Enter');
await page.mouse.wheel(0, 600);

// Interacting inside an iframe
const frame = page.frameLocator('iframe#content');
await frame.getByRole('button', { name: 'Next' }).click();
```

### running tests interactively

```bash
npx playwright test --headed   # Watch browser execution
npx playwright test --ui       # Open Playwright UI mode for step-by-step inspection
```
