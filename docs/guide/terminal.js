// Single-line, bounded terminal adapter. Paste is atomic, including errors.
async function mountPrompt(host, {prompt, limit, submit, initial}) {
	await GhosttyWeb.init()
	const term = new GhosttyWeb.Terminal({
		cols:32, rows:3, fontSize:14, scrollback:0,
		fontFamily:'"Berkeley Mono",monospace',
		theme:{background:'#0b223a', foreground:'#fff', cursor:'#65efd0', yellow:'#ffbd74'}
	})
	host.parentElement.hidden = false
	// ghostty-web opens with focus (and schedules a second focus).
	// Replace just that initial call, before the keyboard can appear.
	const focus = term.focus
	term.focus = () => {}
	term.open(host)
	term.focus = focus
	// Ghostty can route keyboard input through the host or its textarea.
	const syncCursor = () => {
		term.options.cursorBlink = document.hasFocus() && host.matches(':focus-within')
	}
	host.addEventListener('focusin', syncCursor)
	host.addEventListener('focusout', syncCursor)
	window.addEventListener('focus', syncCursor)
	window.addEventListener('blur', syncCursor)
	syncCursor()
	let line = '', result = initial, overflow = false
	const draw = () => term.write('\x1b[2J\x1b[H' + result + '\r\n\x1b[33m' + prompt + '\x1b[0m' + line)
	const reset = message => { line = ''; overflow = false; result = message; draw() }
	// @big_o {"function":"prompt.input","id":"prompt_line","n":"characters up to limit+2","work":"key visits","model":"O(n)"}
	term.onData(data => {
		if (overflow) {
			if (/[\r\n\x03\x15]/.test(data.slice(0,limit+2))) reset('Ready for a new length.')
			return
		}
		if (data.length > limit + 2) return reset('Too long. Try a shorter line.')
		if (data === '\x7f' || data === '\b') line = line.slice(0,-1)
		else if (data === '\x03' || data === '\x15') line = ''
		else {
			const value = data.replace(/\r?\n$|\r$/, '')
			if (/[^ -~]/.test(value)) return reset('One line at a time.')
			if (line.length + value.length > limit) {
				reset('Too long. Enter to clear.')
				overflow = data === value
				return
			}
			line += value
			if (data !== value) return reset(submit(line))
		}
		draw()
	})
	const resize = () => {
		term.resize(Math.max(16, Math.floor(host.clientWidth / 9)), 4)
		draw()
	}
	resize()
	new ResizeObserver(resize).observe(host)
	if (matchMedia('(min-width: 881px) and (not (pointer: coarse))').matches &&
		!location.hash && document.activeElement === document.body) {
		host.focus({preventScroll:true})
	}
	return reset
}
