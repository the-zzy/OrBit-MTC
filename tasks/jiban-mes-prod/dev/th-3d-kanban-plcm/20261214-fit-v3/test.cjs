const fs=require("fs"),assert=require("assert"),vm=require("vm");
const read=p=>fs.readFileSync(p,"utf8").replace(/\r/g,"");
const sample=read("var/tmp/kanban/out_jiban_flash.txt");
function make(name,remove){
 const sql=read(__dirname+"/"+name+".sql");
 const strings=s=>Array.from(s.matchAll(/N'([^']*)'/g),m=>m[1]).join("");
 const blob=strings(sql.split("DECLARE @b64 NVARCHAR(MAX) =")[1].split("DECLARE @LC")[0]);
 const section=sql.split("DECLARE @js NVARCHAR(MAX) =")[1];
 const head=strings(section.split("\n").slice(1,3).join("\n"));
 const tail=strings(section.split("+ @b64\n")[1].split("IF @Chunked")[0]);
 assert(sample.includes(head.slice(head.indexOf("var K="))));
 const data=sample.split(",D=[")[1].split("],s=Z(")[0];
 let parts=JSON.parse("["+data.replace(/,$/,"")+"]");
 if(remove){let m=JSON.parse(parts[13]);for(let f=4;f<=6;f++)delete m[f+"_1"];parts[13]=JSON.stringify(m)}
 return head+(remove?JSON.stringify(parts).slice(1,-1):data)+'],s=Z("'+blob+tail;
}
const near=(x,y)=>assert(Math.abs(x-y)<1e-5,x+" vs "+y);
for(const n of ["rollback","deploy"]){
 const s=make(n,false),b64=Buffer.from(s,"utf16le").toString("base64"),chunks=b64.match(/.{1,200}/g);
 assert.equal(Buffer.from(chunks.join(""),"base64").toString("utf16le"),s);
 console.log(n,s.length,Buffer.byteLength(s),chunks.length);
}
function run(w,h,hw,hh,rem,delayed=false){
 const root={style:{}},tasks=[],listeners={},doc={clientWidth:w,clientHeight:h,contains:()=>true};
 const host={clientWidth:hw,clientHeight:hh,offsetWidth:hw,offsetHeight:hh,clientLeft:0,clientTop:0,style:{},
 getBoundingClientRect:()=>({width:hw,height:hh,top:165,left:6}),querySelector:()=>({parentNode:root})};
 const ctx={TextDecoder,document:{documentElement:doc,querySelectorAll:()=>delayed?[]:[host],addEventListener(){},removeEventListener(){}},
 setTimeout:f=>tasks.push(f),addEventListener:(n,f)=>listeners[n]=f,removeEventListener(){}};
 ctx.window=ctx;
 const old=vm.runInNewContext(make("rollback",rem),{window:{},TextDecoder});
 const o=vm.runInNewContext(make("deploy",rem),ctx);
 function flush(){for(let i=0;tasks.length;i++){assert(i<40);tasks.shift()()}}
 delayed=false;flush();
 const g=o.graphic[3],k=g.scaleX??1;
 assert.equal(g.children.length,old.graphic[3].children.length);
 assert.equal(JSON.stringify(g.children),JSON.stringify(old.graphic[3].children));
 assert.equal(JSON.stringify(o.series[0].data),JSON.stringify(old.series[0].data));
 near(o.series[2].data[0].symbolSize[0],old.series[2].data[0].symbolSize[0]*k);
 near(o.grid[5].left,g.left);near(o.grid[5].top,g.top);
 near(o.grid[5].width,1090*k);near(o.title[0].textStyle.fontSize,20*k);
 function check(){
 const [x,y,a,b]=root.style.transform.match(/-?[0-9.]+(?:e[+-]?[0-9]+)?/g).map(Number);
 const target=Math.min((doc.clientWidth-12)/1910,(doc.clientHeight-165)/920);
 near(k*a,target);near(k*b,target);
 near((x+o.graphic[0].left*a)*2+1910*target,doc.clientWidth-12);
 near((y+o.graphic[0].top*b)*2+920*target,doc.clientHeight-165);
 }
 check();doc.clientWidth=2130;doc.clientHeight=1220;listeners.resize();flush();check();
}
for(const z of [.8,.9,1,1.1,1.25]){
 const w=Math.round(2040/z),h=Math.round(1019/z);
 run(w,h,w-12,h-165,true);run(w,h,1910,920,false);
}
run(2550,1274,1910,920,true,true);
console.log("PASS");


