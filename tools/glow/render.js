// Renders the Glow Fluff cats (in layers) and the Glow box from render.html into PNGs.
// usage: node render.js <outDir> [scale]
// Cat layers cover the SVG area x -60…260, y -30…290 (the cat sits on y = 242, centred on x = 100).
const {chromium}=require('playwright');const path=require('path');const fs=require('fs');
const out=process.argv[2]||'out', S=+(process.argv[3]||4);
const IDS=['peach','coral','bubblegum','mint','vanilla','stardust'];
(async()=>{
  fs.mkdirSync(out,{recursive:true});
  const b=await chromium.launch();const p=await b.newPage({deviceScaleFactor:1});
  await p.goto('file://'+path.resolve(__dirname,'render.html'));
  async function shot(name,svgJs,w,h){
    await p.evaluate(([js,w,h])=>{const o=document.getElementById('o');o.style.cssText=`width:${w}px;height:${h}px`;o.innerHTML=eval(js);const s=o.querySelector('svg');s.setAttribute('width',w);s.setAttribute('height',h);s.style.overflow='visible'},[svgJs,w,h]);
    await p.setViewportSize({width:w,height:h});
    await p.waitForTimeout(50);
    await p.locator('#o').screenshot({path:path.join(out,name+'.png'),omitBackground:true});
  }
  for(let i=0;i<6;i++) for(const part of ['glow','tail','body','eyes'])
    await shot(`glow_${IDS[i]}_${part}`,`fluff(A[${i}],'${part}').replace('viewBox="-16 0 232 266"','viewBox="-60 -30 320 320"')`,320*S,320*S);
  await shot('glow_box','glowBox("")',200*3,200*3);
  await shot('glow_box_stack','glowBox("stack")',200*3,200*3);
  await b.close();
})();
