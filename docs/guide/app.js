// The browser boundary keeps unsigned 64-bit values out of JavaScript Number
// and Elm Int. All text and byte arrays crossing it are bounded.
function inspect(api, value) {
	if (!/^[0-9]{1,20}$/.test(value)) throw Error('Invalid decimal')
	const n = BigInt(value)
	if (n > 0xffffffffffffffffn) throw Error('Outside the unsigned range')
	const memory = new Uint8Array(api.memory.buffer, api.buffer(), 10)
	const size = api.encode(n)
	const bytes = [...memory.slice(0,size)]
	const decoded = BigInt.asUintN(64,api.decode(size))
	const leb = [...memory.slice(0,api.uleb(n))]
	const fixed = new Uint8Array(8)
	new DataView(fixed.buffer).setBigUint64(0,n,true)
	const weights = bytes.map((b,i) => String(BigInt(b) << BigInt(Math.max(0,i-1)*8)))
	return {value:String(decoded),bytes,weights,leb,fixed:[...fixed]}
}

function peek(api, {path,note,flag}) {
	if (typeof path !== 'string' || typeof note !== 'string' ||
		!['','--type','--hex','--json'].includes(flag)) throw Error('Invalid peek request')
	const utf8 = new TextEncoder()
	const arg = utf8.encode(path + (flag === '--type' ? '.type' : ''))
	const payload = utf8.encode(note)
	if (arg.length > 256 || payload.length > 4096 || path.includes('\0'))
		return {exit:1,output:'',diagnostic:'Use at most 256 path bytes including any .type suffix and 4,096 file bytes.'}
	const bytes = new Uint8Array(api.memory.buffer, api.arguments(), 4352)
	bytes.set(arg)
	bytes.set(payload,256)
	const exit = api.peek(arg.length,payload.length,flag === '--json',flag === '--hex')
	const read = (ptr,len) => new TextDecoder().decode(new Uint8Array(api.memory.buffer,ptr,len))
	return {exit,output:read(api.output(),api.outputLength()),diagnostic:read(api.errors(),api.errorsLength())}
}

async function loadGuide() {
	const node = document.querySelector('#guide')
	const binary = Uint8Array.from(atob(document.querySelector('#codec').textContent), c => c.charCodeAt(0))
	const {instance} = await WebAssembly.instantiate(binary,{})
	const app = Elm.Main.init({node})
	const reply = data => app.ports.receive.send(data)
	app.ports.send.subscribe(request => {
		const {kind,id} = request
		if (!Number.isSafeInteger(id)) throw Error('Bad request identifier')
		try {
			if (kind === 'length') reply({kind,id,...inspect(instance.exports,request.value)})
			else if (kind === 'peek') reply({kind,id,...peek(instance.exports,request)})
			else throw Error('Unknown guide operation')
		} catch {
			const message = 'Could not run that operation. Check your input and try again.'
			reply(kind === 'peek' ? {kind,id,exit:2,output:'',diagnostic:message} : {kind:'error',id,message})
		}
	})
	await mountTerminal(reply)
}
window.ready = loadGuide().catch(() => {
	const state = document.querySelector('#state')
	if (state) state.textContent = 'Static example. The local codec could not start.'
})
