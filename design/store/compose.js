// Puts the captions on the App Store pictures.
// node design/store/compose.js PICTURES OUT iphone|ipad
// PICTURES holds the "Store ....png" files of a StoreTests run.
const { chromium } = require('playwright')
const fs = require('fs'), path = require('path')

const [pictures, out, kind] = process.argv.slice(2)
const [w, h] = { iphone: [1320, 2868], ipad: [2064, 2752] }[kind]
const unit = kind === 'iphone' ? w / 100 : w / 135
// A small curve on iPad, because its clock sits right in the corner.
const round = kind === 'iphone' ? 7.5 : 3
const day = 'linear-gradient(#1D7BFF,#5DB2FF)', night = 'linear-gradient(#1E0B5C,#8A1FB0 60%,#FF5A7A)', ink = '#1E0B5C'
// Caption with the key word in bold, a smaller line, the picture, the background, the color of the words.
const pages = [
  ['Your <b>8 AM</b>,<br>next to theirs', 'Matched by each person’s own clock', 'same hour', ink, '#fff'],
  ['On their<br><b>Home Screen</b>', '', 'their side', '#FFC91F', ink],
  ['Their photo,<br>their <b>time</b>', '', 'main', day, '#fff'],
  ['<b>Draw</b> on it', 'With a finger, right on the photo', 'drawing', '#FF5A7A', ink],
  ['No photo?<br>Send <b>words</b>', '', 'words', '#FFF4E3', ink],
  ['<b>One</b> payment,<br>both of you', 'Sending is free. Plus adds bigger widgets', 'both of you', night, '#fff'],
]
const data = (file, type) => `data:${type};base64,` + fs.readFileSync(file).toString('base64')
const font = data(path.join(__dirname, '../../Resources/Fonts/InstrumentSans-SemiBold.ttf'), 'font/ttf')

;(async () => {
  fs.mkdirSync(out, { recursive: true })
  const browser = await chromium.launch()
  const page = await browser.newPage({ viewport: { width: w, height: h } })
  for (const [i, [caption, line, name, back, color]] of pages.entries()) {
    const shot = path.join(pictures, `Store ${name}.png`)
    if (!fs.existsSync(shot)) { console.log('missing:', name); continue }
    await page.setContent(`<style>@font-face{font-family:I;src:url(${font})}*{margin:0;box-sizing:border-box}
      body{width:${w}px;height:${h}px;background:${back};color:${color};font-family:I;display:flex;flex-direction:column;align-items:center;overflow:hidden;text-align:center}
      h1{font-size:${10.2 * unit}px;line-height:1.06;letter-spacing:-.035em;font-weight:600;margin-top:${(kind === 'iphone' ? 9 : 6.5) * unit}px}b{font-size:1.28em;font-weight:600}
      p{font-size:${4.4 * unit}px;margin-top:${2.4 * unit}px;letter-spacing:-.01em}
      div{width:100%;position:absolute;top:${(kind === 'iphone' ? 45 : 43) * unit}px;display:flex;justify-content:center;align-items:flex-start}
      img{width:${kind === 'iphone' ? 84 : 86}%;border-radius:${round * unit}px ${round * unit}px 0 0;box-shadow:0 0 0 ${0.9 * unit}px #fff,0 ${2 * unit}px ${8 * unit}px rgba(30,11,92,.35)}
      </style><h1>${caption}</h1>${line ? `<p>${line}</p>` : ''}<div><img src="${data(shot, 'image/png')}"></div>`)
    await page.evaluate(() => document.fonts.ready)
    await page.screenshot({ path: path.join(out, `${kind}-${i + 1}.jpg`), type: 'jpeg', quality: 93 })
  }
  await browser.close()
})()
