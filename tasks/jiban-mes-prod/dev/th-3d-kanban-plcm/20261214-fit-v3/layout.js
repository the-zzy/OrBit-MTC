function fitTH(o){
  if(typeof document==="undefined")return o;
  var doc=document.documentElement,W=1910,H=920,key="thBuildingOverview";
  o.graphic[0].id=key;
  function locate(){
    var nodes=document.querySelectorAll("[_echarts_instance_]"),hit=null,count=0;
    for(var j=0;j<nodes.length;j++){
      var el=nodes[j],ec=window.echarts;
      if(!el.clientWidth||!el.clientHeight)continue;
      var chart=ec&&ec.getInstanceByDom&&ec.getInstanceByDom(el);
      var opt=chart&&chart.getOption&&chart.getOption();
      var gs=opt&&opt.graphic,items=gs&&gs[0]&&gs[0].elements;
      if(items&&items.some(function(g){return g&&g.id===key;}))return el;
      hit=el;count++;
    }
    return count===1?hit:null;
  }
  var host=locate(),k=1,dx=0,dy=0;
  function size(el){
    var rect=el.getBoundingClientRect(),sx=rect.width/el.offsetWidth,sy=rect.height/el.offsetHeight;
    var left=rect.left+el.clientLeft*sx,top=rect.top+el.clientTop*sy;
    var w=doc.clientWidth-left-Math.max(0,left),h=doc.clientHeight-top;
    if(!(sx>0&&sy>0&&w>0&&h>0))return;
    var zoom=Math.min(w/W,h/H);
    return {x:(w-W*zoom)/(2*sx),y:(h-H*zoom)/(2*sy),zx:zoom/sx,zy:zoom/sy};
  }
  function mul(item,fields){
    if(item)fields.forEach(function(f){if(typeof item[f]==="number")item[f]*=k;});
  }
  var box=host&&size(host);
  if(box){
    k=Math.min(box.zx,box.zy,host.clientWidth/W,host.clientHeight/H);
    dx=Math.max(0,Math.min(box.x,(host.clientWidth-W*k)/2));
    dy=Math.max(0,Math.min(box.y,(host.clientHeight-H*k)/2));
    function place(g){g.left=g.left*k+dx;g.top=g.top*k+dy;}
    o.graphic.forEach(function(g){
      place(g);
      g.scaleX=g.scaleY=k;
      g.scale=[k,k];
    });
    o.grid.forEach(function(g){place(g);mul(g,["width","height"]);});
    o.title.forEach(function(t){
      place(t);t.padding=5*k;mul(t.textStyle,["fontSize"]);
    });
    o.xAxis.concat(o.yAxis).forEach(function(a){mul(a.axisLabel,["fontSize","margin"]);});
    o.series.forEach(function(s){
      mul(s,["symbolSize"]);mul(s.lineStyle,["width"]);
      if(s.type==="scatter")s.data.forEach(function(p){mul(p.symbolSize,[0,1]);});
    });
  }
  var tries=0;
  function attach(){
    var el=locate();
    if(host&&el!==host)return;
    var layer=el&&el.querySelector("canvas[data-zr-dom-id],svg");
    var root=layer&&layer.parentNode;
    if(!root||root===el){
      if(++tries<15)setTimeout(attach,120);
      return;
    }
    if(el.__thFit)el.__thFit();
    var css=root.style,prior=[css.transform,css.transformOrigin,el.style.overflowX,el.style.overflowY];
    var observer,pending=false;
    function stop(){
      if(observer)observer.disconnect();
      window.removeEventListener("resize",queue);
      document.removeEventListener("fullscreenchange",queue);
      if(el.__thFit!==stop)return;
      delete el.__thFit;
      css.transform=prior[0];css.transformOrigin=prior[1];
      el.style.overflowX=prior[2];el.style.overflowY=prior[3];
    }
    function queue(){if(!pending){pending=true;setTimeout(update,0);}}
    function update(){
      pending=false;
      if(el.__thFit!==stop)return;
      if(!doc.contains(root)){stop();return;}
      var b=size(el);
      if(!b)return;
      var ec=window.echarts,chart=ec&&ec.getInstanceByDom&&ec.getInstanceByDom(el);
      if(chart&&(chart.getWidth()<W*k+dx-0.5||chart.getHeight()<H*k+dy-0.5)){
        chart.resize({width:Math.ceil(W*k+dx),height:Math.ceil(H*k+dy),silent:true});
      }
      var x=b.x-dx*b.zx/k,y=b.y-dy*b.zy/k;
      if(b.x+W*b.zx>el.clientWidth+0.5||b.y+H*b.zy>el.clientHeight+0.5){
        el.style.overflowX=el.style.overflowY="visible";
      }else{
        el.style.overflowX=prior[2];el.style.overflowY=prior[3];
      }
      css.transformOrigin="0 0";
      css.transform="translate("+x+"px,"+y+"px) scale("+(b.zx/k)+","+(b.zy/k)+")";
    }
    el.__thFit=stop;
    if(window.ResizeObserver){
      observer=new window.ResizeObserver(queue);
      observer.observe(el);observer.observe(doc);
    }
    window.addEventListener("resize",queue);
    document.addEventListener("fullscreenchange",queue);
    update();
  }
  setTimeout(attach,0);
  return o;
}
