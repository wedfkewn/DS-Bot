const phases = new Set(['pending', 'starting', 'running', 'retrying', 'completed', 'failed', 'aborted'])
const batchStates = new Set(['running', 'completed', 'failed', 'aborted'])
const label = (value, max) => typeof value === 'string' ? value.slice(0, max) : ''

export function isGroupSwarmRunning(registry, room, batchId) {
  const batch = registry?.getBatch?.(batchId)
  return batch?.status === 'running' && typeof batch.sessionId === 'string' && batch.sessionId !== ''
    && room.members.some(member => room.sessions?.[member] === batch.sessionId)
}

export function groupSwarmView(registry, room) {
  if (typeof registry?.visibleBatches !== 'function') return { available: false, batches: [] }
  const batches = []
  for (const memberId of room.members) {
    const sessionId = room.sessions?.[memberId]
    if (typeof sessionId !== 'string' || sessionId === '') continue
    for (const batch of registry.visibleBatches(sessionId)) {
      if (batch.sessionId !== sessionId || !batchStates.has(batch.status) || !(batch.members instanceof Map)) continue
      batches.push({
        id: batch.swarmId,
        owner: memberId,
        title: label(batch.description, 200),
        route: label(batch.routeLabel, 120),
        status: batch.status,
        startedAt: batch.startedAt,
        workers: [...batch.members.values()].filter(worker => phases.has(worker.phase))
          .sort((a, b) => a.index - b.index).slice(0, 8)
          .map(worker => ({ index: worker.index, label: label(worker.item, 200), phase: worker.phase })),
      })
    }
  }
  return { available: true, batches: batches.sort((a, b) => b.startedAt - a.startedAt).slice(0, 8) }
}
