// Run against a single local HTML file or the public URL. Chromium speaks
// DevTools over a pipe, without an open debugging port or shared profile.
import {spawn} from 'node:child_process'
import {mkdtempSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {pathToFileURL} from 'node:url'
import assert from 'node:assert/strict'

const [location, capture] = process.argv.slice(2)
const url = location.startsWith('https:') ? location : pathToFileURL(location).href
const browser = spawn('chromium', ['--headless','--disable-gpu','--no-first-run',
	'--disable-background-networking','--remote-debugging-pipe',
	'--user-data-dir='+mkdtempSync(tmpdir()+'/blar-browser-'),'about:blank'],
	{stdio:['ignore','ignore','inherit','pipe','pipe']})
let id = 0, buf = '', sessionId
const callbacks = new Map()
browser.stdio[4].setEncoding('utf8').on('data',chunk => {
	buf += chunk
	let end
	while ((end = buf.indexOf('\0')) !== -1) {
		const message = JSON.parse(buf.slice(0,end))
		buf = buf.slice(end+1)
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
const key = async text => {
	const key = text === '\r' ? 'Enter' : text
	await send('Input.dispatchKeyEvent',{type:'keyDown',key,text,code:text==='\r'?'Enter':'Digit'+text})
	await send('Input.dispatchKeyEvent',{type:'keyUp',key})
}
try {
	const {targetId} = await send('Target.createTarget',{url:'about:blank'})
	sessionId = (await send('Target.attachToTarget',{targetId,flatten:true})).sessionId
	await send('Page.enable')
	for (const width of [1360,390,320,375]) {
		const fallback = width === 375
		await send('Emulation.setDeviceMetricsOverride',{width,height:930,deviceScaleFactor:1,mobile:width<800})
		if (fallback) await send('Page.addScriptToEvaluateOnNewDocument',{source:'window.WebAssembly=undefined'})
		const dest = url + '?layout=' + width
		const {errorText} = await send('Page.navigate',{url:dest})
		assert.equal(errorText,undefined)
		for(let i=0;i<160;i++){
			if(await evaluate('location.href==='+JSON.stringify(dest)+' && document.readyState==="complete"'))break
			await evaluate('new Promise(requestAnimationFrame)')
		}
		await check('location.href',dest)
		await evaluate('window.ready')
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
		await check('q("#tty").contains(document.activeElement)',width>800)
		await check('getComputedStyle(q("summary")).cursor','pointer')
		if (capture) {
			await evaluate('document.fonts.ready.then(()=>new Promise(requestAnimationFrame))')
			writeFileSync(capture+'/'+width+'.png',Buffer.from((await send('Page.captureScreenshot')).data,'base64'))
		}
		await evaluate('q("#tiles button:last-child").click()')
		await check('q("#explain").textContent.includes("9007199254740992")')
		await evaluate('preset.at(-1).click()')
		await check('q("output").textContent','18446744073709551615')
		await check('rows.map(r=>r.cells[2].textContent)',['9 B','10 B','8 B'])
		await check('document.documentElement.scrollWidth <= innerWidth')
		for (const invalid of ['-1','','1e9','1.5','18446744073709551616','90071992547409930x']) {
			await evaluate('input.value='+JSON.stringify(invalid)+';q("form").requestSubmit()')
			await check('q("#error").textContent.length>0 && q("output").textContent==="18446744073709551615"')
		}
		await evaluate('input.value="127";q("form").requestSubmit()')
		await check('q("#tiles").children.length',1)
		await evaluate('preset[1].click()')
		await check('rows[0].cells[1].textContent','81 80')
		await evaluate('q("#tty").focus()')
		for (const c of '301\r') await key(c)
		await check('rows[0].cells[1].textContent','82 2D 01')
		await check('rows[1].classList.contains("win")')
		for (const c of '10000000000000000000023\r') await key(c)
		await check('q("output").textContent','301')
		await evaluate('q("#reset").click()')
		await check('input.value===q("output").textContent && input.value==="9007199254740993"')
		console.log('Browser checks passed at',width)
	}
	console.log('Results: 4 passed, 0 failed')
} finally {
	sessionId = undefined
	await send('Browser.close')
}
