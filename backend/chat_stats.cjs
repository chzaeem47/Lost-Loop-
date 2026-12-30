'use strict';
// Publish only the two counters in the existing participant-only conversation.
// Do not grant profile reads or let clients edit conversation documents.
function stats(d) {
  const points=d?.llVerifiedPoints, total=d?.llConfirmedReturns;
  return Number.isSafeInteger(points) && points>0 && Number.isSafeInteger(total) && total>=points
    ? {points,total} : {points:0,total:0};
}
async function sync(db,ref) {
  return db.runTransaction(async tx=>{
    const room=(await tx.get(ref)).data();
    if(!room)return;
    const {ownerId:a,requesterId:b,participants:p}=room;
    if(!Array.isArray(p)||p.length!==2||p[0]!==a||p[1]!==b||a===b||
      [a,b].some(x=>typeof x!=='string'||!x||x.includes('/')))return;
    const owner=stats((await tx.get(db.collection('users').doc(a))).data());
    const requester=stats((await tx.get(db.collection('users').doc(b))).data());
    const prev=room.llChatStats;
    if(!prev&&!owner.points&&!requester.points)return;
    if(prev && prev.owner?.points===owner.points && prev.owner?.total===owner.total &&
        prev.requester?.points===requester.points && prev.requester?.total===requester.total)return;
    tx.update(ref,{llChatStats:{owner,requester}});
  });
}
function startChatStats(db) {
  const rooms=db.collection('conversations');
  let stopped=false, queue=Promise.resolve();
  const push=fn=>{
    queue=queue.then(async()=>{if(!stopped)await fn();})
      .catch(e=>console.error('Avatar sync failed. Restart worker to retry.',e.message));
  };
  const fail=e=>console.error('Avatar listener stopped. Restart worker.',e.message);
  // Backfill old chats and handle new ones. Ignore our own modifications.
  const stopRooms=rooms.onSnapshot(s=>{
    for(const c of s.docChanges())if(c.type==='added')push(()=>sync(db,c.doc.ref));
  },fail);
  const stopUsers=db.collection('users').where('llVerifiedPoints','>',0).onSnapshot(s=>{
    for(const c of s.docChanges()){
      push(async()=>{
        const matches=await rooms.where('participants','array-contains',c.doc.id).get();
        for(const room of matches.docs)if(!stopped)await sync(db,room.ref);
      });
    }
  },fail);
  console.log('Chat avatar sync active');
  return async()=>{stopped=true;stopRooms();stopUsers();await queue;};
}
module.exports={startChatStats,sync,stats};
