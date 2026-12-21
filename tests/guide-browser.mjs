// Run against a single local HTML file or the public URL. Chromium speaks
// DevTools over a pipe, without an open debugging port or shared profile.
import {spawn} from 'node:child_process'
import {mkdtempSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {pathToFileURL} from 'node:url'
import assert from 'node:assert/strict'

const {verifyRenderer} = await import(process.env.BLAR_RENDERER_CHECK)
const [location, capture] = process.argv.slice(2)
const url = location.startsWith('https:') ? location : pathToFileURL(location).href
const browser = spawn('chromium', ['--headless','--disable-gpu','--no-first-run',
	'--disable-background-networking','--remote-debugging-pipe',
	'--user-data-dir='+mkdtempSync(tmpdir()+'/blar-browser-'),'about:blank'],
	{stdio:['ignore','ignore','inherit','pipe','pipe']})
let id = 0, buf = '', sessionId, onLoad
const callbacks = new Map()
const errors = []
browser.stdio[4].setEncoding('utf8').on('data',chunk => {
	buf += chunk
	let end
	while ((end = buf.indexOf('\0')) !== -1) {
		const message = JSON.parse(buf.slice(0,end))
		buf = buf.slice(end+1)
		if (message.method === 'Page.loadEventFired') onLoad?.()
		if (message.method === 'Runtime.exceptionThrown') errors.push(message.params.exceptionDetails)
		if (message.method === 'Runtime.consoleAPICalled' && message.params.type === 'error') errors.push(message.params.args)
		callbacks.get(message.id)?.(message)
		callbacks.delete(message.id)
	}
})
const send = (method,params={}) => new Promise((resolve,reject) => {
	callbacks.set(++id,m => m.error ? reject(Error(m.error.message)) : resolve(m.result))
	browser.stdio[3].write(JSON.stringify({id,method,params,sessionId})+'\0')
})
const evaluate = async expression => {
	const r = await send('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true})
	if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text)
	return r.result.value
}
const check = async (expr, expected=true) => assert.deepEqual(await evaluate(expr),expected,expr)
// Wait for an Elm port response or a DOM patch, then allow the renderer
// to paint the corresponding frame. Never reissue an input event.
const until = async expr => {
	await evaluate(`new Promise((resolve,reject) => {
		let remaining = 180
		const frame = () => {
			if (${expr}) return requestAnimationFrame(()=>resolve(true))
			if (--remaining === 0) return reject(Error(${JSON.stringify('Missing state: '+expr)}))
			requestAnimationFrame(frame)
		}
		frame()
	})`)
}
const fill = (selector,value) => evaluate(`(() => {
	const field = q(${JSON.stringify(selector)})
	field.value = ${JSON.stringify(value)}
	field.dispatchEvent(new Event("input",{bubbles:true}))
})()`)
const key = async text => {
	const key = text === '\r' ? 'Enter' : text
	const code = /^[0-9]$/.test(key) ? 'Digit'+key : key
	await send('Input.dispatchKeyEvent',{type:'keyDown',key,code,text:text.length===1?text:''})
	await send('Input.dispatchKeyEvent',{type:'keyUp',key})
}
// Control the renderer clock without advancing the browser's animation
// frames or introducing test hooks into the public guide.
function controlPulse() {
	let time = 0
	performance.now = () => time
	window.cursorFrames = async (count = 5) => {
		const canvas = document.querySelector('#tty canvas')
		const frames = []
		const ctx = canvas.getContext('2d')
		// Locate the block in the initial blank input, independent of wrapping.
		const pixels = ctx.getImageData(0,0,canvas.width,canvas.height).data
		let index = -1
		for (let p=0;p<pixels.length;p+=4) {
			if (pixels[p]===101 && pixels[p+1]===239 && pixels[p+2]===208) {
				index = p/4
				break
			}
		}
		if (index >= 0) window.sampleCell = [index%canvas.width+3,Math.floor(index/canvas.width)+3]
		for (let i=0;i<count;i++) {
			if (i) time += 250
			await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)))
			const color = ctx.getImageData(...window.sampleCell,1,1).data
			const matches = rgb => rgb.every((c,j) => Math.abs(color[j]-c)<=1)
			frames.push(matches([101,239,208]) ? 'solid' : matches([11,34,58]) ? 'bare' :
				matches([56,136.5,133]) ? 'half' : [...color])
		}
		return frames
	}
}
const pulsing = ['solid','half','bare','half','solid'], steady = Array(5).fill('solid')
async function checkCursor(autofocus) {
	const transparent = 'rgba(0, 0, 0, 0)'
	const state = await evaluate(`({
		host: getComputedStyle(q("#tty")).caretColor,
		keyboard: getComputedStyle(q("#tty textarea")).caretColor
	})`)
	await until('JSON.parse(q("#tty").getAttribute("frame")).result.startsWith("87 01")')
	state.frames = await evaluate('cursorFrames()')
	assert.deepEqual(state, {host:transparent, keyboard:transparent, frames:autofocus ? pulsing : steady})
	await check('Array.from(q("#tty").querySelectorAll("[contenteditable]")).every(el => getComputedStyle(el).caretColor === "rgba(0, 0, 0, 0)")')
	assert.notEqual(await evaluate('getComputedStyle(input).caretColor'),transparent)
	await evaluate('q("#tty textarea").focus({preventScroll:true})')
	await check('q("#tty textarea") === document.activeElement')
	// Move focus away during the dark phase. Blur must restore a visible block.
	await check('cursorFrames(3)',pulsing.slice(0,3))
	await evaluate('input.focus({preventScroll:true})')
	await check('cursorFrames()',steady)
	await evaluate('q("#tty").focus({preventScroll:true})')
	await check('cursorFrames()',pulsing)
	// Simulate losing the active window while the host retains DOM focus.
	await evaluate('document.hasFocus = () => false; window.dispatchEvent(new Event("blur"))')
	await check('cursorFrames()',steady)
	await evaluate('delete document.hasFocus; window.dispatchEvent(new Event("focus"))')
	await check('cursorFrames()',pulsing)
	await evaluate('Object.defineProperty(document,"hidden",{value:true,configurable:true});document.dispatchEvent(new Event("visibilitychange"))')
	await check('cursorFrames()',steady)
	await evaluate('delete document.hidden;document.dispatchEvent(new Event("visibilitychange"))')
	await check('cursorFrames()',pulsing)
	await send('Emulation.setEmulatedMedia',{features:[{name:'prefers-reduced-motion',value:'reduce'}]})
	await until('matchMedia("(prefers-reduced-motion: reduce)").matches')
	await check('cursorFrames()',steady)
	await send('Emulation.setEmulatedMedia',{features:[]})
	await until('!matchMedia("(prefers-reduced-motion: reduce)").matches')
	await check('cursorFrames()',pulsing)
}
async function checkSelection() {
	// Keep the clipboard private to this tab. Exercise Ghostty's own hit
	// testing and copy-on-select behavior with a real drag on the canvas.
	const {x,y,initial} = await evaluate(`(async () => {
		Object.defineProperty(navigator,'clipboard',{
			value:{writeText:async text => { window.copied = text }}
		})
		const canvas = q('#tty canvas')
		canvas.scrollIntoView({block:'start'})
		await new Promise(requestAnimationFrame)
		const rect = canvas.getBoundingClientRect()
		return {x:rect.left+3, y:rect.top+7, initial:scrollY}
	})()`)
	assert.ok(initial > 0)
	const scroll = []
	for (const [type,dx] of [['mousePressed',0],['mouseMoved',55],['mouseReleased',55]]) {
		await send('Input.dispatchMouseEvent',{type,x:x+dx,y,button:'left',
			buttons:type==='mouseReleased'?0:1,clickCount:1})
		scroll.push(await evaluate('scrollY'))
	}
	assert.deepEqual({scroll, copied:await evaluate('window.copied')},
		{scroll:[initial,initial,initial], copied:'87 01 0'})
}
async function checkEditor() {
	// Infer the cell from the painted pixels, separately from Elm's position.
	await evaluate(`window.block = () => {
		const canvas=q('#tty canvas'), ctx=canvas.getContext('2d')
		const {width,height}=canvas
		const data=ctx.getImageData(0,0,width,height).data
		let left=width, right=-1, top=height
		for(let i=0;i<data.length;i+=4) {
			if(data[i]===101 && data[i+1]===239 && data[i+2]===208) {
				left=Math.min(left,(i/4)%width)
				right=Math.max(right,(i/4)%width)
				top=Math.min(top,Math.floor(i/4/width))
			}
		}
		return right<0 ? null : [left/(right-left+1),top/(height/4)]
	}`)
	const cell = async (x,y=1) => until('JSON.stringify(block())==="'+JSON.stringify([x,y])+'"')
	const keys = async (...values) => { for (const k of values) await key(k) }
	const paste = text => evaluate(`(() => {
		const clipboardData = new DataTransfer()
		clipboardData.setData('text/plain',${JSON.stringify(text)})
		q("#tty textarea").dispatchEvent(new ClipboardEvent('paste',{clipboardData,bubbles:true,cancelable:true}))
	})()`)
	await keys('3','1','ArrowLeft')
	await cell(9)
	await key('0')
	await cell(10)
	await key('\r')
	await until('q("#decoded").textContent==="301"')
	await check('rows()[0].cells[1].textContent','82 2D 01')
	await keys('4','2','ArrowLeft','ArrowUp')
	await cell(11)
	await key('ArrowDown')
	await cell(9)
	await paste('7')
	await cell(10)
	await check('q("#decoded").textContent','301')
	await keys('Backspace','Delete','Home','ArrowLeft','Backspace')
	await cell(8)
	await keys('ArrowRight','End','Delete','5','Home')
	await cell(8)
	await key('\r')
	await until('q("#decoded").textContent==="45"')
	await paste('55\n')
	await until('q("#error").textContent.length>0')
	await check('q("#decoded").textContent','45')
	await key('\r')
	await until('q("#error").textContent===""')
	await evaluate('q("#tty").style.width="145px"')
	await until('JSON.parse(q("#tty").getAttribute("frame")).columns===16')
	await paste('123456789')
	await cell(1,2)
	await key('ArrowLeft')
	await cell(0,2)
	await evaluate('input.focus();q("#tty").style.width=""')
	await cell(16)
	await evaluate('q("#tty").focus()')
	await cell(16)
	await keys('0','\r')
	await until('q("#decoded").textContent==="1234567809"')
}
async function checkPeek() {
	await until('q("#stdout")?.textContent==="FILE\\n"')
	await fill('#note','novel #715')
	await fill('#path','[bad')
	await evaluate('q("#run").click()')
	await until('q("#exit")?.textContent==="Exit 2"')
	await check('q("#stderr").textContent.includes("invalid path")')
	await fill('#path','[1][0][1]')
	await fill('#flag','')
	await evaluate('q("#run").click()')
	await until('q("#stdout")?.textContent.trim()==="novel␣♯715"')
	await check('q("#stderr").textContent.trim()','(DATA, 10 bytes)')
	await check('q("#exit").textContent','Exit 0')
	await evaluate('q("#restore").click()')
	await until('q("#stdout")?.textContent==="FILE\\n"')
}
async function checkNativeControls(width) {
	await evaluate('input.focus();input.setSelectionRange(1,2)')
	await send('Input.insertText',{text:'6'})
	await check('input.value','9607199254740993')
	await evaluate('q("#reset").click()')
	await until('input.value==="9007199254740993"')
	await evaluate('window.licenses=[...document.querySelectorAll("summary")].at(-1);licenses.scrollIntoView({block:"center"})')
	const {x,y} = await evaluate(`(() => {
		const r = licenses.getBoundingClientRect()
		return {x:r.right-12,y:r.top+12}
	})()`)
	await check(`getComputedStyle(document.elementFromPoint(${x},${y})).cursor`,'pointer')
	await check('getComputedStyle(licenses,"::marker").cursor','pointer')
	await evaluate('licenses.focus()')
	await key('\r')
	await until('licenses.parentElement.open')
	await key('\r')
	await until('!licenses.parentElement.open')
	if (width===390) {
		await send('Emulation.setTouchEmulationEnabled',{enabled:true})
		await send('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y}]})
		await send('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]})
		await until('licenses.parentElement.open')
		await send('Emulation.setTouchEmulationEnabled',{enabled:false})
	}
}
try {
	const {targetId} = await send('Target.createTarget',{url:'about:blank'})
	sessionId = (await send('Target.attachToTarget',{targetId,flatten:true})).sessionId
	await send('Page.enable')
	await send('Runtime.enable')
	await send('Page.addScriptToEvaluateOnNewDocument',{source:'('+controlPulse+')()'})
	for (const width of [1360,1024,390,320,3440,375]) {
		const fallback = width === 375
		await send('Emulation.setDeviceMetricsOverride',{width,height:width===3440?1440:930,deviceScaleFactor:1,mobile:width<800})
		if (fallback) await send('Page.addScriptToEvaluateOnNewDocument',{source:'window.WebAssembly=undefined'})
		const fragment = width === 1024
		const dest = url + '?layout=' + width + (fragment ? '#inspect' : '')
		const {errorText} = await send('Page.navigate',{url:dest})
		assert.equal(errorText,undefined)
		for(let i=0;i<160;i++){
			if(await evaluate('location.href==='+JSON.stringify(dest)+' && document.readyState==="complete"'))break
			await evaluate('new Promise(requestAnimationFrame)')
		}
		await check('location.href',dest)
		await evaluate('window.ready')
		await evaluate('window.q=s=>document.querySelector(s)')
		await until('q("#decoded")?.textContent==="9007199254740993"')
		await check('document.documentElement.scrollWidth <= innerWidth')
		await check('document.querySelector("#decoded").textContent','9007199254740993')
		await check('JSON.parse(document.getElementById("frontmatter").textContent).schema',1)
		await check('document.querySelectorAll("#frontmatter").length',1)
		if(fallback){
			await check('document.querySelector("#length").disabled')
			await check('document.querySelector("#state").textContent.includes("Static example")')
			continue
		}
		await check('!!document.querySelector("#tty canvas")')
		await evaluate('window.input=q("#length");window.preset=[...document.querySelectorAll("[data-n]")];window.rows=()=>[...document.querySelectorAll("tbody tr")]')
		await check('q("footer a").href','https://usgraphics.com/products/berkeley-mono')
		if (width===3440) await check('q("#peek").getBoundingClientRect().left >= q("#inspect").getBoundingClientRect().right')
		const autofocus = width>800 && !fragment
		await check('q("#tty").contains(document.activeElement)',autofocus)
		await check('getComputedStyle(q("summary")).cursor','pointer')
		if (capture) {
			await evaluate('document.fonts.ready.then(()=>new Promise(requestAnimationFrame))')
			writeFileSync(capture+'/'+width+'.png',Buffer.from((await send('Page.captureScreenshot')).data,'base64'))
		}
		await checkCursor(autofocus)
		if (width === 1360) {
			await checkSelection()
			await verifyRenderer(evaluate)
		}
		await evaluate('q("#tiles button:last-child").click()')
		await until('q("#explain").textContent.includes("9007199254740992")')
		await evaluate('preset.at(-1).click()')
		await until('q("output").textContent==="18446744073709551615"')
		await check('rows().map(r=>r.cells[2].textContent)',['9 B','10 B','8 B'])
		await check('document.documentElement.scrollWidth <= innerWidth')
		for (const invalid of ['-1','','1e9','1.5','18446744073709551616','90071992547409930x']) {
			await fill('#length',invalid)
			await until('q("#error").textContent===""')
			await evaluate('q("form").requestSubmit()')
			await until('q("#error").textContent.length>0')
			await check('q("#error").textContent.length>0 && q("output").textContent==="18446744073709551615"')
		}
		await fill('#length','127')
		await evaluate('q("form").requestSubmit()')
		await until('q("#tiles").children.length===1')
		await evaluate('preset[1].click()')
		await until('rows()[0].cells[1].textContent==="81 80"')
		await evaluate('q("#tty").focus()')
		await checkEditor()
		for (const c of '301\r') await key(c)
		await until('rows()[0].cells[1].textContent==="82 2D 01"')
		await check('rows()[1].classList.contains("win")')
		for (const c of '10000000000000000000023\r') await key(c)
		await check('q("output").textContent','301')
		await evaluate('q("#reset").click()')
		await until('input.value===q("output").textContent && input.value==="9007199254740993"')
		await checkPeek()
		await checkNativeControls(width)
		console.log('Browser checks passed at',width)
	}
	await send('Emulation.setScriptExecutionDisabled',{value:true})
	await send('Emulation.setDeviceMetricsOverride',{width:320,height:760,deviceScaleFactor:1,mobile:true})
	const loaded = new Promise(resolve => { onLoad = resolve })
	const navigation = await send('Page.navigate',{url:url+'?noscript=1#example'})
	assert.equal(navigation.errorText,undefined)
	await loaded
	await check('location.search','?noscript=1')
	await check('document.querySelector("#decoded").textContent','9007199254740993')
	await check('document.querySelector("#length").disabled && document.documentElement.scrollWidth <= innerWidth')
	await check('document.querySelector("#example").innerText.includes("porch light on")')
	assert.deepEqual(errors,[])
	console.log('Results: 8 passed, 0 failed')
} finally {
	sessionId = undefined
	await send('Browser.close')
}
