import assert from 'node:assert/strict';
import {after, before, beforeEach, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {assertFails, assertSucceeds, initializeTestEnvironment} from '@firebase/rules-unit-testing';
import {initializeApp, deleteApp} from 'firebase/app';
import {applyActionCode, confirmPasswordReset, connectAuthEmulator, createUserWithEmailAndPassword, getAuth,
  getIdToken, onAuthStateChanged, reload, sendEmailVerification, sendPasswordResetEmail,
  signInWithEmailAndPassword, signOut} from 'firebase/auth';
import {Bytes, collection, connectFirestoreEmulator, deleteDoc, doc, getDoc, getDocs, getFirestore, increment, onSnapshot, query, runTransaction,
  serverTimestamp, setDoc, Timestamp, updateDoc, where, writeBatch} from 'firebase/firestore';

const projectId = 'demo-vertex-mobile';
const authOrigin = 'http://127.0.0.1:9099';
const minute = 60000;
const empty = '0'.repeat(1500);
const tz = new Intl.DateTimeFormat('en-GB', {
  timeZone:'Africa/Cairo', year:'numeric', month:'numeric', day:'numeric',
  hour:'numeric', minute:'numeric', hourCycle:'h23', timeZoneName:'shortOffset',
});
const parts = value => Object.fromEntries(tz.formatToParts(value).map(p => [p.type,p.value]));
const offset = millis => Number(parts(new Date(millis)).timeZoneName.replace('GMT',''));
const upcomingHour = Math.ceil((Date.now()+3*60*minute)/(60*minute))*60*minute;
const remoteHour = upcomingHour + 3*86400000;

function slot(start, duration=60, field='pitch') {
  const local=parts(new Date(start));
  const day=Date.UTC(Number(local.year), Number(local.month)-1, Number(local.day));
  const from=(start-day)/minute+180;
  return {start:Timestamp.fromMillis(start),end:Timestamp.fromMillis(start+duration*minute),
    day:Timestamp.fromMillis(day),calendar:field+'_'+day,from,to:from+duration};
}

let env;
before(async () => {
  assert.match(process.env.FIRESTORE_EMULATOR_HOST ?? '', /^(127\.0\.0\.1|localhost):\d+$/);
  assert.match(process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '', /^(127\.0\.0\.1|localhost):\d+$/);
  for (const key of ['GCLOUD_PROJECT','GOOGLE_CLOUD_PROJECT']) {
    if (process.env[key]) assert.equal(process.env[key],projectId);
  }
  env = await initializeTestEnvironment({projectId,
    firestore:{rules:readFileSync('firestore.rules','utf8')}});
});
after(async () => { await env?.cleanup(); });

const token = id => ({email:id+'@example.test',email_verified:true});
const user = (id, verified=true) => env.authenticatedContext(id,{...token(id),email_verified:verified}).firestore();
const read = (db, collection, id) => getDoc(doc(db,collection,id));
const profile = (id, role, extra={}) => ({
  name:id, email:token(id).email, phone:'', role, banned:false,
  warnings:0, createdAt:serverTimestamp(), ...extra,
});
const venue = {
  ownerId:'owner',name:'Test club',governorate:'Cairo',district:'Maadi',address:'Road Nine',
  latitude:29.96, longitude:31.25, sports:['football'], amenities:['Parking'],
  sportCounts:{football:0,padel:0},sportChange:'',
};
const field = {
  facilityId:'club',ownerId:'owner',name:'Pitch',sport:'football',format:5,price:450,
  hours:Array.from({length:7},()=>({open:0,close:1440})),minutes:60,
  status:'active',rules:'',photos:[],deposit:null,ratingCount:0,ratingSum:0,
};

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async ctx => {
    const db=ctx.firestore();
    await Promise.all([
      setDoc(doc(db,'users','customer'),profile('customer','player')),
      setDoc(doc(db,'users','other'),profile('other','player')),
      setDoc(doc(db,'users','owner'),profile('owner','owner')),
      setDoc(doc(db,'users','owner2'),profile('owner2','owner')),
      setDoc(doc(db,'users','admin'),profile('admin','admin')),
      setDoc(doc(db,'ownerDirectory','owner'),{active:true}),
      setDoc(doc(db,'ownerDirectory','owner2'),{active:true}),
      setDoc(doc(db,'facilities','club'),{...venue,sportCounts:{football:1,padel:0}}),
      setDoc(doc(db,'fields','pitch'),field),
    ]);
  });
});

