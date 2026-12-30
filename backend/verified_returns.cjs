'use strict';
// Only this Admin process may write handover state, receipts, cooldowns and counters.
const {createHash} = require('node:crypto');
const HOURS72 = 72*60*60*1000;
const validId = s => typeof s === 'string' && s.length > 0 && !s.includes('/') && s !== '.' && s !== '..';
const pairKey = (a,b) => createHash('sha256').update(JSON.stringify([a,b].sort())).digest('hex');
const equalTime = (a,b) => !!a && !!b && a.isEqual(b);

async function processCommand(db, ref, stamp) {
  return db.runTransaction(async tx => {
    const job = await tx.get(ref);
    const cmd = job.data();
    if (!cmd || cmd.status !== 'queued') return 'ignored';
    const finish = result => {
      tx.update(ref,{status:'done',result,processedAt:stamp()});
      return result;
    };
    const {chatId,actor,action,token} = cmd;
    if (![chatId,actor].every(validId)) return finish('invalid');
    const chatRef = db.collection('conversations').doc(chatId);
    const room = (await tx.get(chatRef)).data();
    if (!room) return finish('unavailable');
    const {ownerId:f,requesterId:r,listingId:id,handover:h} = room;
    if (![f,r,id].every(validId) || f===r || chatId!==id+'_'+r ||
        !Array.isArray(room.participants) || room.participants.length!==2 ||
        room.participants[0]!==f || room.participants[1]!==r) return finish('invalid');
    const request = action==='request';
    if (!['request','cancel','accept','decline'].includes(action) ||
        actor !== (request || action==='cancel' ? f : r)) return finish('forbidden');
    if (request ? token!=='' : (!h || h.state!=='pending' || h.token!==token)) return finish('stale');
    const lockRef = db.collection('llReturnLocks').doc(id);
    const lock = (await tx.get(lockRef)).data();
    const receipt = db.collection('llReturnReceipts').doc(id);
    if ((await tx.get(receipt)).exists) return finish('already');
    if (!request && (lock?.token!==token || lock.chatId!==chatId)) return finish('stale');
    const close = state => {
      tx.update(chatRef,{handover:{state,token,at:stamp()}});
      tx.delete(lockRef);
      return finish(state);
    };
    if (action==='cancel') return close('cancelled');
    if (action==='decline') return close('declined');
    const listingRef = db.collection('listings').doc(id);
    const listing = (await tx.get(listingRef)).data();
    const ok = listing && listing.ownerId===f && listing.type==='found' &&
      listing.status==='active' && listing.updatedAt && listing.createdAt &&
      listing.title===room.listingTitle && room.createdAt &&
      listing.createdAt.toMillis()<=room.createdAt.toMillis();
    if (!ok) return request ? finish('unavailable') : close('expired');
    if (!request && !equalTime(lock.version,listing.updatedAt)) return close('expired');
    for (const [a,b] of [[f,r],[r,f]]) {
      if ((await tx.get(db.collection('users').doc(a).collection('blocked').doc(b))).exists)
        return request ? finish('blocked') : close('expired');
    }
    if (request) {
      if (lock) return finish('pendingElsewhere');
      tx.create(lockRef,{token:ref.id,chatId,version:listing.updatedAt});
      tx.update(chatRef,{handover:{state:'pending',token:ref.id,at:stamp()}});
      return finish('pending');
    }
    const pair = db.collection('llReturnPairs').doc(pairKey(f,r));
    const last = (await tx.get(pair)).data()?.lastReward;
    // readTime comes from Firestore. Never trust a phone or laptop clock.
    const rewarded = !last || job.readTime.toMillis()-last.toMillis() >= HOURS72;
    const user = db.collection('users').doc(f);
    const profile = (await tx.get(user)).data();
    if (!profile) return finish('profile');
    const total = profile.llConfirmedReturns ?? 0;
    const points = profile.llVerifiedPoints ?? 0;
    if (![total,points].every(x=>Number.isSafeInteger(x)&&x>=0) || points>total)
      return finish('profile');
    tx.create(receipt,{finder:f,recipient:r,chatId,confirmedAt:stamp(),rewarded,token});
    if (rewarded) tx.set(pair,{lastReward:stamp()});
    tx.update(user,{llConfirmedReturns:total+1,llVerifiedPoints:points+Number(rewarded)});
    tx.update(listingRef,{status:'resolved',updatedAt:stamp()});
    return close(rewarded?'rewarded':'cooldown');
  });
}
module.exports = {processCommand, pairKey, HOURS72};

