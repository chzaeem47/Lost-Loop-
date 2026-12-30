'use strict';
// In-memory transaction simulation. No credentials or Firebase connection required.
const assert=require('node:assert/strict');
const {processCommand,pairKey,HOURS72}=require('./verified_returns.cjs');
const store=new Map();
let ms=1000000, seq=0;
function now(){const n=ms;return {toMillis:()=>n,isEqual:o=>o.toMillis()===n};}
const col=base=>({doc:id=>({id,path:base+'/'+id,collection:s=>col(base+'/'+id+'/'+s)})});
const db={collection:col,runTransaction:async fn=>{
  const writes=[];
  const result=await fn({
    get:async ref=>{
      assert.equal(writes.length,0,'reads before writes');
      const data=store.get(ref.path);
      return {data:()=>data,exists:!!data,readTime:now()};
    },
    update:(r,d)=>{assert(store.has(r.path));writes.push(()=>store.set(r.path,{...store.get(r.path),...d}));},
    create:(r,d)=>{assert(!store.has(r.path));writes.push(()=>store.set(r.path,d));},
    set:(r,d)=>writes.push(()=>store.set(r.path,d)),
    delete:r=>writes.push(()=>store.delete(r.path))
  });
  writes.forEach(f=>f());return result;
}};
function room(id,f='a',r='b'){
  const chat=id+'_'+r;
  if(!store.has('listings/'+id))store.set('listings/'+id,{type:'found',status:'active',ownerId:f,createdAt:now(),updatedAt:now(),title:'Keys'});
  store.set('conversations/'+chat,{listingId:id,ownerId:f,requesterId:r,participants:[f,r],createdAt:now(),listingTitle:'Keys'});
  return chat;
}
const current=c=>store.get('conversations/'+c).handover?.token;
async function act(chatId,actor,action,result,token=action==='request'?'':current(chatId)){
  const ref=col('llReturnActions').doc('j'+(++seq));
  store.set(ref.path,{chatId,actor,action,token,status:'queued'});
  assert.equal(await processCommand(db,ref,now),result,action+' '+result);
  assert.equal(await processCommand(db,ref,now),'ignored');
}
async function hand(id,f,r,result){
  const c=room(id,f,r);
  await act(c,f,'request','pending');
  await act(c,r,'accept',result);
  assert.equal(store.get('listings/'+id).status,'resolved');
}
(async()=>{
  for(const uid of ['a','b','c'])store.set('users/'+uid,{returnStreak:99});
  const a=room('one'), b=room('one','a','c');
  await act(room('self','a','a'),'a','request','invalid');
  await act(a,'c','request','forbidden');
  await act(a,'b','request','forbidden');
  await act(a,'a','request','pending');
  const old=current(a);
  await act(a,'a','accept','forbidden');
  await act(a,'c','accept','forbidden');
  await act(b,'a','request','pendingElsewhere');
  await act(a,'b','decline','declined');
  await act(a,'a','request','pending');
  await act(a,'b','accept','stale',old);
  await act(a,'a','cancel','cancelled');
  assert.equal(store.get('users/a').llVerifiedPoints,undefined);
  await act(a,'a','request','pending');
  await act(a,'b','accept','rewarded');
  await act(a,'b','accept','stale');
  store.get('listings/one').status='active';
  await act(a,'a','request','already');
  ms+=HOURS72-1;
  await hand('two','a','b','cooldown');
  await hand('three','b','a','cooldown');
  assert.equal(store.get('users/b').llVerifiedPoints,0);
  assert.equal(store.get('users/b').llConfirmedReturns,1);
  await hand('four','a','c','rewarded');
  ms++;
  await hand('five','a','b','rewarded');
  assert.equal(store.get('users/a').llVerifiedPoints,3);
  assert.equal(store.get('users/a').llConfirmedReturns,4);
  assert.equal(pairKey('a','b'),pairKey('b','a'));
  const lost=room('lost');
  store.get('listings/lost').type='lost';
  await act(lost,'a','request','unavailable');
  const test=room('test');
  await act(test,'a','request','pending');
  store.get('listings/test').status='resolved';
  await act(test,'b','accept','expired');
  store.get('listings/test').status='active';
  await act(test,'a','request','pending');
  ms++;
  store.get('listings/test').updatedAt=now();
  await act(test,'b','accept','expired');
  await act(test,'a','request','pending');
  store.set('users/b/blocked/a',{});
  await act(test,'b','accept','expired');
  await act(test,'a','request','blocked');
  assert.equal(store.get('users/a').llVerifiedPoints,3);
  assert.equal(store.get('users/a').llConfirmedReturns,4);
  console.log('PASS:',seq,'simulated actions plus replays. No Firebase writes.');
})().catch(e=>{console.error(e);process.exitCode=1});