function createField(db,id,record) {
  const batch=writeBatch(db);
  batch.set(doc(db,'fields',id),record);
  batch.update(doc(db,'facilities',record.facilityId),{
    sportChange:id,['sportCounts.'+record.sport]:increment(1),
  });
  return batch.commit();
}

test('facility and field sport changes enforce exact before-and-after usage',async()=>{
  const owner=user('owner'), outsider=user('owner2');
  const facility=doc(owner,'facilities','club');
  const pitch=doc(owner,'fields','pitch');
  await assertSucceeds(updateDoc(facility,{sports:['football','padel']}));
  await assertFails(updateDoc(facility,{sports:['padel']}));
  await assertFails(updateDoc(pitch,{sport:'padel',format:null}));
  await assertFails(updateDoc(facility,{'sportCounts.football':0,sportChange:'pitch',sports:['padel']}));
  await assertFails(setDoc(doc(owner,'fields','direct'),field));
  await assertFails(createField(outsider,'wrong-owner',field));
  const before=writeBatch(owner);
  before.set(doc(owner,'fields','unpaired-one'),field);
  before.set(doc(owner,'fields','unpaired-two'),field);
  before.update(facility,{sportChange:'unpaired-one','sportCounts.football':increment(1)});
  await assertFails(before.commit());

  await assertSucceeds(updateDoc(pitch,{status:'inactive'}));
  await assertFails(updateDoc(facility,{sports:['padel']}));
  const reassign=writeBatch(owner);
  reassign.update(pitch,{sport:'padel',format:null});
  reassign.update(facility,{sportChange:'pitch',sports:['padel'],
    'sportCounts.football':increment(-1),'sportCounts.padel':increment(1)});
  await assertSucceeds(reassign.commit());
  assert.deepEqual((await getDoc(facility)).data().sportCounts,{football:0,padel:1});
  await assertFails(updateDoc(facility,{sports:['football']}));
  await assertSucceeds(createField(owner,'court',{...field,sport:'padel',format:null}));
  assert.deepEqual((await getDoc(facility)).data().sportCounts,{football:0,padel:2});
});

test('concurrent field creation and facility sport removal keep the catalogue consistent',async()=>{
  const owner=user('owner');
  const otherSession=user('owner');
  const facility=doc(owner,'facilities','club');
  await assertSucceeds(updateDoc(facility,{sports:['football','padel']}));
  const court={...field,sport:'padel',format:null};
  const outcomes=await Promise.allSettled([
    createField(owner,'race-court',court),
    updateDoc(doc(otherSession,'facilities','club'),{sports:['football']}),
  ]);
  assert.equal(outcomes.filter(result=>result.status==='fulfilled').length,1);
  const actual=(await getDoc(facility)).data();
  const created=(await read(owner,'fields','race-court')).exists();
  assert.equal(actual.sportCounts.padel,Number(created));
  assert.equal(actual.sports.includes('padel'),created);
  await Promise.all([createField(owner,'pitch-two',field),createField(otherSession,'pitch-three',field)]);
  assert.equal((await getDoc(facility)).data().sportCounts.football,3);
});

function bookingRecord(start, customer='customer', extra={}) {
  return {...slot(start), fieldId:'pitch',ownerId:'owner',customerId:customer,
    kind:'booking',status:'confirmed',revision:0,fieldName:'Pitch',location:'Maadi, Cairo · Road Nine',
    sport:'football',format:5,price:450,deposit:null,confirmedAt:serverTimestamp(),updatedAt:serverTimestamp(),
    customerName:customer,customerEmail:token(customer).email,customerPhone:'',rated:false,...extra};
}
function event(tx,db,id,record,type) {
  tx.set(doc(db,'bookingEvents',id+'_'+record.revision),{
    bookingId:id,revision:record.revision, members:[record.customerId,record.ownerId],
    customerId:record.customerId,fieldName:record.fieldName,start:record.start,type,createdAt:serverTimestamp(),
  });
}
function replace(mask,b,char) {
  return mask.slice(0,b.from)+char.repeat(b.to-b.from)+mask.slice(b.to);
}
function ledger(tx,db,id,b,mask) {
  tx.set(doc(db,'calendars',b.calendar),{day:b.day,mask,bookingId:id,changedAt:serverTimestamp()});
}
function book(db,id,record,{forge=false,withoutLedger=false}={}) {
  return runTransaction(db,async tx=>{
    const snap=await tx.get(doc(db,'calendars',record.calendar));
    const mask=snap.data()?.mask ?? empty;
    if (!forge && /[12]/.test(mask.slice(record.from,record.to))) throw new Error('Slot occupied');
    if (!withoutLedger) ledger(tx,db,id,record,replace(mask,record,record.kind==='block'?'2':'1'));
    tx.set(doc(db,'bookings',id),record);
    if (record.kind==='booking') event(tx,db,id,record,'confirmed');
  });
}

