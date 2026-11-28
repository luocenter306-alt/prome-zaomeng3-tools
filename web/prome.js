(() => {
  'use strict';
  const $=id=>document.getElementById(id);
  const {parse,statFields,bags,editsToBytes}=PromeSave;
  let doc=null, filename='', sample=false, slotId='0', playerNum=1, section='stats', bagKey='';
  const pending=new Map();

  function el(tag,label,css) {
    const node=document.createElement(tag);
    if(label!==undefined) node.textContent=label;
    if(css) node.className=css;
    return node;
  }
  function message(text='',error=false) {
    $('status').textContent=text;
    $('status').hidden=!text;
    $('status').classList.toggle('error',error);
  }
  function activeSlot() {return doc.slots.find(slot=>slot.id===slotId);}
  function activePlayer(slot) {return slot?.players.find(p=>p.num===playerNum)||slot?.players[0];}
  function loadBytes(bytes,name,isSample=false) {
    const next=parse(bytes);
    if(pending.size && !confirm('打开另一份存档会丢弃当前未导出的改动。继续吗？')) return;
    doc=next; filename=name; sample=isSample; pending.clear();
    slotId=doc.slots[0]?.id??'0'; playerNum=1; section='stats'; bagKey='';
    $('empty').hidden=true; $('editor').hidden=false;
    message(sample?'已打开虚构示例，适合试用导出流程。':'');
    render();
  }
  async function loadFile(file) {
    if(!file) return;
    try {
      if(file.size>16*1024*1024) throw Error('文件超过 16 MB，请选择游戏的 .sol 存档。');
      loadBytes(await file.arrayBuffer(),file.name);
    } catch(err) {message(err.message+' 可以重新选择文件。',true);}
  }
  function option(value,label) {return new Option(label,value);}

  function render() {
    const slot=activeSlot(), player=activePlayer(slot);
    $('slotCount').textContent=doc.slots.length+' / 6';
    $('slots').replaceChildren();
    for(let i=0;i<6;i++) {
      const id=String(i), current=doc.slots.find(s=>s.id===id), btn=el('button',undefined,'slot');
      btn.type='button';
      btn.setAttribute('aria-current',id===slotId?'true':'false');
      btn.append(el('span',String(i+1),'slot-num'),el('strong',current?.title||'空存档'));
      btn.onclick=()=>{slotId=id; playerNum=1; bagKey=''; render();};
      $('slots').append(btn);
    }
    $('slotTitle').textContent=slot?.title||'空存档';
    $('fileMeta').textContent=['槽位 '+(Number(slotId)+1),filename,slot?.date].filter(Boolean).join('  ·  ');
    $('content').hidden=!player; $('emptySlot').hidden=!!player;
    if(player) {
      $('playerLabel').hidden=slot.players.length<2;
      $('player').replaceChildren(...slot.players.map(p=>option(p.num,p.num+'P')));
      $('player').value=player.num;
      for(const button of $('sections').querySelectorAll('button'))
        button.setAttribute('aria-pressed',button.dataset.section===section?'true':'false');
      $('stats').hidden=section!=='stats'; $('bagSection').hidden=section!=='bags';
      if(section==='stats') renderStats(slot,player);
      else renderBags(slot,player);
    }
    renderPreview();
  }

  function inputFor(change, min, max, disabled=false) {
    const input=el('input');
    input.type='number'; input.min=min; input.max=max; input.step='1';
    input.disabled=disabled; input.value=pending.get(change.id)?.next??change.before;
    input.setAttribute('aria-label',change.title);
    input.addEventListener('change',()=>{
      const val=input.valueAsNumber;
      if(!Number.isSafeInteger(val)||val<min||val>max) {
        message(change.title+'请输入 '+min+' 至 '+max+' 的整数。',true);
        input.value=pending.get(change.id)?.next??change.before;
        return;
      }
      if(val===change.before) pending.delete(change.id);
      else pending.set(change.id,{...change,next:val});
      message();
      renderPreview();
    });
    return input;
  }
  function location(slot,player) {return '槽位 '+(Number(slot.id)+1)+' · '+player.num+'P';}
  function renderStats(slot,player) {
    $('stats').replaceChildren();
    const fields=statFields(slot,player);
    for(const {key,label,node} of fields) {
      const row=el('div',undefined,'stat-row');
      const input=inputFor({id:'stat-'+node.start,key,title:label,before:node.data,node,
        slotId:slot.id,playerNum:player.num,place:location(slot,player)},
        key==='curLevel'?1:0,key==='curLevel'?300:2147483647);
      input.id='stat-'+key;
      const title=el('label',label);
      title.htmlFor=input.id; row.append(title,input); $('stats').append(row);
    }
    if(!fields.length) $('stats').append(el('p','这个角色没有可编辑的属性。','blank'));
  }
  function renderBags(slot,player) {
    const list=bags(player);
    const bag=list.find(b=>b.key===bagKey)||list[0];
    $('bag').replaceChildren(...list.map(b=>option(b.key,b.label+'（'+b.rows.length+'）')));
    $('table').replaceChildren();
    if(!bag){$('table').append(el('p','这个角色没有背包记录。','blank')); return;}
    bagKey=bag.key; $('bag').value=bag.key;
    const q=$('query').value.trim().toLowerCase();
    const rows=bag.rows.filter(r=>[r.code,r.name].some(v=>v.toLowerCase().includes(q)));
    if(!rows.length){$('table').append(el('p',q?'没有匹配的物品。':'这个分类没有物品。','blank')); return;}
    const table=el('table'), head=el('thead'), heading=el('tr'), body=el('tbody');
    for(const name of ['物品','攻击','数量']) {const th=el('th',name); th.scope='col'; heading.append(th);}
    head.append(heading);
    table.append(head,body);
    for(const row of rows) {
      const line=el('tr'), item=el('td',row.name);
      item.append(el('small',[row.code,row.role,row.quality].filter(Boolean).join(' · ')));
      const attack=el('td',row.attack||'—'), qty=el('td');
      if(row.quantity!==null && bag.editable && bag.key==='bagdjSaveString') {
        qty.append(inputFor({id:'item-'+bag.node.start+'-'+row.index,title:row.name+' 数量',
          before:row.quantity,node:bag.node,bag,index:row.index,slotId:slot.id,
          playerNum:player.num,place:location(slot,player)},1,9999));
      } else qty.textContent=row.quantity??'—';
      line.append(item,attack,qty); body.append(line);
    }
    $('table').append(table);
    if(bag.key==='bagdjSaveString' && !bag.editable)
      $('table').append(el('p','这份材料记录与其他字段共享，Prome 会保留它的原值。','blank'));
  }
  function renderPreview() {
    $('changeCount').textContent=pending.size+' 项';
    $('export').disabled=!pending.size; $('reset').disabled=!pending.size;
    $('changes').replaceChildren();
    if(!pending.size) $('changes').append(el('p','改动会显示在这里，导出前可以单项撤销。','muted'));
    for(const c of pending.values()) {
      const row=el('div',undefined,'change-row'), summary=el('div'), undo=el('button','撤销');
      summary.append(el('b',c.title),el('small',c.place),el('strong',c.before+' → '+c.next));
      undo.type='button'; undo.setAttribute('aria-label','撤销'+c.title);
      undo.onclick=()=>{pending.delete(c.id); render();};
      row.append(summary,undo); $('changes').append(row);
    }
  }
  function exportBytes() {
    const edits=new Map(), bagChanges=new Map();
    for(const c of pending.values()) {
      if(!c.bag) {edits.set(c.node,c.next); continue;}
      if(!bagChanges.has(c.node)) bagChanges.set(c.node,c.bag.records.slice());
      const records=bagChanges.get(c.node), cells=records[c.index].split('|');
      cells[22]=String(c.next); records[c.index]=cells.join('|');
    }
    for(const [node,records] of bagChanges) edits.set(node,records.join('}'));
    const out=editsToBytes(doc,edits), checked=parse(out);
    for(const c of pending.values()) {
      const slot=checked.slots.find(s=>s.id===c.slotId);
      const player=slot?.players.find(p=>p.num===c.playerNum);
      if(!player) throw Error('重新读取副本时找不到目标角色。');
      const actual=c.bag?bags(player).find(b=>b.key===c.bag.key)?.rows.find(r=>r.index===c.index)?.quantity
        :statFields(slot,player).find(s=>s.key===c.key)?.node.data;
      if(actual!==c.next) throw Error('重新读取副本时发现“'+c.title+'”的值不一致。');
    }
    return out;
  }
  function download(bytes,name) {
    const link=el('a');
    const url=URL.createObjectURL(new Blob([bytes],{type:'application/octet-stream'}));
    link.href=url; link.download=name; document.body.append(link); link.click(); link.remove();
    setTimeout(()=>URL.revokeObjectURL(url),1000);
  }
  function demoBytes() {
    const out=[0,191,0,0,0,0,84,67,83,79,0,4,0,0,0,0,0,13,...new TextEncoder().encode('zmxy3_offline'),0,0,0,3];
    const enc=new TextEncoder();
    function small(n) {if(n>=128) out.push((n>>7)|128,n&127); else out.push(n);}
    function string(v) {const b=enc.encode(v); small((b.length<<1)|1); for(const x of b)out.push(x);}
    function val(v) {
      if(typeof v==='string') {out.push(6); string(v);}
      else if(typeof v==='number') {out.push(4); small(v);}
      else {out.push(10,11,1); for(const [k,x] of Object.entries(v)){string(k);val(x);} out.push(1);}
    }
    function item(code,type,attack=0,qty=1) {
      const f=Array(28).fill('0'); f[1]=f[5]=f[6]='';
      f[2]=code; f[3]=type; f[9]=attack; f[22]=qty; return f.join('|');
    }
    string('slots');
    val({0:{title:'示例角色',date:'',data:{player1_obj:{curLevel:17,curExp:450,lhValue:620,luckdata:9,
      bagSaveString:[item('demo_blade','zbwq',20),item('demo_charm','zbsp',12)].join('}'),
      curSaveString:item('demo_coat','zbwq',36),bagdjSaveString:[item('demo_thread','zbwp',0,8),item('demo_ore','zbwp',0,3)].join('}'),bagszSaveString:''}}}});
    out.push(0);
    const bytes=Uint8Array.from(out); new DataView(bytes.buffer).setUint32(2,bytes.length-6);
    return bytes;
  }

  for(const id of ['open','openEmpty']) $(id).onclick=()=>$('file').click();
  $('file').onchange=e=>{loadFile(e.target.files[0]); e.target.value='';};
  $('demo').onclick=()=>{try{loadBytes(demoBytes(),'Prome-演示.sol',true);}catch(err){message(err.message,true);}};
  $('player').onchange=e=>{playerNum=Number(e.target.value);bagKey='';render();};
  $('bag').onchange=e=>{bagKey=e.target.value;renderBags(activeSlot(),activePlayer(activeSlot()));};
  $('query').oninput=()=>renderBags(activeSlot(),activePlayer(activeSlot()));
  $('sections').onclick=e=>{
    const key=e.target.closest('button')?.dataset.section;
    if(key){section=key;render();}
  };
  $('backup').onclick=()=>download(doc.bytes,sample?'Prome-演示-原档.sol':'Prome-原档备份.sol');
  $('export').onclick=()=>{
    try {download(exportBytes(),sample?'Prome-演示-副本.sol':'Prome-存档副本.sol'); message('重新读取校验通过，副本已交给浏览器下载。');}
    catch(err){message('导出失败。'+err.message,true);}
  };
  $('reset').onclick=()=>{pending.clear(); message(); render();};
  window.addEventListener('dragover',e=>{
    if(e.dataTransfer.types.includes('Files')){e.preventDefault();$('empty').classList.add('drag');}
  });
  window.addEventListener('dragleave',e=>{if(!e.relatedTarget)$('empty').classList.remove('drag');});
  window.addEventListener('drop',e=>{
    if(e.dataTransfer.files.length){e.preventDefault();$('empty').classList.remove('drag');loadFile(e.dataTransfer.files[0]);}
  });
  window.addEventListener('beforeunload',e=>{if(pending.size){e.preventDefault();e.returnValue='';}});
})();
