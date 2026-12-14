const fs=require("fs"),assert=require("assert"),vm=require("vm");
const read=p=>fs.readFileSync(p,"utf8");
const sql=read(__dirname+"/deploy.sql");
const patch=sql.replace(/\r/g,"").split("+ N's=s.replace(")[1].split("'\n        + N'return o")[0];
const raw=read("var/tmp/kanban/out_jiban_flash.txt");
const script=raw.replace(/for\(var i=0;i<K.length;[\s\S]*?return o\}/,()=>"s=s.replace("+patch+"return o}");
let tasks=[],listeners={},root={style:{}},host={style:{},clientLeft:0,clientTop:0,clientWidth:1910,clientHeight:920,offsetWidth:1910,offsetHeight:920,
 getBoundingClientRect:()=>({left:6,top:165,width:1910*sx,height:920*sy})},size=[2550,1110],option;
const chart={getOption:()=>({graphic:[{elements:option.graphic}]}),getZr:()=>({painter:{getViewportRoot:()=>root}}),getWidth:()=>size[0],getHeight:()=>size[1],resize:({width,height})=>size=[width,height],on(){},off(){},isDisposed:()=>false};
let sx=1,sy=1,full,disposed=false;
chart.isDisposed=()=>disposed;
const ctx={TextDecoder,document:{addEventListener:(k,f)=>full=f,removeEventListener(){},querySelectorAll:()=>[host],documentElement:{clientWidth:2550,clientHeight:1274,contains:()=>true}},echarts:{getInstanceByDom:()=>chart},setTimeout:f=>tasks.push(f),addEventListener:(k,f)=>listeners[k]=f,removeEventListener(){}};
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

function flush(){for(let i=0;tasks.length;i++){assert(i<50);tasks.shift()()}}
function check(w,h,a,b){
 sx=a;sy=b;
 Object.assign(ctx.document.documentElement,{clientWidth:w,clientHeight:h});
 listeners.resize();full();flush();
 const [x,y,kx,ky]=root.style.transform.match(/-?[0-9.]+(?:e[+-]?[0-9]+)?/g).map(Number);
 const k=Math.min((w-12)/1910,(h-165)/920);
 assert(Math.abs(kx*a-k)<1e-7&&Math.abs(ky*b-k)<1e-7);
 assert(Math.abs(2*x*a+1910*k-w+12)<1e-6&&Math.abs(2*y*b+920*k-h+165)<1e-6);
 console.log(w,h,k);
}
for(const z of [.8,.9,1,1.1,1.25])check(Math.round(2040/z),Math.round(1019/z),1,1);
check(2550,1274,.94,.94);check(1922,1085,1,1);check(3840,2160,1.5,1.3);
host.clientWidth=0;listeners.resize();flush();host.clientWidth=1910;
let lookup=ctx.echarts.getInstanceByDom,tries=0;
ctx.echarts.getInstanceByDom=()=>++tries<4?null:chart;
run(true);assert.equal(tries,4);
disposed=true;listeners.resize();flush();assert(!host.__thFit);assert(!root.style.transform);
console.log("PASS");
