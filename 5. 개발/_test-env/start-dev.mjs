// 미리보기 실행기용: check-env.sh 를 통과해야만 fsn-topic-paywall dev 서버(3000)를 띄운다.
// 실행기가 Desktop 의 셸 스크립트를 직접 실행하지 못해서(macOS 권한) node 로 감싼다.
import { spawnSync, spawn } from 'node:child_process'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const check = spawnSync('/bin/sh', [join(here, 'check-env.sh')], { stdio: 'inherit' })
if (check.status !== 0) {
  console.error('check-env 실패: dev 서버를 띄우지 않는다')
  process.exit(1)
}
const dev = spawn('npm', ['run', 'dev', '--', '-p', '3000'], { cwd: join(here, '..', 'fsn-topic-paywall'), stdio: 'inherit' })
dev.on('exit', (code) => process.exit(code ?? 0))
for (const sig of ['SIGINT', 'SIGTERM']) process.on(sig, () => dev.kill(sig))
