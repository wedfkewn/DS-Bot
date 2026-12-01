import assert from 'node:assert/strict'
import { test } from 'node:test'
import { app, state } from './helpers/fake-electron.mjs'
import { state as host } from './helpers/fake-host-process.mjs'
import { state as updater } from './helpers/fake-updater.mjs'
import { handOff, startApp, waitFor, window } from './helpers/app-harness.mjs'
import { installHooks } from './helpers/register.mjs'

await installHooks()
Object.defineProperty(process, 'platform', { value: 'linux' })

test('the Arch package leaves updates to the package manager', async (t) => {
  process.env.DS_BOT_PACKAGE_MANAGER = 'arch'
  process.env.DS_BOT_UPDATE_URL = 'data:application/json,%5B%5D'
  t.after(() => {
    delete process.env.DS_BOT_PACKAGE_MANAGER
    delete process.env.DS_BOT_UPDATE_URL
    app.quit()
  })

  await startApp()
  await waitFor(() => window() !== undefined, 'open the window')
  host.release()
  await handOff()

  const win = window()
  const event = { sender: win.webContents, senderFrame: win.webContents.mainFrame }
  assert.equal(await state.ipc.get('ds-bot:app-update-state')(event), null)
  await state.ipc.get('ds-bot:app-update-check')(event)
  assert.equal(updater.checks, 0)
})
