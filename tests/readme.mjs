import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {existsSync, readFileSync} from 'node:fs'

const read = path => readFileSync(path, 'utf8')
const workflow = read('.github/workflows/flakehub-publish-rolling.yml')
assert.ok(workflow.includes('name: ${{ github.repository }}') &&
	workflow.includes("vars.BLAR_PUBLISH_FLAKEHUB == 'true'"),
	'Pushing blar must not release it as BLIP')

const root = process.argv[2] || 'result'
assert.ok(existsSync(root + '/README.html'), 'Missing interactive README')
const page = read(root + '/README.html')
assert.equal(read(root + '/index.html'),page)
const notice = page.split('Ghostty renderer v1 and LineEditor v1\n')[1]?.split('\nElm\n')[0]
assert.ok(notice,'Missing renderer and LineEditor MIT notice')
assert.equal(createHash('sha256').update(notice).digest('base64'),'Iz258IS7MCPDDBtGWsLOo6GMHKr2vEVcyrMWx/IxYnY=')
assert.match(page.slice(0,12000), /9007199254740993/, 'Show a large exact input before scripts run')
assert.ok(page.includes('porch light on') && page.includes('no-expand-containers'))
const preview = readFileSync(root + '/preview.png')
assert.equal(preview.toString('hex',0,8),'89504e470d0a1a0a')
assert.deepEqual([preview.readUInt32BE(16),preview.readUInt32BE(20)], [1200,630])
assert.ok(!page.includes('@@'))
assert.equal(page.match(/id="frontmatter"/g)?.length, 1)
assert.equal(JSON.parse(page.match(/id="frontmatter">([^<]+)/)[1]).kind, 'guide')
const data = page.match(/id="codec"[^>]*>([A-Za-z0-9+/=]+)</)
assert.ok(data, 'README needs an embedded, offline BLIP codec')
const mod = new WebAssembly.Module(Buffer.from(data[1], 'base64'))
assert.deepEqual(WebAssembly.Module.imports(mod), [])
const api = new WebAssembly.Instance(mod).exports
const bytes = new Uint8Array(api.memory.buffer, api.buffer(), 10)
for (const [n, expected, leb] of [
	[0n, '00', '00'], [127n, '7f', '7f'], [128n, '8180', '8001'],
	[255n, '81ff', 'ff01'], [256n, '820001', '8002'], [301n, '822d01', 'ad02'],
	[9007199254740993n, '8701000000000020', '8180808080808010'],
	[18446744073709551615n, '88ffffffffffffffff', 'ffffffffffffffffff01']
]) {
	const len = api.encode(n)
	assert.equal(Buffer.from(bytes.slice(0, len)).toString('hex'), expected)
	assert.equal(BigInt.asUintN(64, api.decode(len)), n)
	assert.equal(Buffer.from(bytes.slice(0, api.uleb(n))).toString('hex'), leb)
}
// A modified payload must change the decoded result, even with no intervening encode.
bytes.set([0x82, 0x34, 0x12])
assert.equal(api.decode(3), 4660n)
console.log('Results: 1 passed, 0 failed')