// Read the project and credentials before initializing Firebase or starting listeners.
function readWorkerConfig(dir, load) {
  const fs = load('node:fs');
  const path = load('node:path');
  const envPath = path.join(dir, '.env');
  let local = {};
  if (fs.existsSync(envPath)) {
    const parse = load('node:util').parseEnv || load('dotenv').parse;
    try {
      local = parse(fs.readFileSync(envPath, 'utf8').replace(/^\uFEFF/, ''));
    } catch {
      throw Error('Cannot read backend/.env. Check its format and file permissions.');
    }
  }
  const shellId = process.env.FIREBASE_PROJECT_ID?.trim();
  const fileId = local.FIREBASE_PROJECT_ID?.trim();
  if (shellId && fileId && shellId !== fileId) {
    throw Error('FIREBASE_PROJECT_ID differs between this terminal and backend/.env.');
  }
  const projectId = shellId || fileId;
  if (!projectId || !/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(projectId)) {
    throw Error('Set a valid FIREBASE_PROJECT_ID in backend/.env or the environment.');
  }

  // Prefer an explicit credential path. Relative .env paths start at backend/.
  const fromShell = process.env.GOOGLE_APPLICATION_CREDENTIALS?.trim();
  const file = fromShell ? path.resolve(fromShell) :
    local.GOOGLE_APPLICATION_CREDENTIALS?.trim() ?
      path.resolve(dir, local.GOOGLE_APPLICATION_CREDENTIALS.trim()) : null;
  const json = process.env.FIREBASE_SERVICE_ACCOUNT_JSON || local.FIREBASE_SERVICE_ACCOUNT_JSON;
  const fallback = path.join(load('node:os').homedir(), 'LostLoopSecrets', 'serviceAccountKey.json');
  let key;
  try {
    const raw = file || !json ? fs.readFileSync(file || fallback, 'utf8') : json;
    key = JSON.parse(raw.replace(/^\uFEFF/, ''));
  } catch {
    throw Error('Cannot load service account JSON. Check GOOGLE_APPLICATION_CREDENTIALS, FIREBASE_SERVICE_ACCOUNT_JSON or the LostLoopSecrets key file.');
  }
  if (key?.project_id !== projectId) {
    throw Error('Service account project does not match FIREBASE_PROJECT_ID. Check the selected credentials.');
  }
  if (key.type !== 'service_account' || !key.client_email || typeof key.private_key !== 'string') {
    throw Error('Expected Firebase service account credentials.');
  }
  try {
    key.private_key = key.private_key.replace(/\\n/g, '\n');
    load('node:crypto').createPrivateKey(key.private_key);
  } catch {
    throw Error('Invalid service account private key format.');
  }
  return {projectId, key};
}

async function start(){
  const args = process.argv.slice(2);
  if (args.length && (args.length !== 1 || args[0] !== '--check-config')) {
    throw Error('Usage: node verified_returns.cjs [--check-config]');
  }
  const {projectId, key} = readWorkerConfig(__dirname, require);
  if (args[0] === '--check-config') {
    console.log('Config OK | ' + projectId + ' | local checks only');
    return;
  }
  const {initializeApp,cert} = require('firebase-admin/app');
  const {getFirestore,FieldValue} = require('firebase-admin/firestore');
  const db = getFirestore(initializeApp({credential:cert(key),projectId}));
  const stopChatStats = require('./chat_stats.cjs').startChatStats(db);
  const queue = db.collection('llReturnActions').where('status','==','queued');
  let chain = Promise.resolve(), stopping=false;
  const tasks=new Set();
  function schedule(ref){
    if(stopping || tasks.has(ref.id)) return;
    tasks.add(ref.id);
    chain=chain.then(async()=>{
      const result=await processCommand(db,ref,()=>FieldValue.serverTimestamp());
      if(result!=='ignored') console.log('Handover:',result);
    }).catch(e=>console.error('Will retry pending action:',e.message)).finally(()=>tasks.delete(ref.id));
  }
  const stop=queue.onSnapshot(s=>{
    for(const c of s.docChanges()) if(c.type!=='removed')schedule(c.doc.ref);
  },e=>{console.error('Listener stopped. Polling every 60s.',e.message);});
  const retry=setInterval(()=>queue.get().then(s=>s.forEach(d=>schedule(d.ref))).catch(e=>console.error(e.message)),60000);
  console.log('Verified returns worker active | ' + projectId + ' | 72 hours');
  process.once('SIGINT',async()=>{stopping=true;clearInterval(retry);stop();await chain;await stopChatStats();await db.terminate();});
}
if(require.main===module)start().catch(e=>{console.error(e.message);process.exitCode=1;});
