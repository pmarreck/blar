const q = selector => document.querySelector(selector)
const input = q('#length')
const hex = b => b.toString(16).padStart(2,'0').toUpperCase()
const preset = [...document.querySelectorAll('[data-n]')]
const asHex = bytes => bytes.map(hex).join(' ')
const rows = [...document.querySelectorAll('tbody tr')]

// All values and shifts stay in the unsigned 64-bit domain.
function inspect(api, n) {
	const memory = new Uint8Array(api.memory.buffer, api.buffer(), 10)
	const size = api.encode(n)
	const blip = [...memory.slice(0,size)]
	const value = BigInt.asUintN(64,api.decode(size))
	if (value !== n) throw Error('Round trip failed')
	const leb = [...memory.slice(0,api.uleb(n))]
	const fixed = new Uint8Array(8)
	new DataView(fixed.buffer).setBigUint64(0,n,true)
	return {value, encodings:[blip,leb,[...fixed]]}
}

function showByte(bytes, index) {
	const b = bytes[index]
	const header = index === 0 && bytes.length > 1
	const shift = BigInt(Math.max(0,index-1) * 8)
	q('#role').textContent = 'Byte ' + index + ' · ' +
		(header ? 'Header' : index === 0 ? 'Immediate' : 'Payload')
	q('#bits').textContent = b.toString(2).padStart(8,'0')
	q('#explain').textContent = header
		? '0x' + hex(b) + ' sets the high bit. The low five bits give the payload size (' +
			(b & 31) + ' B). Read the least significant byte first.'
		: index === 0 ? 'The high bit is clear. This one byte holds the entire value, ' + b + '.'
		: '0x' + hex(b) + ' = ' + b + '. Shift left by ' + shift + ' bits to add ' +
			(BigInt(b) << shift) + ' to the decoded length.'
	for (const [i,button] of [...q('#tiles').children].entries())
		button.setAttribute('aria-pressed', i === index)
}

// @big_o {"function":"guide.render","id":"guide_bytes","n":"encoded bytes (1..10 per row)","work":"byte labels","model":"O(n)"}
function render({value, encodings}) {
	const [bytes] = encodings
	q('#tiles').replaceChildren(...bytes.map((byte,i) => {
		const button = document.createElement('button')
		const offset = document.createElement('small')
		if (i === 0 && bytes.length > 1) button.className = 'prefix'
		offset.textContent = '+' + i
		button.append(offset, hex(byte))
		button.setAttribute('aria-label', 'Byte ' + i + ', hex ' + hex(byte))
		button.onclick = () => showByte(bytes,i)
		return button
	}))
	showByte(bytes,0)
	q('#count').textContent = bytes.length + (bytes.length === 1 ? ' byte' : ' bytes')
	q('#decoded').textContent = value.toString()
	q('#match').textContent = 'Round trip verified'
	const best = Math.min(...encodings.map(b => b.length))
	const winners = []
	encodings.forEach((encoded,i) => {
		const row = rows[i]
		row.cells[1].textContent = asHex(encoded)
		row.cells[2].textContent = encoded.length + ' B'
		row.classList.toggle('win', encoded.length === best)
		if (encoded.length === best) winners.push(row.cells[0].textContent)
	})
	q('#verdict').textContent = (winners.length === 3 ? 'All three tie' :
		winners.join(' and ') + (winners.length === 1 ? ' wins' : ' tie')) +
		' at ' + best + (best === 1 ? ' byte' : ' bytes') + ' for ' + value + '.'
	for (const button of preset) button.setAttribute('aria-pressed',button.dataset.n === String(value))
	return asHex(bytes)
}

async function loadGuide() {
	const binary = Uint8Array.from(atob(q('#codec').textContent), c => c.charCodeAt(0))
	const {instance} = await WebAssembly.instantiate(binary,{})
	const run = raw => {
		if (raw.length > 20 || !/^[0-9]+$/.test(raw) || BigInt(raw) > 0xffffffffffffffffn) {
			q('#error').textContent = 'Use 1–20 decimal digits within the range above. Results still show the last valid length.'
			return 'Invalid length. Try 301.'
		}
		const report = inspect(instance.exports, BigInt(raw))
		input.value = raw
		q('#error').textContent = ''
		return render(report)
	}
	const initial = run(input.defaultValue)
	let resetLine = () => {}
	const choose = raw => resetLine(run(raw))
	q('form').onsubmit = event => { event.preventDefault(); choose(input.value) }
	q('#reset').onclick = () => choose(input.defaultValue)
	for (const button of preset) button.onclick = () => choose(button.dataset.n)
	for (const el of document.querySelectorAll('.controls :disabled')) el.disabled = false
	q('#state').hidden = true
	try {
		resetLine = await mountPrompt(q('#tty'), {prompt:'bytes > ', limit:20, submit:run, initial})
	} catch {
		q('#console').hidden = true
		q('#state').hidden = false
		q('#state').textContent = 'Terminal unavailable. The input above still runs WebAssembly locally.'
	}
}
window.ready = loadGuide().catch(() => {
	q('#state').textContent = 'Static example. The local codec could not start.'
})
