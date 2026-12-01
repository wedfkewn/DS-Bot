import { execFileSync } from 'node:child_process'

const repositories = { bot: 'Fei-Craft/DS-Bot', swarm: 'ase-sketch/dsh-agent-swarm' }
const [component, requested, ...extra] = process.argv.slice(2)
if (!Object.hasOwn(repositories, component) || extra.length || requested === '') {
  console.error('Usage: node scripts/official-release.mjs <bot|swarm> [release-tag]')
  process.exit(2)
}
const tagPath = requested === undefined ? 'latest' : `tags/${encodeURIComponent(requested)}`
try {
  const args = ['--silent', '--show-error', '--max-time', '20', '--write-out', '\n%{http_code}']
  const token = process.env.GH_TOKEN || process.env.GITHUB_TOKEN
  if (token && !/^[A-Za-z0-9_-]+$/.test(token)) throw new Error('Invalid GitHub token format.')
  if (token) args.push('--config', '-')
  args.push(`https://api.github.com/repos/${repositories[component]}/releases/${tagPath}`)
  const body = execFileSync('curl', args, {
    encoding: 'utf8',
    ...(token ? { input: `header = "Authorization: Bearer ${token}"\n` } : {}),
  })
  const lastLine = body.lastIndexOf('\n')
  const status = body.slice(lastLine + 1)
  if (status === '404' && requested === undefined) {
    console.error(`No official stable GitHub release found for ${repositories[component]}.`)
    process.exit(3)
  }
  if (status === '403' || status === '429') {
    throw new Error(`Release lookup returned HTTP ${status}. Try again later or set GH_TOKEN for authenticated requests.`)
  }
  if (status !== '200') throw new Error(`Release lookup returned HTTP ${status}.`)
  const release = JSON.parse(body.slice(0, lastLine))
  if (typeof release.tag_name !== 'string' || release.draft !== false || release.prerelease !== false
      || (requested !== undefined && requested !== release.tag_name)) {
    throw new Error('A published, non-prerelease GitHub release is required.')
  }
  execFileSync('git', ['check-ref-format', `refs/tags/${release.tag_name}`], { stdio: 'pipe' })
  console.log(release.tag_name)
} catch (error) {
  console.error(`${repositories[component]}: ${error.message}`)
  process.exit(1)
}
