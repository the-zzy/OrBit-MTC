from pathlib import Path
from collections import defaultdict,deque
import re
D=Path(__file__).parent
old=(D/'before.sql').read_text(encoding='utf8')
B=19968
def unpack(blob,v3=False):
    bits=0
    for ch in reversed(blob): bits=(bits<<14)|(ord(ch)-B)
    n=bits&0xffffff
    raw=(bits>>24).to_bytes(n,'little')
    out=bytearray()
    i=0
    while i<n:
        tag=raw[i]; i+=1
        if tag<128:
            out+=raw[i:i+tag+1];i+=tag+1
            continue
        if v3 and tag<192:
            length=4+(tag-128)//8
            dist=((tag&7)<<8)+raw[i]+1;i+=1
        else:
            length=tag-(192 if v3 else 128)+4
            if tag==255:
                length=int.from_bytes(raw[i:i+2],'little')+4;i+=2
            dist=int.from_bytes(raw[i:i+2],'little')+1;i+=2
        for _ in range(length):out.append(out[-dist])
    assert i==n
    return out.decode('utf8')

def pack(js):
    # Match candidates from a bounded 64 KiB history. Plan token boundaries backwards.
    data=js.encode('utf8');n=len(data)
    history=defaultdict(lambda:deque(maxlen=128))
    matches=[]
    for i in range(n):
        chain=history[data[i:i+4]]
        best=near=0;dist=short=0
        cap=min(n-i,65539)
        for j in reversed(chain):
            if i-j>65536 or best==cap:break
            if data[j:j+best+1]!=data[i:i+best+1]:continue
            length=max(4,best+1)
            while length<cap and data[j+length]==data[i+length]:length+=1
            best,dist=length,i-j
            if dist<=2048:near,short=min(11,best),dist
        chain.append(i)
        matches.append((near,short,best,dist))
    cost=[0]*(n+1);plan=[None]*n
    for i in reversed(range(n)):
        near,short,best,dist=matches[i]
        choice=min((1+k+cost[i+k],k,0) for k in range(1,min(n-i,128)+1))
        for k in range(4,near+1):choice=min(choice,(2+cost[i+k],k,short))
        for k in range(max(4,near+1),best+1):
            choice=min(choice,((3 if k<=66 else 5)+cost[i+k],k,dist))
        cost[i],length,offset=choice
        plan[i]=(length,offset)
    i=0;raw=bytearray()
    while i<n:
        k,dist=plan[i]
        if not dist:
            raw.append(k-1);raw+=data[i:i+k]
        elif k<=11 and dist<=2048:
            raw.extend([128+(k-4)*8+((dist-1)>>8),(dist-1)&255])
        else:
            if k<=66:raw.append(192+k-4)
            else:raw.append(255);raw+=(k-4).to_bytes(2,'little')
            raw+=(dist-1).to_bytes(2,'little')
        i+=k
    assert len(raw)==cost[0]
    stream=len(raw).to_bytes(3,'little')+raw
    bits=int.from_bytes(stream,'little')
    blob=''.join(chr(B+((bits>>i)&16383)) for i in range(0,len(stream)*8,14))
    assert unpack(blob,True)==js
    return blob
def once(s,a,b):
    assert s.count(a)==1,a[:45]
    return s.replace(a,b)
def build():
    start=old.index('    DECLARE @b64 NVARCHAR(MAX) =')
    end=old.index('DECLARE @LC',start)
    blob=''.join(re.findall("N'([^']+)'",old[start:end]))
    js=unpack(blob)
    print('same template:',len(blob),'->',len(pack(js)))
    js=once(js,'sh.push(poly(p,colors.shadow));','')
    js=once(js,'var _sd=','if(f>=4&&f<=6&&!left&&half-j===1&&(__MAP__)[f+"_1"]==null)return;sh.push(poly(p,colors.shadow));var _sd=')
    js=once(js,'var noday=has','if(_fi>=4&&_fi<=6&&idn===1&&!has)continue;var noday=has')
    layout=(D/'layout.js').read_text(encoding='utf8').strip()
    js=once(js,'option=function(){','option=function(){'+layout+'\n')
    js=once(js,'window.ComposeBoard.build()}();','fitTH(window.ComposeBoard.build())}();')
    result=pack(js)
    print('V3 template:',len(result))
    chunks=[result[i:i+3900] for i in range(0,len(result),3900)]
    decl="    DECLARE @b64 NVARCHAR(MAX) =\n        CAST(N'"+chunks[0]+"' AS NVARCHAR(MAX))"
    decl+=''.join("\n        + N'"+x+"'" for x in chunks[1:])+";\n    "
    sql=old[:start]+decl+old[end:]
    a=sql.index('       先解压骨架');b=sql.index('    */',a)
    sql=sql[:a]+"""       先解压骨架，再按 K/D 替换库内数据。沿用 14 位字符、24 位字节长度头。
       0..127 为字面量，128..191 为 2 字节短匹配（长度 4..11，距离 1..2048）。
       192..254 为普通匹配，255 带两字节扩展长度，均用两字节距离减一。
"""+sql[b:]
    sql=once(sql,'else{if(l===255)', 'else if(l<192){m=c.length-1-(((l&7)<<8)|raw[i++]);l=4+((l-128)>>3);for(var j=0;j<l;j++)c.push(c[m+j]);}else{if(l===255)')
    sql=once(sql,'else l=l-128+4','else l=l-192+4')
    a=sql.index("        + N's=s.replace(")
    b=sql.index('    IF @Chunked = 0',a)
    sql=sql[:a]+"""        + N'for(var i=0;i<K.length;i++)s=s.split(K[i]).join(D[i]);return eval(s)})();';
"""+sql[b:]
    for name,content in [('deploy',sql),('rollback',old)]:
        (D/(name+'.sql')).write_text(once(content,'CREATE PROCEDURE dbo.WebAPI_THKanbanFlash','ALTER PROCEDURE dbo.WebAPI_THKanbanFlash'),encoding='utf8')
if __name__=='__main__':build()
