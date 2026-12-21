import {readFileSync as read, writeFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'

const [source, markdown, wasm, elm, renderer, ...licenses] = process.argv.slice(2)
const file = name => read(source + '/' + name, 'utf8')
const md = read(markdown, 'utf8')
const {revision, count, out} = process.env
const ref = revision.length === 40 ? revision : 'yolo'
const stamp = ref !== 'yolo' && +count ? 'r' + count + '-' + ref.slice(0,6) : 'Local preview'
const repo = 'https://github.com/pmarreck/blar'
// @big_o {"function":"guide.escape","id":"html","n":"source characters","work":"character visits","model":"O(n)"}
const escape = s => s.replaceAll('&','&amp;').replaceAll('<','&lt;')
const sections = md.split('<!-- guide -->')
if (sections.length !== 5) throw Error('Expected opening and preservation sections in README.md')
// @big_o {"function":"guide.renderMarkdown","id":"guide_copy","n":"Markdown characters","work":"source bytes passed to Pandoc","model":"O(n)"}
const render = content => execFileSync('pandoc', ['-f','gfm','-t','html5','--wrap=none'], {
	input: content.replaceAll('](./', '](' + repo + '/blob/' + ref + '/'), encoding:'utf8'
})
const pieces = {
	ARTICLE: render(sections[1]),
	SAFETY: render(sections[3]),
	STYLE: file('style.css'),
	APP: file('app.js'),
	ELM: read(elm,'utf8'),
	RENDERER: read(renderer,'utf8'),
	TERMINAL: file('terminal.js'),
	META: JSON.stringify({schema:1, kind:'guide', revision, sources:['README.md','build.zig.zon']}).replaceAll('<','\\u003c'),
	STAMP: stamp,
	WASM: read(wasm).toString('base64'),
	GHOSTTY: read('package/dist/ghostty-web.umd.cjs','utf8'),
	LICENSE: escape([...licenses,'package/LICENSE'].map((path,i) =>
		['blar and BLIP','Ghostty','Zig','Ghostty renderer v1 and LineEditor v1','Elm','ghostty-web'][i] + '\n' + read(path,'utf8')).join('\n')),
}
const page = file('page.html').replace(/@@([A-Z]+)@@/g, (_,key) => {
	if (!(key in pieces)) throw Error('Unknown page field ' + key)
	return pieces[key]
})
writeFileSync(out + '/README.html', page)