function move(db,id,target) {
  return runTransaction(db,async tx=>{
    const source=(await tx.get(doc(db,'bookings',id))).data();
    const oldMask=(await tx.get(doc(db,'calendars',source.calendar))).data().mask;
    const nextMask=(await tx.get(doc(db,'calendars',target.calendar))).data()?.mask ?? empty;
    const current={...source,...target,revision:source.revision+1,updatedAt:serverTimestamp()};
    if (source.calendar!==target.calendar) ledger(tx,db,id,source,replace(oldMask,source,'0'));
    const base=source.calendar===target.calendar?replace(oldMask,source,'0'):nextMask;
    ledger(tx,db,id,current,replace(base,current,'1'));
    tx.set(doc(db,'bookings',id),current);
    event(tx,db,id,current,'rescheduled');
  });
}
function cancel(db,id,{late=false,applyWarning=true}={}) {
  return runTransaction(db,async tx=>{
    const prev=(await tx.get(doc(db,'bookings',id))).data();
    const mask=(await tx.get(doc(db,'calendars',prev.calendar))).data().mask;
    const account=late && applyWarning ? (await tx.get(doc(db,'users',prev.customerId))).data():null;
    const updated={...prev,status:'cancelled',revision:prev.revision+1,updatedAt:serverTimestamp(),
      ...(prev.kind==='booking'?{late}:{})};
    ledger(tx,db,id,prev,replace(mask,prev,'0'));
    tx.set(doc(db,'bookings',id),updated);
    if (account) tx.update(doc(db,'users',prev.customerId),{
      warnings:account.warnings+1,banned:account.warnings+1>=3,lastWarning:id,
    });
    if (prev.kind==='booking') event(tx,db,id,updated,late?'late':'cancelled');
  });
}

test('verified access, self registration, private profile and immutable role',async()=>{
  const publicDb=env.unauthenticatedContext().firestore();
  await assertFails(read(publicDb,'fields','pitch'));
  await assertFails(getDocs(collection(publicDb,'users')));
  const newcomer=user('new',false);
  await assertSucceeds(setDoc(doc(newcomer,'users','new'),profile('new','player',{phone:'+201012345678'})));
  await assertFails(setDoc(doc(user('fake'),'users','fake'),profile('fake','admin',{phone:'+201012345678'})));
  await assertFails(updateDoc(doc(user('customer'),'users','customer'),{role:'admin'}));
  await assertFails(read(user('other'),'users','customer'));
  await assertFails(read(newcomer,'fields','pitch'));
  const db=user('customer');
  await assertFails(getDocs(collection(db,'users')));
  await assertFails(updateDoc(doc(db,'users','customer'),{warnings:2}));
  await assertFails(updateDoc(doc(db,'users','owner'),{banned:true}));
  await assertSucceeds(getDocs(query(collection(db,'fields'),where('status','==','active'),where('ownerId','==','owner'))));
  const favorite=doc(db,'users','customer','favorites','pitch');
  await assertSucceeds(setDoc(favorite,{createdAt:serverTimestamp()}));
  await assertFails(read(user('other'),'users','customer'));
  await assertSucceeds(deleteDoc(favorite));
  await assertFails(setDoc(doc(user('empty',false),'users','empty'),profile('empty','player')));
  await assertFails(updateDoc(doc(db,'users','customer'),{phone:'0123'}));
  await assertFails(updateDoc(doc(db,'users','customer'),{phone:'+201912345678'}));
  await assertSucceeds(updateDoc(doc(db,'users','customer'),{phone:'+201012345678'}));
  await assertFails(updateDoc(doc(db,'users','customer'),{phone:''}));
});

