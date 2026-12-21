// Ghostty owns the canvas and keyboard. Elm owns all editable state.
async function mountTerminal(reply) {
	const host = document.querySelector('#tty')
	try {
		await Promise.all([GhosttyWeb.init(),document.fonts.ready])
		const term = new GhosttyWeb.Terminal({
			cols:32, rows:4, fontSize:14, scrollback:0,
			fontFamily:getComputedStyle(host).getPropertyValue('--mono'),
			theme:{background:'#0b223a',foreground:'#fff',cursor:'#65efd0',yellow:'#ffbd74'}
		})
		// Ghostty 0.4 requests focus during open, even on touch devices.
		const focus = term.focus
		term.focus = () => {}
		try { term.open(host) } finally { term.focus = focus }

		const listeners = new AbortController()
		const listen = (target,event,handler,capture=false) =>
			target.addEventListener(event,handler,{capture,signal:listeners.signal})
		const reduced = matchMedia('(prefers-reduced-motion: reduce)')
		const sync = () => {
			term.options.cursorBlink = !reduced.matches && !document.hidden &&
				document.hasFocus() && host.matches(':focus-within')
		}
		for (const event of ['focusin','focusout']) listen(host,event,sync)
		for (const event of ['focus','blur']) listen(window,event,sync)
		listen(document,'visibilitychange',sync)
		listen(reduced,'change',sync)
		sync()

		const keyboard = term.onData(text => reply({kind:'keys',text:text.slice(0,65)}))
		// Intercept before Ghostty turns a pasted newline into a keystroke.
		listen(host,'paste',event => {
			event.stopImmediatePropagation()
			event.preventDefault()
			const text = event.clipboardData?.getData('text/plain') ?? ''
			reply({kind:'paste',text:text.slice(0,65)})
		},true)

		const canvas = host.querySelector('canvas')
		const cellWidth = canvas.getBoundingClientRect().width / term.cols
		const draw = () => {
			const {line,result,prefix,columns,row,column} = JSON.parse(host.getAttribute('frame'))
			if (columns !== term.cols) return
			const first = Math.max(1,Math.ceil(result.length / columns))
			const move = (y,x) => '\x1b[' + (y+1) + ';' + (x+1) + 'H'
			term.write('\x1b[2J\x1b[H' + result + move(first,0) +
				'\x1b[33m' + prefix + '\x1b[0m' + line + move(first+row,column))
		}
		const fit = () => {
			const columns = Math.max(16,Math.floor(host.clientWidth / cellWidth))
			if (columns !== term.cols) {
				term.resize(columns,4)
				reply({kind:'resize',columns})
			}
			draw()
		}
		const frames = new MutationObserver(draw)
		frames.observe(host,{attributes:true,attributeFilter:['frame']})
		const resize = new ResizeObserver(fit)
		resize.observe(host)
		fit()
		listen(window,'pagehide',event => {
			if (event.persisted) return
			listeners.abort()
			frames.disconnect()
			resize.disconnect()
			keyboard.dispose()
			term.dispose()
		})
		if (matchMedia('(min-width: 881px) and (not (pointer: coarse))').matches &&
			!location.hash && document.activeElement === document.body) {
			host.focus({preventScroll:true})
		}
	} catch {
		reply({kind:'unavailable'})
	}
}
