import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createRequire } from 'node:module'
import { join } from 'node:path'
import { act, createElement as h } from 'react'
import { GroupSwarm } from '../src/client/group-swarm.js'

const { JSDOM } = createRequire(process.env.DSH_HARNESS
  ? join(process.env.DSH_HARNESS, 'package.json')
  : new URL('../dev/harness/package.json', import.meta.url))('jsdom')

test('the swarm panel reads only its opened group and stops work in that group', async () => {
  const dom = new JSDOM('<div id="root"></div>')
  const previous = { window: globalThis.window, document: globalThis.document, IS_REACT_ACT_ENVIRONMENT: globalThis.IS_REACT_ACT_ENVIRONMENT }
  Object.assign(globalThis, { window: dom.window, document: dom.window.document, IS_REACT_ACT_ENVIRONMENT: true })
  const { createRoot } = await import('react-dom/client')
  const host = dom.window.document.getElementById('root')
  const root = createRoot(host)
  const read = []
  const stopped = []
  const actions = {
    roomSwarm(id) {
      read.push(id)
      return { available: true, batches: [{
        id, title: `Batch ${id}`, owner: 'admin', status: 'running',
        workers: [{ index: 1, label: 'Read docs', phase: 'completed' }, { index: 2, label: 'Summarize tests', phase: 'running' }],
      }] }
    },
    stopRoomWork(id) { stopped.push(id) },
  }
  const mount = id => act(async () => root.render(h(GroupSwarm, { key: id, room: { id }, roster: { byId: { admin: { name: 'Chief' } } }, actions })))
  const open = () => act(async () => {
    host.querySelector('details').open = true
    await new Promise(resolve => setTimeout(resolve, 0))
  })
  try {
    await mount('alpha')
    assert.deepEqual(read, [])
    await open()
    assert.deepEqual(read, ['alpha'])
    assert.equal(host.querySelector('progress').value, 1)
    assert.match(host.textContent, /Batch alpha.*Chief/)
    const button = label => [...host.querySelectorAll('button')].find(node => node.textContent === label)
    await act(async () => button('Hide finished').click())
    assert.doesNotMatch(host.textContent, /Read docs/)
    await act(async () => button('Stop group work').click())
    assert.deepEqual(stopped, ['alpha'])
    await mount('beta')
    assert.doesNotMatch(host.textContent, /Batch alpha/)
    await open()
    assert.deepEqual(read, ['alpha', 'beta'])
  } finally {
    await act(async () => root.unmount())
    dom.window.close()
    Object.assign(globalThis, previous)
  }
})