test('owner isolation, validated CRUD and atomic schedule block release',async()=>{
  const owner=user('owner'), outsider=user('owner2'), customer=user('customer');
  await assertFails(updateDoc(doc(outsider,'facilities','club'),{name:'Intruder'}));
  await assertFails(updateDoc(doc(owner,'fields','pitch'),{format:9}));
  await assertFails(updateDoc(doc(owner,'fields','pitch'),{sport:'padel',format:null}));
  await assertSucceeds(setDoc(doc(owner,'facilities','club2'),{...venue,name:'Second club'}));
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{price:700,rules:'Check in',photos:['assets/venues/district.jpg']}));
  const photo = Bytes.fromUint8Array(Uint8Array.of(255, 216, 255, 217));
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{photos:[photo]}));
  assert.deepEqual((await read(customer,'fields','pitch')).data().photos[0].toUint8Array(),photo.toUint8Array());
  const replacement = Bytes.fromUint8Array(Uint8Array.of(137, 80, 78, 71));
  await assertFails(updateDoc(doc(outsider,'fields','pitch'),{photos:[replacement]}));
  await assertFails(updateDoc(doc(customer,'fields','pitch'),{photos:[replacement]}));
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{photos:[replacement]}));
  assert.deepEqual((await read(customer,'fields','pitch')).data().photos[0].toUint8Array(),replacement.toUint8Array());
  await assertFails(updateDoc(doc(owner,'fields','pitch'),{
    photos:[Bytes.fromUint8Array(new Uint8Array(204801))],
  }));
  const block={...slot(remoteHour),kind:'block',status:'confirmed',revision:0,
    fieldId:'pitch',ownerId:'owner',customerId:'',confirmedAt:serverTimestamp(),updatedAt:serverTimestamp()};
  await assertSucceeds(book(owner,'block1',block));
  await assertFails(book(customer,'blocked',bookingRecord(remoteHour,'customer',{price:700}),{forge:true}));
  await assertSucceeds(cancel(owner,'block1'));
  await assertSucceeds(book(customer,'released',bookingRecord(remoteHour,'customer',{price:700})));
});

test('Customer reservation and concurrent owner hold cannot occupy the same time',async()=>{
  const owner=user('owner'), customer=user('customer');
  const hold={...slot(remoteHour),kind:'block',status:'confirmed',revision:0,
    fieldId:'pitch',ownerId:'owner',customerId:'',confirmedAt:serverTimestamp(),updatedAt:serverTimestamp()};
  const outcomes=await Promise.allSettled([
    book(owner,'race-block',hold),
    book(customer,'race-booking',bookingRecord(remoteHour)),
  ]);
  assert.equal(outcomes.filter(result=>result.status==='fulfilled').length,1);
  const segment=(await read(owner,'calendars',hold.calendar)).data().mask.slice(hold.from,hold.to);
  assert.equal(segment,(outcomes[0].status==='fulfilled'?'2':'1').repeat(60));
});

test('one of twenty contenders, merge resistance, different-start overlap and realtime notice',async()=>{
  const customer=user('customer'), owner=user('owner');
  await assertFails(book(customer,'no-ledger',bookingRecord(remoteHour),{withoutLedger:true}));
  const incoming = new Promise((resolve,reject) => {
    const unsub=onSnapshot(query(collection(owner,'bookingEvents'),where('members','array-contains','owner')),docs=>{
      if (!docs.empty) { unsub(); resolve(docs.docs[0].data()); }
    },reject);
  });
  const outcomes=await Promise.allSettled(Array.from({length:20},(_,i)=>book(customer,'attempt'+i,bookingRecord(remoteHour))));
  assert.equal(outcomes.filter(r=>r.status==='fulfilled').length,1);
  const notice=await incoming;
  assert.equal(notice.type,'confirmed');
  const winner=notice.bookingId;
  assert.equal((await read(owner,'bookings',winner)).data().customerEmail,token('customer').email);
  await assertFails(read(user('other'),'bookings',winner));
  await assertFails(read(user('owner2'),'bookingEvents',winner+'_0'));
  await assertFails(getDocs(collection(customer,'bookings')));
  await assertFails(deleteDoc(doc(owner,'bookings',winner)));
  await assertFails(updateDoc(doc(customer,'bookings',winner),{status:'cancelled'}));
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{minutes:15,price:900,format:11}));
  await assertFails(book(user('other'),'different',bookingRecord(remoteHour+15*minute,'other',{
    ...slot(remoteHour+15*minute,15),price:900,format:11,
  }),{forge:true}));
  await assertFails(updateDoc(doc(customer,'bookings',winner),{price:1}));
  const stored=(await read(customer,'bookings',winner)).data();
  assert.equal(stored.price,450);
  assert.equal(stored.format,5);
});

