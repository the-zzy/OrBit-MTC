const fs=require("fs"),assert=require("assert"),vm=require("vm");
const read=p=>fs.readFileSync(p,"utf8");
const sql=read(__dirname+"/deploy.sql");
const patch=sql.replace(/\r/g,"").split("+ N's=s.replace(")[1].split("'\n        + N'return o")[0];
const raw=read("var/tmp/kanban/out_jiban_flash.txt");
const script=raw.replace(/for\(var i=0;i<K.length;[\s\S]*?return o\}/,()=>"s=s.replace("+patch+"return o}");
let tasks=[],listeners={},root={style:{}},host={clientWidth:2550,clientHeight:1110},size=[2550,1110],option;
const chart={getOption:()=>({graphic:[{elements:option.graphic}]}),getZr:()=>({painter:{getViewportRoot:()=>root}}),getWidth:()=>size[0],getHeight:()=>size[1],resize:({width,height})=>size=[width,height],on(){},off(){},isDisposed:()=>false};
const ctx={TextDecoder,document:{querySelectorAll:()=>[host],documentElement:{contains:()=>true}},echarts:{getInstanceByDom:()=>chart},setTimeout:f=>tasks.push(f),addEventListener:(k,f)=>listeners[k]=f,removeEventListener(){}};
ctx.window=ctx;
const original=vm.runInNewContext(raw,{window:{},TextDecoder});
function run(remove){
 option=vm.runInNewContext(script.replace("s=s.replace(",()=>remove?'var index=K.indexOf("__MAP__"),map=JSON.parse(D[index]);delete map["4_1"];delete map["5_1"];delete map["6_1"];D[index]=JSON.stringify(map);s=s.replace(':"s=s.replace("),ctx);
 while(tasks.length)tasks.shift()();
 const rooms=o=>o.graphic[3].children.filter(x=>/^rm_/.test(x.id)).map(x=>JSON.stringify([x.id,x.shape,x.style])).join("|");
 assert.equal(rooms(option),roomsFiltered(original,remove));
 assert.equal(original.graphic[3].children.length-option.graphic[3].children.length,remove?15:0);
}
function roomsFiltered(o,remove){return o.graphic[3].children.filter(x=>/^rm_/.test(x.id)&&!(remove&&/^rm_[456]_1$/.test(x.id))).map(x=>JSON.stringify([x.id,x.shape,x.style])).join("|")}
run(false);run(true);
for(const [w,h] of [[2550,1110],[1366,670],[1920,900],[3840,1900]]){
 host.clientWidth=w;host.clientHeight=h;listeners.resize();while(tasks.length)tasks.shift()();
 const [x,y,k]=root.style.transform.match(/[-\d.]+/g).map(Number);
 assert(Math.abs(x*2+k*1910-w)<1e-6&&Math.abs(y*2+k*920-h)<1e-6&&x>=-1e-6&&y>=-1e-6);
}
console.log("PASS");



