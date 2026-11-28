(function (root) {
  'use strict';
  const decode = new TextDecoder('utf-8', {fatal: true});
  const encode = new TextEncoder();
  const MAGIC = [0,191,0,0,0,0,84,67,83,79,0,4,0,0,0,0];
  const BAGS = {bagSaveString:'背包装备',curSaveString:'已装备',bagdjSaveString:'道具材料',bagszSaveString:'时装'};
  const STATS = {curLevel:'等级',curExp:'经验',lhValue:'灵魂',luckdata:'幸运'};

  function parse(input) {
    const bytes = input instanceof Uint8Array ? input : new Uint8Array(input);
    const view = new DataView(bytes.buffer,bytes.byteOffset,bytes.length);
    let at=0;
    const strings=[], objects=[], traits=[];
    function take(n) {
      if (!Number.isInteger(n) || n<0 || at+n>bytes.length) throw Error('存档数据不完整。');
      const chunk=bytes.subarray(at,at+n); at+=n; return chunk;
    }
    const byte=()=>take(1)[0];
    function u29() {
      let n=0;
      for(let i=0;i<3;i++) { const b=byte(); n=(n<<7)|(b&127); if(!(b&128)) return n; }
      return (n<<8)|byte();
    }
    function str() {
      const n=u29();
      if (!(n&1)) {
        const ref=strings[n>>1];
        if(!ref) throw Error('存档中的字符串引用无效。');
        ref.refs++; return {text:ref.text, inline:false, ref};
      }
      const text=decode.decode(take(n>>1));
      const entry={text,inline:true,refs:0};
      if(n>1) strings.push(entry);
      return entry;
    }
    function objectRef(n) {
      const node=objects[n>>1];
      if(!node) throw Error('存档中的对象引用无效。');
      return node;
    }
    function value(depth=0) {
      if (depth>100) throw Error('存档的嵌套层数过多。');
      const start=at, type=byte(), node={start,type};
      const nested=()=>value(depth+1);
      switch(type) {
        case 0: case 1: node.data=null; break;
        case 2: case 3: node.data=type===3; break;
        case 4: {const n=u29(); node.data=n&0x10000000 ? n-0x20000000 : n; break;}
        case 5: take(8); node.data=view.getFloat64(at-8); break;
        case 6: node.string=str(); node.data=node.string.text; break;
        case 7: case 11: case 12: {
          const n=u29(); if(!(n&1)) return objectRef(n);
          objects.push(node); node.data=take(n>>1); break;
        }
        case 8: {
          const n=u29(); if(!(n&1)) return objectRef(n);
          objects.push(node); take(8); node.data=view.getFloat64(at-8); break;
        }
        case 9: {
          const n=u29(); if(!(n&1)) return objectRef(n);
          objects.push(node); node.fields=new Map(); node.items=[];
          for(let key=str().text;key;key=str().text) node.fields.set(key,nested());
          for(let i=0;i<n>>1;i++) node.items.push(nested());
          break;
        }
        case 10: {
          const n=u29(); if(!(n&1)) return objectRef(n);
          let trait;
          if(!(n&2)) {trait=traits[n>>2]; if(!trait) throw Error('存档中的对象类型引用无效。');}
          else {
            if(n&4) throw Error('暂不支持此存档的自定义对象格式。');
            const name=str().text, keys=[];
            for(let i=0;i<n>>4;i++) keys.push(str().text);
            trait={name,keys,dynamic:Boolean(n&8)}; traits.push(trait);
          }
          objects.push(node); node.fields=new Map();
          for(const key of trait.keys) node.fields.set(key,nested());
          if(trait.dynamic) for(let key=str().text;key;key=str().text) node.fields.set(key,nested());
          break;
        }
        default: throw Error('暂不支持此存档中的 AMF 类型 '+type+'。');
      }
      node.end=at; return node;
    }
    if(bytes.length<28 || bytes.length>16*1024*1024 ||
       MAGIC.some((b,i)=> (i<2||i>=6)&&bytes[i]!==b) || view.getUint32(2)!==bytes.length-6)
      throw Error('请选择完整的 Flash .sol 存档文件。');
    at=16; take(2); const name=decode.decode(take(view.getUint16(16)));
    if(name!=='zmxy3_offline') throw Error('此文件不是当前造梦西游3离线版的存档。');
    take(4); if(view.getUint32(at-4)!==3) throw Error('仅支持 AMF3 版存档。');
    const fields=new Map();
    while (at<bytes.length) {
      const key=str().text;
      if(!key||fields.has(key)) throw Error('存档字段无效。');
      fields.set(key,value());
      if(byte()!==0) throw Error('存档字段分隔符无效。');
    }
    const rawSlots=fields.get('slots')?.fields;
    if(!rawSlots) throw Error('存档里找不到槽位列表。');
    const slots=Array.from(rawSlots).filter(([id])=>/^[0-5]$/.test(id)).flatMap(([id,node])=>{
      const date=node.fields?.get('datetime')?.data;
      const title=node.fields?.get('title')?.data;
      const data=node.fields?.get('data')?.fields;
      if(!data) return [];
      const players=[1,2].flatMap((num)=>{
        const attrs=data.get('player'+num+'_obj')?.fields;
        if(!attrs) return [];
        return [{num,attrs}];
      });
      return [{id,title:title||fields.get('title_'+id)?.data||'未命名角色',date:date||fields.get('date_'+id)?.data||'',data,
        players:players.length?players:[{num:1,attrs:data}]}];
    }).sort((a,b)=>Number(a.id)-Number(b.id));
    return {name,bytes,slots};
  }

  function makeU29(n) {
    if(n<128) return [n];
    if(n<16384) return [(n>>7)|128,n&127];
    if(n<2097152) return [(n>>14)|128,((n>>7)&127)|128,n&127];
    return [(n>>22)|128,((n>>15)&127)|128,((n>>8)&127)|128,n&255];
  }

  function statFields(slot, player) {
    return Object.entries(STATS).flatMap(([key,label])=>{
      const node=player.attrs.get(key) || (player.num===1 ? slot.data.get(key):null);
      return node && [4,5].includes(node.type) && Number.isSafeInteger(node.data) ? [{key,label,node}]:[];
    });
  }

  function bags(player) {
    return Object.entries(BAGS).flatMap(([key,label])=>{
      const node=player.attrs.get(key);
      if(!node || node.type!==6) return [];
      const records=node.data.split('}');
      const rows=records.flatMap((record,index)=>{
        const cells=record.split('|');
        if(cells.length<23 || !cells[2]) return [];
        const q=/^\d+$/.test(cells[22]) ? Number(cells[22]) : null;
        const meta=globalThis.PromeItems?.[cells[2]];
        return [{index,name:cells[1]||meta?.[0]||cells[2],code:cells[2],role:meta?.[1]||'',
          quality:meta?.[2]||'',attack:cells[9],quantity:q}];
      });
      return [{key,label,node,records,rows,editable:node.string.inline && node.string.refs===0 && node.data.length>0}];
    });
  }

  function editsToBytes(doc, edits) {
    if (!edits.size) return doc.bytes.slice();
    const patches=[];
    for(const [node, data] of edits) {
      let next;
      if (node.type===4 || node.type===5) {
        if (!Number.isSafeInteger(data) || data<0 || data>2147483647) throw Error('数值超出可写范围。');
        if(node.type===4 && data<0x10000000) next=Uint8Array.of(4,...makeU29(data));
        else {next=new Uint8Array(9); next[0]=5; new DataView(next.buffer).setFloat64(1,data);}
      } else if (node.type===6 && node.string.inline && node.string.refs===0 && node.data && data) {
        const raw=encode.encode(data);
        const prefix=Uint8Array.of(6,...makeU29((raw.length<<1)|1));
        next=new Uint8Array(prefix.length+raw.length); next.set(prefix); next.set(raw,prefix.length);
      } else { throw Error('此字段不能独立写回。'); }
      patches.push({start:node.start,end:node.end,next});
    }
    patches.sort((a,b)=>a.start-b.start);
    const out=new Uint8Array(doc.bytes.length+patches.reduce((acc,p)=>acc+p.next.length-p.end+p.start,0));
    let start=0, dest=0;
    for(const patch of patches) {
      if(patch.start<start) throw Error('修改的数据范围有重叠。');
      const prefix=doc.bytes.subarray(start,patch.start);
      out.set(prefix,dest); dest+=prefix.length;
      out.set(patch.next,dest); dest+=patch.next.length;
      start=patch.end;
    }
    out.set(doc.bytes.subarray(start),dest);
    new DataView(out.buffer).setUint32(2,out.length-6);
    parse(out);
    return out;
  }
  root.PromeSave={parse,statFields,bags,editsToBytes, BAGS, STATS};
})(globalThis);