test('reschedule and early/late cancellations use trusted time and release atomically',async()=>{
  const db=user('customer');
  await assertSucceeds(book(db,'early',bookingRecord(remoteHour)));
  await assertSucceeds(move(db,'early',slot(remoteHour+86400000)));
  await assertSucceeds(book(user('other'),'old-time-reused',bookingRecord(remoteHour,'other')));
  await assertFails(move(db,'early',slot(remoteHour)));
  assert.equal((await read(db,'bookings','early')).data().start.toMillis(),remoteHour+86400000);
  await assertSucceeds(cancel(db,'early'));
  assert.equal((await read(db,'users','customer')).data().warnings,0);
  for (let i=0;i<3;i++) {
    const id='late'+i;
    await assertSucceeds(book(db,id,bookingRecord(upcomingHour+i*60*minute)));
    await assertFails(move(db,id,slot(remoteHour+2*86400000)));
    if (!i) await assertFails(cancel(db,id,{late:true,applyWarning:false}));
    await assertSucceeds(cancel(db,id,{late:true}));
    if (!i) await assertFails(cancel(db,id,{late:true}));
  }
  assert.equal((await read(db,'users','customer')).data().banned,true);
  await assertFails(read(db,'fields','pitch'));
  await assertFails(book(db,'bypassed',bookingRecord(remoteHour+86400000)));
  await assertSucceeds(updateDoc(doc(user('admin'),'users','customer'),{banned:false,warnings:0}));
  assert.equal((await read(db,'users','customer')).data().warnings,0);
});

test('deposit payment is external; only an overdue owner may cancel',async()=>{
  const owner=user('owner'), db=user('customer');
  const deposit={amount:200,contact:'0100110011',instructions:'Contact venue',minutes:120};
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{deposit}));
  await assertSucceeds(book(db,'deposit',bookingRecord(remoteHour,'customer',{deposit})));
  await assertFails(cancel(owner,'deposit'));
  await env.withSecurityRulesDisabled(async context=>{
    await updateDoc(doc(context.firestore(),'bookings','deposit'),{confirmedAt:Timestamp.fromMillis(Date.now()-121*minute)});
  });
  await assertSucceeds(cancel(owner,'deposit'));
  assert.equal((await read(db,'users','customer')).data().warnings,0);
  const window={...deposit,minutes:360};
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{deposit:window}));
  await assertFails(book(db,'deadline-after-start',bookingRecord(upcomingHour,'customer',{deposit:window})));
});

test('rating once per completed reservation, threshold removal, and banned owner visibility',async()=>{
  const db=user('customer'), admin=user('admin');
  const finished=bookingRecord(Date.now()-86400000);
  await env.withSecurityRulesDisabled(async ctx=>{
    await setDoc(doc(ctx.firestore(),'bookings','historic'),finished);
    await updateDoc(doc(ctx.firestore(),'fields','pitch'),{ratingCount:9,ratingSum:10});
  });
  const score=async () => {
    const batch=writeBatch(db);
    batch.set(doc(db,'ratings','historic'),{fieldId:'pitch',stars:1,comment:'Earlier booking',createdAt:serverTimestamp()});
    batch.update(doc(db,'bookings','historic'),{rated:true});
    batch.update(doc(db,'fields','pitch'),{ratingCount:10,ratingSum:11,lastRating:'historic'});
    await batch.commit();
  };
  await assertFails(updateDoc(doc(admin,'fields','pitch'),{status:'removed'}));
  await assertSucceeds(score());
  await assertFails(score());
  await assertFails(updateDoc(doc(user('owner'),'fields','pitch'),{ratingCount:100}));
  let batch=writeBatch(admin);
  batch.update(doc(admin,'users','owner'),{banned:true});
  batch.set(doc(admin,'ownerDirectory','owner'),{active:false});
  await assertSucceeds(batch.commit());
  await assertFails(read(db,'fields','pitch'));
  batch=writeBatch(admin);
  batch.update(doc(admin,'users','owner'),{banned:false,warnings:0});
  batch.set(doc(admin,'ownerDirectory','owner'),{active:true});
  await assertSucceeds(batch.commit());
  await assertSucceeds(read(db,'fields','pitch'));
  await assertFails(updateDoc(doc(admin,'fields','pitch'),{status:'removed'}));
  batch=writeBatch(admin);
  batch.update(doc(admin,'fields','pitch'),{status:'removed'});
  batch.update(doc(admin,'facilities','club'),{sportChange:'pitch','sportCounts.football':increment(-1)});
  await assertSucceeds(batch.commit());
  assert.deepEqual((await read(admin,'facilities','club')).data().sportCounts,{football:0,padel:0});
  assert.equal((await read(db,'bookings','historic')).data().rated,true);
  await assertFails(read(db,'fields','pitch'));
});

