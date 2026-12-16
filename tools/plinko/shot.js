const { chromium } = require('playwright'); const http=require('http'),fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'../../assets');
const srv=http.createServer((q,s)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(f,(e,d)=>{if(e){s.writeHead(404);s.end();return}s.writeHead(200,{'content-type':f.endsWith('.html')?'text/html':f.endsWith('.js')?'text/javascript':'application/json'});s.end(d)})}).listen(0,async()=>{
 const base='http://localhost:'+srv.address().port+'/plinko/index.html';
 const b=await chromium.launch(); const pg=await b.newPage({viewport:{width:1000,height:760}}); const errs=[]; pg.on('pageerror',e=>errs.push(e.message)); pg.on('console',m=>m.type()==='error'&&errs.push(m.text()));
 await pg.goto(base); await pg.waitForFunction('window.__game');
 await pg.mouse.move(300,200); await pg.mouse.click(250,300); await pg.keyboard.down('Space'); await pg.waitForTimeout(3500); await pg.mouse.click(350,300); await pg.waitForTimeout(3500); await pg.mouse.click(300,300);await pg.waitForTimeout(4000); await pg.keyboard.up('Space');
 await pg.click('#suggest'); await pg.screenshot({path:'/tmp/shotA.png'});
 await pg.click('#fire'); await pg.waitForTimeout(300);
 await pg.click('#mB'); await pg.mouse.move(200,300); await pg.screenshot({path:'/tmp/shotB0.png'});
 for(let i=0;i<4;i++){await pg.mouse.click(120+i*90,300);await pg.waitForTimeout(2500);} await pg.screenshot({path:'/tmp/shotB.png'});
 console.log('errors',errs); await b.close(); srv.close();});
