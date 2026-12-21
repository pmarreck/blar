import assert from 'node:assert/strict'
import {readFileSync,writeFileSync,mkdtempSync} from 'node:fs'
import {spawnSync} from 'node:child_process'
import {tmpdir} from 'node:os'

const page = readFileSync(process.argv[2]+'/README.html','utf8')
const wasm = page.match(/id="codec"[^>]*>([A-Za-z0-9+/=]+)</)[1]
const {instance:{exports:api}} = await WebAssembly.instantiate(Buffer.from(wasm,'base64'))
const dir = mkdtempSync(tmpdir()+'/blar-peek-')
const file = dir+'/trip.mblar'
const bytes = (ptr,len) => Buffer.from(api.memory.buffer,ptr,len)
const note = Buffer.from('new sample, café\n')
for (const [path,flag] of [
	['[1][0]','--type'],['[1][0][0][pa]',''],['[1][0][1]','--hex'],
	['[1][0][1]',''],['[1].count','--json'],['[abc',''],['[1][45]','--type'],
	['[1][0][1].type','--json']
]) {
	const arg = Buffer.from(path + (flag === '--type' ? '.type' : ''))
	const input = bytes(api.arguments(),4352)
	input.set(arg)
	input.set(note,256)
	const exit = api.peek(arg.length,note.length,flag === '--json',flag === '--hex')
	writeFileSync(file,bytes(api.archiveBytes(),api.archiveLength()))
	const cli = spawnSync(process.env.BLAR,['peek',file,path,...(flag?[flag]:[])])
	assert.equal(exit,cli.status,path)
	assert.deepEqual(bytes(api.output(),api.outputLength()),cli.stdout,path)
	assert.deepEqual(bytes(api.errors(),api.errorsLength()),cli.stderr,path)
}
assert.equal(api.peek(257,0,0,0),1)
assert.equal(api.peek(0,4097,0,0),1)
console.log('Results: 1 passed, 0 failed')