test('Auth emulator signs up, verifies address, tracks session and resets the password',async()=>{
  const app=initializeApp({projectId,apiKey:'demo-vertex-key',authDomain:'demo-vertex-mobile.firebaseapp.com'},'vertex-auth-test');
  const auth=getAuth(app);
  connectAuthEmulator(auth,authOrigin,{disableWarnings:true});
  const db=getFirestore(app);
  const [host,port]=process.env.FIRESTORE_EMULATOR_HOST.split(':');
  connectFirestoreEmulator(db,host,Number(port));
  const email='emulator-customer@example.test';
  const initial='Local-only-Registration-2026';
  const replacement='Local-only-Replacement-2026';
  const code=async type=>{
    const response=await fetch(authOrigin+'/emulator/v1/projects/'+projectId+'/oobCodes');
    assert.ok(response.ok);
    const {oobCodes}=await response.json();
    const matches=oobCodes.filter(item=>item.email===email && item.requestType===type);
    assert.ok(matches.length,'Missing emulator action code for '+type);
    return matches.at(-1).oobCode;
  };
  try {
    await createUserWithEmailAndPassword(auth,email,initial);
    const uid=auth.currentUser.uid;
    const document=doc(db,'users',uid);
    await assertSucceeds(setDoc(document,{...profile('Emulator Customer','player',{phone:'+201012345678'}),email}));
    assert.equal(auth.currentUser.emailVerified,false);
    await assertFails(read(db,'fields','pitch'));
    await sendEmailVerification(auth.currentUser);
    const initialLink=await code('VERIFY_EMAIL');
    await sendEmailVerification(auth.currentUser);
    const resendLink=await code('VERIFY_EMAIL');
    assert.notEqual(resendLink,initialLink);
    await applyActionCode(auth,resendLink);
    await reload(auth.currentUser);
    await getIdToken(auth.currentUser,true);
    assert.equal(auth.currentUser.emailVerified,true);
    await assertSucceeds(read(db,'fields','pitch'));
    const restored=await new Promise(resolve=>{
      const unsub=onAuthStateChanged(auth,current=>{unsubscribeSafely();resolve(current);});
      function unsubscribeSafely(){ queueMicrotask(()=>unsub()); }
    });
    assert.equal(restored.uid,auth.currentUser.uid);
    await assertSucceeds(updateDoc(doc(user('admin'),'users',uid),{banned:true}));
    await signOut(auth);
    await sendPasswordResetEmail(auth,email);
    await confirmPasswordReset(auth,await code('PASSWORD_RESET'),replacement);
    await assert.rejects(signInWithEmailAndPassword(auth,email,initial));
    await signInWithEmailAndPassword(auth,email,replacement);
    assert.equal(auth.currentUser.email,email);
    assert.equal((await getDoc(document)).data().banned,true);
    await assertFails(read(db,'fields','pitch'));
  } finally {
    await deleteApp(app);
  }
});


function multiBooking(start, count, customer='customer', extra={}) {
  return bookingRecord(start,customer,{
    ...slot(start,90*count),slotMinutes:90,unitPrice:575,price:575*count,...extra,
  });
}

test('multi-slot totals, alignment and complete cancellation on a 90-minute schedule',async()=>{
  const player=user('customer'), owner=user('owner');
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{minutes:90,price:575}));
  const start=Date.UTC(2030,0,8,7); // 09:00 Cairo local time.
  const record=multiBooking(start,3);
  await assertFails(book(player,'wrong-total',{...record,price:575}));
  await assertFails(book(player,'wrong-unit',{...record,unitPrice:500}));
  await assertFails(book(player,'unaligned',multiBooking(start+30*minute,3)));
  await assertFails(book(player,'partial',{...record,...slot(start,200)}));
  await assertFails(book(player,'overnight',multiBooking(start+12*60*minute,3)));
  await assertSucceeds(book(player,'long',record));
  const booking=await read(owner,'bookings','long');
  assert.equal(booking.data().price,1725);
  assert.equal(booking.data().end.toMillis()-record.start.toMillis(),270*minute);
  await assertFails(book(user('other'),'overlap',
    bookingRecord(start-90*minute,'other',{...slot(start-90*minute,180),slotMinutes:90,unitPrice:575,price:1150}),{forge:true}));
  await assertSucceeds(cancel(player,'long'));
  const released=(await read(player,'calendars',record.calendar)).data().mask;
  assert.equal(released.slice(record.from,record.to),'0'.repeat(270));
});

