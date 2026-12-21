// The shared adapter paints the canvas. Elm owns the editable line and history.
async function mountTerminal(reply) {
	const host = document.querySelector('#tty')
	try {
		await Promise.all([GhosttyWeb.init(),document.fonts.ready])
		const term = new GhosttyWeb.Terminal({
			cols:32, rows:4, fontSize:14, scrollback:0,
			theme:{background:'#0b223a',foreground:'#fff',cursor:'#65efd0',cursorAccent:'#0b223a',yellow:'#ffbd74'}
		})
		const terminal = openGhostty(term,host,{
			rows:4, minCols:16, autoFocus:true, label:'Enter a decimal byte length',
			onData:text => reply({kind:'keys',text:text.slice(0,65)}),
			onPaste:text => reply({kind:'paste',text:text.slice(0,65)}),
			onFit:columns => reply({kind:'resize',columns})
		})
		const draw = () => {
			const {line,result,prefix,columns,row,column} = JSON.parse(host.getAttribute('frame'))
			if (columns !== term.cols) return
			// LineEditor.position counts prompt cells. paint takes an input index.
			const cursor = row*columns + column - prefix.length
			terminal.paint({prefix,text:line,cursor,output:[result]})
		}
		const frames = new MutationObserver(draw)
		frames.observe(host,{attributes:true,attributeFilter:['frame']})
		draw()
		window.addEventListener('pagehide',event => {
			if (event.persisted) return
			frames.disconnect()
			terminal.dispose()
		})
	} catch {
		reply({kind:'unavailable'})
	}
}
