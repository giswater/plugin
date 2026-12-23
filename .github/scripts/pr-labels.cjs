const areas = {
  sql: /\.sql$/i,
  python: /\.py$/i,
  ui: /^(core\/ui|icons)\/|\.(ui|qss)$/i,
  cli: /^(giswater_admin\/|test\/cli\/|pyproject\.toml$)/,
  ci: /^\.github\/(workflows|actions|scripts)\//,
  i18n: /(^|\/)i18n\//,
}

const types = new Map(Object.entries({
  fix: 'bug', feat: 'feature', feature: 'feature', refactor: 'refactor',
  chore: 'chore', docs: 'docs', test: 'test', ci: 'ci', contract: 'contract',
  build: 'build', perf: 'perf', revert: 'revert', style: 'style',
}))
const managed = new Set([...Object.keys(areas), ...types.values()])

function labelsFor(title, paths) {
  const labels = new Set()
  for (const [area, pattern] of Object.entries(areas)) {
    if (paths.some(path => pattern.test(path))) labels.add(area)
  }
  // Also recognize the backport bot's prefix and older titles like Fix/description.
  const match = title.trim().match(/^(?:\[backport release\/\d+\.\d+\]\s*)?([a-z]+)(?:\([^)]+\))?!?[:/]/i)
  const type = types.get(match?.[1].toLowerCase())
  if (type) labels.add(type)
  return labels
}

async function labelPull(github, repo, number) {
  const { pulls, issues } = github.rest
  const params = { ...repo, pull_number: number }
  const { data: pr } = await pulls.get(params)
  if (pr.state !== 'open') return
  const files = await github.paginate(pulls.listFiles, { ...params, per_page: 100 })
  const wanted = labelsFor(pr.title, files.map(file => file.filename))
  const current = pr.labels.map(label => label.name)
  const add = [...wanted].filter(name => !current.includes(name))
  const issue = { ...repo, issue_number: number }
  if (add.length) await issues.addLabels({ ...issue, labels: add })

  // Never infer removals from a truncated file list or replace the full label set.
  const stale = current.filter(name => managed.has(name) && !wanted.has(name))
  if (!stale.length || files.length !== pr.changed_files) return
  const events = await github.paginate(issues.listEvents, { ...issue, per_page: 100 })
  for (const name of stale) {
    const last = events.findLast(e => e.event === 'labeled' && e.label?.name === name)
    if (last?.actor?.login === 'github-actions[bot]') {
      await issues.removeLabel({ ...issue, name })
    }
  }
}

async function classify(github, repo, number) {
  if (number) return labelPull(github, repo, number)
  // Manual workflow runs classify the existing backlog.
  const open = await github.paginate(github.rest.pulls.list, { ...repo, state: 'open', per_page: 100 })
  for (const pr of open) await labelPull(github, repo, pr.number)
}

module.exports = { labelsFor, classify }
