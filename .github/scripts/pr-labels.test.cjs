const test = require('node:test')
const assert = require('node:assert/strict')
const { labelsFor, classify } = require('./pr-labels.cjs')

test('a change can affect several areas', () => {
  const paths = ['dbmodel/patch.sql', 'giswater_admin/main.py', 'core/ui/form.ui', '.github/workflows/test.yml']
  assert.deepEqual(labelsFor('fix(dbmodel)!: upgrade', paths), new Set(['sql', 'python', 'cli', 'ui', 'ci', 'bug']))
})

test('handle backports and legacy titles without inferring release decisions', () => {
  assert.deepEqual([...labelsFor('[Backport release/4.17] feat(ui): edit', [])], ['feature'])
  assert.deepEqual([...labelsFor('Fix/resize', [])], ['bug'])
  assert.deepEqual([...labelsFor('Feature/add', [])], ['feature'])
  for (const title of ['no-backport: skip', 'backport release/4.17', 'constructor: x', 'unstructured']) {
    assert.equal(labelsFor(title, []).size, 0)
  }
})

test('manual sweep updates only stale bot labels and preserves manual decisions', async () => {
  const writes = []
  const labels = ['bug', 'ui', 'sql', 'backport release/4.17', 'no-backport'].map(name => ({ name }))
  const events = labels.map(label => ({ event: 'labeled', label, actor: { login: 'github-actions[bot]' } }))
  events.push({ event: 'labeled', label: { name: 'ui' }, actor: { login: 'maintainer' } })
  const pr = { title: 'chore: clean', state: 'open', changed_files: 1, labels }
  const github = {
    rest: {
      pulls: { get: async () => ({ data: pr }), list: [{ number: 7 }], listFiles: [{ filename: 'a.sql' }] },
      issues: {
        listEvents: events,
        addLabels: async ({ labels }) => writes.push(labels),
        removeLabel: async ({ name }) => writes.push(name),
      },
    },
    paginate: async rows => rows,
  }
  await classify(github, {})
  assert.deepEqual(writes, [['chore'], 'bug'])
  writes.length = 0
  pr.changed_files = 3001
  pr.labels.push({ name: 'chore' })
  await classify(github, {}, 7)
  assert.deepEqual(writes, [])
})