test('multi-slot collisions with single slots and blocks, plus rollback on rescheduling',async()=>{
  const player=user('customer'), owner=user('owner'), other=user('other');
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{minutes:90,price:575}));
  const start=Date.UTC(2030,0,8,7);
  const single=(time,customer='other') => bookingRecord(time,customer,{...slot(time,90),price:575});
  const contest=await Promise.allSettled([
    book(player,'race-multi',multiBooking(start,3)),
    book(other,'race-single',single(start+90*minute)),
  ]);
  assert.equal(contest.filter(result=>result.status==='fulfilled').length,1);
  const day=86400000;
  const hold={
    ...slot(start+day+90*minute,90),kind:'block',status:'confirmed',revision:0,
    fieldId:'pitch',ownerId:'owner',customerId:'',confirmedAt:serverTimestamp(),updatedAt:serverTimestamp(),
  };
  await assertSucceeds(book(owner,'hold-middle',hold));
  await assertFails(book(player,'partly-held',multiBooking(start+day,3),{forge:true}));

  const from=start+day*2;
  const original=multiBooking(from,3);
  await assertSucceeds(book(player,'move-full',original));
  await assertFails(move(player,'move-full',slot(start+day,270)));
  await assertFails(move(player,'move-full',slot(start+day*3,180)));
  assert.equal((await read(player,'bookings','move-full')).data().start.toMillis(),from);
  assert.equal((await read(player,'calendars',original.calendar)).data().mask.slice(original.from,original.to),'1'.repeat(270));
  await assertSucceeds(updateDoc(doc(owner,'fields','pitch'),{price:600}));
  const target=slot(start+day*3,270);
  await assertSucceeds(move(player,'move-full',target));
  const moved=(await read(owner,'bookings','move-full')).data();
  assert.equal(moved.price,1725);
  assert.equal(moved.unitPrice,575);
  assert.equal(moved.end.toMillis()-moved.start.toMillis(),270*minute);
  assert.equal((await read(player,'calendars',original.calendar)).data().mask.slice(original.from,original.to),'0'.repeat(270));
});

test('live catalogue publishes the edited legacy value and leaves sibling listings readable',async()=>{
  const player=user('customer');
  const feed=query(collection(player,'fields'),where('ownerId','==','owner'),where('status','==','active'));
  const observe = sport => new Promise((resolve,reject) => {
    const unsubscribe=onSnapshot(feed,snapshot=>{
      if (snapshot.docs.some(doc=>doc.id==='pitch' && doc.data().sport===sport)) {
        unsubscribe();
        resolve(snapshot.docs.map(doc=>doc.id));
      }
    },reject);
  });
  await env.withSecurityRulesDisabled(async ctx => setDoc(doc(ctx.firestore(),'fields','sibling'),field));
  for (const sport of ['Football',20,'football']) {
    const received=observe(sport);
    await env.withSecurityRulesDisabled(async ctx => updateDoc(doc(ctx.firestore(),'fields','pitch'),{sport}));
    assert.deepEqual((await received).sort(),['pitch','sibling']);
  }
});

