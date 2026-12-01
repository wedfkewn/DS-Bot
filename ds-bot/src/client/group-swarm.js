import { createElement as h, useEffect, useState } from 'react'
import { t } from './i18n.js'

const PHASE_LABELS = {
  pending: 'Queued', starting: 'Starting', running: 'Running', retrying: 'Retrying',
  completed: 'Completed', failed: 'Failed', aborted: 'Cancelled',
}
const isSettled = worker => ['completed', 'failed', 'aborted'].includes(worker.phase)
const labelFor = phase => t(PHASE_LABELS[phase] ?? 'Unknown')

function SwarmBatch({ batch, roster }) {
  const [filter, setFilter] = useState('all')
  const workers = batch.workers.filter(worker => filter === 'all' || !isSettled(worker))
  const settled = batch.workers.filter(isSettled).length
  const owner = roster.byId[batch.owner]?.name
  return h('div', { className: 'bt-swarm-batch' },
    h('div', { className: 'bt-members-head' },
      h('strong', null, batch.title || t('Swarm')),
      h('span', { className: 'bt-tag' }, labelFor(batch.status))),
    h('div', { className: 'bt-note' }, [owner, batch.route].filter(Boolean).join(' · ')),
    h('progress', { value: settled, max: batch.workers.length || 1, 'aria-label': t('Swarm progress') }),
    h('div', { className: 'bt-members-head' },
      h('span', { className: 'bt-note' }, t('{done} of {total} finished', { done: settled, total: batch.workers.length })),
      h('button', { className: 'bt-soft bt-soft-sm', type: 'button', 'aria-pressed': filter !== 'all',
        onClick: () => setFilter(filter === 'all' ? 'active' : 'all') }, t('Hide finished'))),
    workers.length > 0
      ? h('ul', { className: 'bt-swarm-workers' }, workers.map(worker => h('li', { key: worker.index },
        h('span', null, worker.label),
        h('span', { className: 'bt-tag' }, labelFor(worker.phase)))))
      : h('p', { className: 'bt-note' }, t('No active workers')))
}

export function GroupSwarm({ room, roster, actions }) {
  const [open, setOpen] = useState(false)
  const [snapshot, setSnapshot] = useState(null)
  const [error, setError] = useState(false)
  const [stopping, setStopping] = useState(false)
  useEffect(() => {
    if (!open || typeof actions.roomSwarm !== 'function') return undefined
    let closed = false
    let timer
    async function refresh() {
      try {
        const next = await actions.roomSwarm(room.id)
        if (!closed) { setSnapshot(next); setError(false) }
      } catch {
        if (!closed) setError(true)
      } finally {
        if (!closed) timer = setTimeout(() => void refresh(), 1500)
      }
    }
    void refresh()
    return () => { closed = true; clearTimeout(timer) }
  }, [open, room.id, actions])
  const stopGroup = async (batchId) => {
    setStopping(true)
    try {
      if (await actions.stopRoomWork(room.id, batchId) === false) {
        setSnapshot(current => current && { ...current, batches: current.batches.filter(batch => batch.id !== batchId) })
      }
    } catch (reason) {
      actions.reportError(reason, 'stop')
    } finally {
      setStopping(false)
    }
  }
  const active = !error && snapshot?.batches.find(batch => batch.status === 'running')
  return h('details', { className: 'bt-swarm-panel', onToggle: (event) => {
    if (!event.currentTarget.open) {
      setSnapshot(null)
      setError(false)
    }
    setOpen(event.currentTarget.open)
  } },
    h('summary', { className: 'bt-section-title' }, t('Swarm')),
    !open ? null : h('div', { className: 'bt-swarm-content' },
      error ? h('p', { className: 'bt-note', role: 'status' }, t('Could not refresh swarm status'))
        : snapshot === null ? h('p', { className: 'bt-note' }, t('Loading'))
          : !snapshot.available ? h('p', { className: 'bt-note' }, t('Enable dsh-agent-swarm to see batches here.'))
            : snapshot.batches.length === 0 ? h('p', { className: 'bt-note' }, t('Send /swarm in this group to start a batch.')) : null,
      active && !roster.readOnly ? h('button', {
        type: 'button', className: 'bt-soft bt-soft-sm', disabled: stopping, onClick: () => void stopGroup(active.id),
      }, t('Stop group work')) : null,
      snapshot?.batches.map(batch => h(SwarmBatch, { key: batch.id, batch, roster }))))
}
