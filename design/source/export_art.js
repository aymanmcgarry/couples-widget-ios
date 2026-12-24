// Writes the two faces and the app icon the app uses. Run: node export_art.js (needs Playwright's Chromium)
const fs=require('fs'),vm=require('vm'),{chromium}=require('playwright');
const c={console};vm.createContext(c);
vm.runInContext(['lib','logos','looks','duo','duoart','skies'].map(f=>fs.readFileSync(__dirname+'/'+f+'.js','utf8')).join('\n')+`
globalThis.out={man:bustG('him'),woman:bustG('her'),icon:slogo(0,1024,0)}`,c);
const A=__dirname+'/../../Resources/Assets.xcassets/';
const svg=(g,vb,w,h)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${vb}">${g}</svg>`;
fs.writeFileSync(A+'Man.imageset/man.svg',svg(c.out.man,'150 60 760 940',380,470));
fs.writeFileSync(A+'Woman.imageset/woman.svg',svg(c.out.woman,'150 105 760 895',380,447.5));
for(const n of['Man','Woman'])fs.writeFileSync(A+n+'.imageset/Contents.json',JSON.stringify({images:[{idiom:'universal',filename:n.toLowerCase()+'.svg'}],info:{author:'xcode',version:1},properties:{'preserves-vector-representation':true}},null,1));
fs.writeFileSync(A+'AppIcon.appiconset/Contents.json',JSON.stringify({images:[{idiom:'universal',platform:'ios',size:'1024x1024',filename:'icon.png'}],info:{author:'xcode',version:1}},null,1));
(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:1024,height:1024}});await p.setContent('<body style="margin:0">'+c.out.icon);await p.screenshot({path:A+'AppIcon.appiconset/icon.png'});await b.close()})();