test('moderation audit events, restriction reasons, immutability and FR20 cross-checks',async()=>{
  const admin=user('admin'), owner=user('owner'), customer=user('customer'), other=user('other');
  const banReason='Repeated policy violation confirmed by support.';
  const unbanReason='Appeal accepted after owner review.';
  const removeReason='Average rating fell below 2.0 across 10 reviews.';

  // Non-admin cannot forge a moderation event or read someone else's.
  await assertFails(setDoc(doc(customer,'moderationEvents','fake'),{
    targetType:'user',targetId:'owner',recipientId:'owner',action:'ban',
    reason:banReason,actorId:'customer',createdAt:serverTimestamp(),
  }));

  // Empty reason, overlong reason, wrong actorId, and mismatched target state are rejected.
  for (const [id, payload] of [
    ['empty-reason',{targetType:'user',targetId:'owner',recipientId:'owner',action:'ban',reason:'',actorId:'admin',createdAt:serverTimestamp()}],
    ['long-reason',{targetType:'user',targetId:'owner',recipientId:'owner',action:'ban',reason:'x'.repeat(281),actorId:'admin',createdAt:serverTimestamp()}],
    ['wrong-actor',{targetType:'user',targetId:'owner',recipientId:'owner',action:'ban',reason:banReason,actorId:'owner',createdAt:serverTimestamp()}],
    ['mismatch',{targetType:'user',targetId:'owner',recipientId:'owner',action:'ban',reason:banReason,actorId:'admin',createdAt:serverTimestamp()}],
  ]) {
    const badBatch=writeBatch(admin);
    if (id !== 'mismatch') {
      badBatch.update(doc(admin,'users','owner'),{banned:true,restrictionReason:banReason,restrictedAt:serverTimestamp()});
      badBatch.set(doc(admin,'ownerDirectory','owner'),{active:false});
    }
    badBatch.set(doc(admin,'moderationEvents',id),payload);
    await assertFails(badBatch.commit());
  }

  // Admin ban writes restrictionReason, restrictedAt, ownerDirectory, and immutable event atomically.
  let batch=writeBatch(admin);
  batch.update(doc(admin,'users','owner'),{banned:true,restrictionReason:banReason,restrictedAt:serverTimestamp()});
  batch.set(doc(admin,'ownerDirectory','owner'),{active:false});
  batch.set(doc(admin,'moderationEvents','ev-ban'),{
    targetType:'user',targetId:'owner',recipientId:'owner',action:'ban',
    reason:banReason,actorId:'admin',createdAt:serverTimestamp(),
  });
  await assertSucceeds(batch.commit());

  // Banned owner can still read own users/{uid} to see restrictionReason, but cannot access protected feeds.
  const bannedSelf=(await read(owner,'users','owner')).data();
  assert.equal(bannedSelf.banned,true);
  assert.equal(bannedSelf.restrictionReason,banReason);
  assert.ok(bannedSelf.restrictedAt);
  await assertFails(read(owner,'fields','pitch'));
  await assertFails(read(owner,'moderationEvents','ev-ban'));
  await assertFails(read(other,'moderationEvents','ev-ban'));

  // Moderation events are append-only (even Admin cannot edit or delete them).
  await assertFails(updateDoc(doc(admin,'moderationEvents','ev-ban'),{reason:'Tampered'}));
  await assertFails(deleteDoc(doc(admin,'moderationEvents','ev-ban')));

  // Admin unban clears restriction fields, resets warnings, restores directory, and logs event.
  batch=writeBatch(admin);
  batch.update(doc(admin,'users','owner'),{banned:false,warnings:0,restrictionReason:'',restrictedAt:null});
  batch.set(doc(admin,'ownerDirectory','owner'),{active:true});
  batch.set(doc(admin,'moderationEvents','ev-unban'),{
    targetType:'user',targetId:'owner',recipientId:'owner',action:'unban',
    reason:unbanReason,actorId:'admin',createdAt:serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
  assert.equal((await read(owner,'users','owner')).data().restrictionReason,'');
  assert.equal((await read(owner,'users','owner')).data().restrictedAt,null);

  // Active recipient can read own moderation events; outsider still cannot.
  assert.equal((await read(owner,'moderationEvents','ev-ban')).data().reason,banReason);
  assert.equal((await read(owner,'moderationEvents','ev-unban')).data().reason,unbanReason);
  const ownerEvents=await assertSucceeds(getDocs(query(collection(owner,'moderationEvents'),where('recipientId','==','owner'))));
  assert.equal(ownerEvents.size,2);
  await assertFails(getDocs(query(collection(other,'moderationEvents'),where('recipientId','==','owner'))));

  // FR20 still blocks removing an ineligible field even with a moderation event.
  let ineligibleBatch=writeBatch(admin);
  ineligibleBatch.update(doc(admin,'fields','pitch'),{status:'removed'});
  ineligibleBatch.update(doc(admin,'facilities','club'),{sportChange:'pitch','sportCounts.football':increment(-1)});
  ineligibleBatch.set(doc(admin,'moderationEvents','ev-remove-denied'),{
    targetType:'field',targetId:'pitch',recipientId:'owner',action:'removeField',
    reason:removeReason,actorId:'admin',createdAt:serverTimestamp(),
  });
  await assertFails(ineligibleBatch.commit());

  // Eligible field removal atomically logs removeField event readable by owner & admin only.
  await env.withSecurityRulesDisabled(async ctx=>{
    await updateDoc(doc(ctx.firestore(),'fields','pitch'),{ratingCount:10,ratingSum:11});
  });
  batch=writeBatch(admin);
  batch.update(doc(admin,'fields','pitch'),{status:'removed'});
  batch.update(doc(admin,'facilities','club'),{sportChange:'pitch','sportCounts.football':increment(-1)});
  batch.set(doc(admin,'moderationEvents','ev-remove'),{
    targetType:'field',targetId:'pitch',recipientId:'owner',action:'removeField',
    reason:removeReason,actorId:'admin',createdAt:serverTimestamp(),
  });
  await assertSucceeds(batch.commit());
  assert.equal((await read(owner,'moderationEvents','ev-remove')).data().reason,removeReason);
  assert.equal((await read(admin,'moderationEvents','ev-remove')).data().targetId,'pitch');
  await assertFails(read(customer,'moderationEvents','ev-remove'));
  await assertFails(read(other,'moderationEvents','ev-remove'));
});
