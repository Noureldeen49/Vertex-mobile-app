import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {deleteApp, initializeApp} from 'firebase/app';
import {getAuth, signInWithEmailAndPassword, signOut} from 'firebase/auth';
import {Bytes, collection, doc, getDoc, getDocs, getFirestore, increment, orderBy, query,
  runTransaction, serverTimestamp, setDoc, setLogLevel, Timestamp, updateDoc, where, writeBatch} from 'firebase/firestore/lite';

const project = 'vertex-82993';
const readOnly = process.argv.includes('--read-only');
const multiSlot = process.argv.includes('--multi-slot');
const duration = multiSlot ? 180 : 60;
const total = multiSlot ? 1725 : 575;
assert.equal(process.env.VERTEX_APPROVED_LIVE_RUN, project, 'Explicit approval flag required.');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, undefined);
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, undefined);
setLogLevel('silent');
const web = readFileSync('lib/firebase_options.dart', 'utf8').match(/static const FirebaseOptions web = FirebaseOptions\(([\s\S]*?)\);/)[1];
const clientConfig = Object.fromEntries([...web.matchAll(/(\w+): '([^']+)'/g)].map(([,key,value])=>[key,value]));
assert.equal(clientConfig.projectId,project);
mkdirSync('verification',{recursive:true});
const credentialFile = '.local/firebase-test-accounts.clixml';
const powershell=(command)=>{
  const encoded = Buffer.from(command, 'utf16le').toString('base64');
  const env = Object.fromEntries(Object.entries(process.env)
    .filter(([name]) => name.toLowerCase() !== 'psmodulepath'));
  const result=spawnSync('powershell.exe',['-NoProfile','-NonInteractive','-EncodedCommand',encoded],
    {env,encoding:'utf8',windowsHide:true});
  if(result.status!==0) throw new Error('Windows credential encryption or decryption failed.');
  return result.stdout.trim();
};
const identities=existsSync(credentialFile) ? JSON.parse(powershell(
  "$ErrorActionPreference='Stop'; $items=@(Import-Clixml -LiteralPath '.local/firebase-test-accounts.clixml' | ForEach-Object { @{role=$_.Role;uid=$_.Uid;name=$_.Name;email=$_.Credential.UserName;password=$_.Credential.GetNetworkCredential().Password} }); ConvertTo-Json -InputObject $items -Compress"
)) : [];
assert.deepEqual(identities.map(item=>item.role).sort(),['admin','owner','player'],
  'Use the three existing authorized QA identities.');
assert.ok(identities.every(item=>/^vertex-qa-(player|owner|admin)-[a-z0-9]+@example\.test$/.test(item.email)));
const label=Date.now().toString(36);
const appByRole={};
const dbByRole={};
const identity=role=>identities.find(info=>info.role===role);
try {
  for(const info of identities) {
    const app=initializeApp(clientConfig,'vertex-qa-'+info.role);
    appByRole[info.role]=app;
    const signed=await signInWithEmailAndPassword(getAuth(app),info.email,info.password);
    assert.equal(signed.user.uid,info.uid);
    assert.equal(signed.user.emailVerified,true);
    dbByRole[info.role]=getFirestore(app);
    assert.equal((await getDoc(doc(dbByRole[info.role],'users',info.uid))).data().role,info.role);
  }
  console.log('Verified three hosted Email/Password sessions and role profiles.');
  const p=dbByRole.player, o=dbByRole.owner, a=dbByRole.admin;
  if (readOnly) {
    const owner=identity('owner');
    const listings=await getDocs(query(collection(p,'fields'),
      where('ownerId','==',owner.uid),where('status','==','active')));
    assert.ok(listings.size > 0);
    const facilities=await getDocs(query(collection(o,'facilities'),where('ownerId','==',owner.uid)));
    assert.ok(facilities.size > 0);
    await assert.rejects(getDocs(collection(p,'users')),
      error=>error?.code === 'permission-denied');
    const accounts=await getDocs(collection(a,'users'));
    assert.ok(accounts.size > 0);
    console.log('Hosted read-only checks passed for role profiles, catalogue, owner access and private user records.');
  } else {
    const customer=identity('player'), host=identity('owner');
    const venueId='vertex-qa-venue-'+label, fieldId='vertex-qa-pitch-'+label;
    const title='VERTEX QA Final Pitch '+label;
    const venue=doc(o,'facilities',venueId);
    const pitch=doc(o,'fields',fieldId);
    const forbidden=async operation=>await assert.rejects(operation,error=>error?.code==='permission-denied');
    const photo=path=>Bytes.fromUint8Array(readFileSync(path));
    const initialPhoto=photo('assets/venues/district.jpg');
    const replacementPhoto=photo('assets/venues/glass.jpg');
    await setDoc(venue,{ownerId:host.uid,name:'VERTEX QA Venue '+label,
      governorate:'Cairo',district:'Maadi',address:'Synthetic VERTEX QA venue',latitude:29.96,longitude:31.25,
      sports:['football','padel'],amenities:['Parking'],sportCounts:{football:0,padel:0},sportChange:''});
    const listing={facilityId:venueId,ownerId:host.uid,name:title,sport:'football',format:5,
      price:550,minutes:60,hours:Array.from({length:7},()=>({open:0,close:1440})),
      status:'active',rules:'VERTEX QA use only.',deposit:null,photos:[initialPhoto],ratingCount:0,ratingSum:0};
    const createField=writeBatch(o);
    createField.set(pitch,listing);
    createField.update(venue,{sportChange:fieldId,'sportCounts.football':increment(1)});
    await createField.commit();
    await forbidden(updateDoc(venue,{sports:['padel']}));
    await updateDoc(venue,{sports:['football']});
    await updateDoc(pitch,{price:575,photos:[replacementPhoto]});
    await forbidden(updateDoc(doc(p,'fields',fieldId),{photos:[initialPhoto]}));
    assert.deepEqual((await getDoc(doc(p,'fields',fieldId))).data().photos[0].toUint8Array(),
      replacementPhoto.toUint8Array());
    const found=await getDocs(query(collection(p,'fields'),where('ownerId','==',host.uid),where('status','==','active')));
    assert.ok(found.docs.some(item=>item.id===fieldId&&item.data().price===575));
    await setDoc(doc(p,'users',customer.uid,'favorites',fieldId),{createdAt:serverTimestamp()});
    await updateDoc(doc(p,'users',customer.uid),{phone:'+201000000000'});
    await signOut(getAuth(appByRole.player));
    await signInWithEmailAndPassword(getAuth(appByRole.player),customer.email,customer.password);
    assert.equal((await getDoc(doc(p,'users',customer.uid))).data().phone,'+201000000000');
    assert.ok((await getDoc(doc(p,'users',customer.uid,'favorites',fieldId))).exists());
    console.log('Verified owner create/edit, Customer discovery and profile/favorite persistence after reauthentication.');
    const tz=new Intl.DateTimeFormat('en-GB',{timeZone:'Africa/Cairo',year:'numeric',month:'numeric',day:'numeric'});
    const dateParts=Object.fromEntries(tz.formatToParts(Date.now()+3*86400000).map(part=>[part.type,part.value]));
    const epoch=Date.UTC(Number(dateParts.year),Number(dateParts.month)-1,Number(dateParts.day),9);
    function slotAt(time) {
      const parts=Object.fromEntries(tz.formatToParts(time).map(part=>[part.type,part.value]));
      const day=Date.UTC(Number(parts.year),Number(parts.month)-1,Number(parts.day));
      const from=(time-day)/60000+180;
      return {start:Timestamp.fromMillis(time),end:Timestamp.fromMillis(time+duration*60000),
        day:Timestamp.fromMillis(day),calendar:fieldId+'_'+day,from,to:from+duration};
    }
    const first=slotAt(epoch);
    const next=slotAt(epoch+86400000);
    const bookingId='vertex-qa-booking-'+label;
    const primary=doc(p,'bookings',bookingId);
    const record={...first,fieldId,ownerId:host.uid,customerId:customer.uid,kind:'booking',status:'confirmed',
      revision:0,confirmedAt:serverTimestamp(),updatedAt:serverTimestamp(),fieldName:title,
      location:'Maadi, Cairo · Synthetic VERTEX QA venue',sport:'football',format:5,price:total,
      ...(multiSlot ? {slotMinutes:60,unitPrice:575} : {}),
      deposit:null,customerName:customer.name,customerEmail:customer.email,customerPhone:'+201000000000',rated:false};
    function writeMask(tx, slot, mask, id, fill) {
      tx.set(doc(p,'calendars',slot.calendar),{day:slot.day,bookingId:id,changedAt:serverTimestamp(),
        mask:mask.slice(0,slot.from)+fill.repeat(slot.to-slot.from)+mask.slice(slot.to)});
    }
    function writeEvent(tx,id,slot,revision,type) {
      tx.set(doc(p,'bookingEvents',id+'_'+revision),{bookingId:id,revision,members:[customer.uid,host.uid],
        customerId:customer.uid,fieldName:title,start:slot.start,type,createdAt:serverTimestamp()});
    }
    async function maskFor(tx, slot) {
      return (await tx.get(doc(p,'calendars',slot.calendar))).data()?.mask ?? '0'.repeat(1500);
    }
    async function confirm(id) {
      await runTransaction(p,async tx=>{
        const mask=await maskFor(tx,first);
        writeMask(tx,first,mask,id,'1');
        tx.set(doc(p,'bookings',id),record);
        writeEvent(tx,id,first,0,'confirmed');
      });
    }
    await confirm(bookingId);
    await forbidden(confirm('vertex-qa-conflict-'+label));
    await runTransaction(p,async tx=>{
      const original=await tx.get(primary);
      const previousMask=await maskFor(tx,first);
      const nextMask=await maskFor(tx,next);
      assert.equal(original.data().revision,0);
      writeMask(tx,first,previousMask,bookingId,'0');
      writeMask(tx,next,nextMask,bookingId,'1');
      tx.update(primary,{...next,revision:1,updatedAt:serverTimestamp()});
      writeEvent(tx,bookingId,next,1,'rescheduled');
    });
    const previousCalendar=(await getDoc(doc(p,'calendars',first.calendar))).data().mask;
    const newCalendar=(await getDoc(doc(p,'calendars',next.calendar))).data().mask;
    assert.equal(previousCalendar.slice(first.from,first.to),'0'.repeat(duration));
    assert.equal(newCalendar.slice(next.from,next.to),'1'.repeat(duration));
    const records=await getDocs(query(collection(o,'bookings'),where('ownerId','==',host.uid),orderBy('start','desc')));
    assert.ok(records.docs.some(item=>item.id===bookingId&&item.data().customerEmail===customer.email));
    for (const [db,member] of [[p,customer.uid],[o,host.uid]]) {
      const events=await getDocs(query(collection(db,'bookingEvents'),where('members','array-contains',member),orderBy('createdAt','desc')));
      assert.ok(events.docs.some(item=>item.id===bookingId+'_0'));
      assert.ok(events.docs.some(item=>item.id===bookingId+'_1'));
    }
    await forbidden(updateDoc(doc(p,'users',customer.uid),{role:'admin'}));
    await forbidden(updateDoc(doc(p,'bookings',bookingId),{price:1}));
    await forbidden(getDoc(doc(a,'bookings',bookingId)));
    await updateDoc(doc(a,'users',customer.uid),{banned:true});
    try { await forbidden(getDoc(doc(p,'fields',fieldId))); }
    finally { await updateDoc(doc(a,'users',customer.uid),{banned:false,warnings:0}); }
    assert.equal((await getDoc(doc(p,'users',customer.uid))).data().banned,false);
    if (multiSlot) {
      await runTransaction(p, async tx => {
        const booking = doc(p,'bookings',bookingId);
        const active = (await tx.get(booking)).data();
        const mask = await maskFor(tx,next);
        assert.equal(active.revision,1);
        writeMask(tx,next,mask,bookingId,'0');
        tx.update(booking,{status:'cancelled',late:false,revision:2,updatedAt:serverTimestamp()});
        writeEvent(tx,bookingId,next,2,'cancelled');
      });
      const released=(await getDoc(doc(p,'calendars',next.calendar))).data().mask;
      assert.equal(released.slice(next.from,next.to),'0'.repeat(duration));
    }
    await deleteApp(appByRole.player);
    const restarted=initializeApp(clientConfig,'vertex-qa-player-restarted');
    appByRole.player=restarted;
    await signInWithEmailAndPassword(getAuth(restarted),customer.email,customer.password);
    const restartedDb=getFirestore(restarted);
    const saved=(await getDoc(doc(restartedDb,'bookings',bookingId))).data();
    assert.equal(saved.price,total);
    assert.equal(saved.end.toMillis()-saved.start.toMillis(),duration*60000);
    assert.equal(saved.revision,multiSlot ? 2 : 1);
    assert.equal(saved.status,multiSlot ? 'cancelled' : 'confirmed');
    assert.deepEqual((await getDoc(doc(restartedDb,'fields',fieldId))).data().photos[0].toUint8Array(),
      replacementPhoto.toUint8Array());
    assert.ok((await getDoc(doc(restartedDb,'users',customer.uid,'favorites',fieldId))).exists());
    const result={project,run:label,accountEmails:Object.fromEntries(identities.map(item=>[item.role,item.email])),
      durationMinutes:duration,total,verifiedCancellation:multiSlot,testVenue:venueId,testField:fieldId,testFieldName:title,testBooking:bookingId,
      passed:['three verified sign-ins','owner create/edit','customer discovery','profile/favorite persistence',
        'facility sport integrity','photo persistence and write isolation','atomic booking','conflict denial',
        'atomic reschedule and slot release','owner contact access','both inboxes','direct-write denial',
        'admin ban and restore','persistence after Firebase client recreation'],
      mailboxDeliveryTested:false};
    writeFileSync(multiSlot ? 'verification/firebase-manual-qa-hosted.json' : 'verification/firebase-final-hosted.json',JSON.stringify(result,null,2)+'\n');
    console.log('Verified hosted atomic booking, complete slot release, both inboxes, direct-write rejection, and admin ban/restore.');
    console.log('Test identities are in .local/firebase-test-accounts.clixml (Windows user-encrypted).');
  }
} finally {
  await Promise.all(Object.values(appByRole).map(deleteApp));
}
