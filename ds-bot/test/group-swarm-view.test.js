import assert from 'node:assert/strict'
import { test } from 'node:test'
import { groupSwarmView } from '../src/host/group-swarm-view.js'

const room = { members: ['admin', 'worker', 'pending'], sessions: { admin: 'admin-group', worker: 'worker-group', pending: '', removed: 'other' } }

test('group swarm view exposes only current group sessions and display fields', () => {
  const queried = []
  const batchFor = sessionId => ({
    swarmId: sessionId, sessionId, description: 'Review docs', status: 'running',
    startedAt: 1, members: new Map([[2, { index: 2, item: 'B', phase: 'pending', detail: 'secret' }], [1, { index: 1, item: 'A', phase: 'running', agentId: 'hidden' }]]),
  })
  const registry = { visibleBatches(id) { queried.push(id); return id === 'admin-group' ? [batchFor(id), batchFor('other')] : [] } }
  assert.deepEqual(groupSwarmView(registry, room), { available: true, batches: [{
    id: 'admin-group', owner: 'admin', title: 'Review docs', route: '', status: 'running', startedAt: 1,
    workers: [{ index: 1, label: 'A', phase: 'running' }, { index: 2, label: 'B', phase: 'pending' }],
  }] })
  assert.deepEqual(queried, ['admin-group', 'worker-group'])
  assert.deepEqual(groupSwarmView(undefined, room), { available: false, batches: [] })
})
