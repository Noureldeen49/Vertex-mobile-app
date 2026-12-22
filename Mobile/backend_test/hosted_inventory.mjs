import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {createRequire} from 'node:module';
import {join} from 'node:path';

const project = 'vertex-82993';
const ownerEmail = process.argv[2]?.toLowerCase();
const confirmedManualOwner = process.argv[3];
assert.ok(ownerEmail, 'Pass the intended administrator email for comparison.');
assert.ok(!process.env.FIRESTORE_EMULATOR_HOST && !process.env.FIREBASE_AUTH_EMULATOR_HOST);
const require = createRequire(import.meta.url);
const cli = join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib');
const {getGlobalDefaultAccount} = require(join(cli, 'auth.js'));
const {requireAuth} = require(join(cli, 'requireAuth.js'));
const {getAccessToken} = require(join(cli, 'apiv2.js'));
const account = getGlobalDefaultAccount();
await requireAuth({project, user:account.user, tokens:account.tokens});
const headers = {Authorization:'Bearer '+await getAccessToken(), 'Content-Type':'application/json'};

async function request(url, body) {
  const response = await fetch(url, {headers, ...(body && {method:'POST', body:JSON.stringify(body)})});
  const result = await response.json();
  if (!response.ok) throw new Error(`Inventory request failed (${response.status} ${result.error?.status ?? ''}).`);
  return result;
}

const documents = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
const identity = `https://identitytoolkit.googleapis.com/v1/projects/${project}/accounts:batchGet`;
const settings = await request(`https://firebase.googleapis.com/v1beta1/projects/${project}`);
assert.equal(settings.projectId, project);

const users = [];
for (let pageToken; ;) {
  const query = new URLSearchParams({maxResults:'100', ...(pageToken && {nextPageToken:pageToken})});
  const page = await request(`${identity}?${query}`);
  users.push(...(page.users ?? []).map(({localId,email,emailVerified,disabled}) => ({
    id:localId,
    kind:email?.toLowerCase() === ownerEmail ? 'intended-admin' :
      /^vertex-qa-(player|owner|admin)-[a-z0-9]+@example\.test$/i.test(email) ? 'explicit-qa' : 'unclassified',
    verified:emailVerified === true,
    disabled:disabled === true,
  })));
  pageToken = page.nextPageToken;
  if (!pageToken) break;
}

const rows = [];
const fields = new Map([
  ['users',['role','banned','warnings']],
  ['ownerDirectory',['active']],
  ['facilities',['ownerId','name','sports','latitude','longitude']],
  ['fields',['name','ownerId','facilityId','sport','format','status','price','minutes','hours','photos','rules']],
  ['bookings',['fieldId','ownerId','customerId','kind','status']],
  ['bookingEvents',['bookingId','customerId']],
  ['calendars',['bookingId']],
  ['ratings',['fieldId']],
  ['favorites',['createdAt']],
]);
const decode = value => {
  if (!value) return null;
  if ('bytesValue' in value) return {uploaded:true, sha256:createHash('sha256').update(Buffer.from(value.bytesValue, 'base64')).digest('hex')};
  if ('arrayValue' in value) return (value.arrayValue.values ?? []).map(decode);
  if ('mapValue' in value) return record(value.mapValue.fields);
  if ('integerValue' in value) return Number(value.integerValue);
  return Object.values(value)[0];
};
const record = values => Object.fromEntries(Object.entries(values ?? {}).map(([key,value]) => [key,decode(value)]));
const encodePath = path => path.split('/').map(encodeURIComponent).join('/');

async function walk(path = '') {
  const parent = path ? `${documents}/${encodePath(path)}` : documents;
  for (let collectionsToken; ;) {
    const list = await request(parent+':listCollectionIds', {pageSize:100, ...(collectionsToken && {pageToken:collectionsToken})});
    for (const collection of list.collectionIds ?? []) {
      const query = new URLSearchParams({pageSize:'100',showMissing:'true'});
      for (const field of fields.get(collection) ?? ['__inventoryMask']) query.append('mask.fieldPaths',field);
      do {
        const page = await request(`${parent}/${encodeURIComponent(collection)}?${query}`);
        for (const doc of page.documents ?? []) {
          const child = doc.name.split('/documents/')[1];
          const data = record(doc.fields);
          if (collection === 'fields') {
            data.qaMarker = typeof data.rules === 'string' && /VERTEX QA use only/.test(data.rules);
            delete data.rules;
          }
          rows.push({path:child, missing:!doc.updateTime, updateTime:doc.updateTime, data});
          await walk(child);
        }
        if (page.nextPageToken) query.set('pageToken',page.nextPageToken);
        else query.delete('pageToken');
      } while (query.has('pageToken'));
    }
    collectionsToken = list.nextPageToken;
    if (!collectionsToken) break;
  }
}

await walk();
const counts = {};
for (const row of rows.filter(row => !row.missing)) {
  const group = row.path.split('/').filter((_,index)=>index % 2 === 0).join('/');
  counts[group] = (counts[group] ?? 0) + 1;
}
const qaIds = new Set(users.filter(user => user.kind === 'explicit-qa').map(user => user.id));
const admin = users.find(user => user.kind === 'intended-admin');
const qaFields = new Set(rows.filter(row => row.path.startsWith('fields/vertex-qa-pitch-') &&
  row.data.qaMarker && qaIds.has(row.data.ownerId)).map(row => row.path.split('/')[1]));
const qaBookings = new Set(rows.filter(row => row.path.startsWith('bookings/') &&
  qaFields.has(row.data.fieldId) && (qaIds.has(row.data.customerId) || row.data.customerId === admin?.id))
  .map(row => row.path.split('/')[1]));
function knownQa(row) {
  const [collection,id,subcollection] = row.path.split('/');
  switch (collection) {
    case 'users': return qaIds.has(id) && (!subcollection || subcollection === 'favorites');
    case 'ownerDirectory': return qaIds.has(id);
    case 'facilities': return id.startsWith('vertex-qa-venue-') && qaIds.has(row.data.ownerId);
    case 'fields': return qaFields.has(id);
    case 'bookings': return qaBookings.has(id);
    case 'bookingEvents':
    case 'calendars': return qaBookings.has(row.data.bookingId);
    default: return false;
  }
}
const manualDocs = new Set();
if (confirmedManualOwner) {
  const owner = users.find(user => user.id === confirmedManualOwner);
  const profile = rows.find(row => row.path === 'users/'+confirmedManualOwner);
  assert.ok(owner?.kind === 'unclassified' && profile?.data.role === 'owner',
    'The confirmed manual account must be an existing unclassified Field Owner.');
  const facility = rows.find(row => row.path.startsWith('facilities/') &&
    row.data.ownerId === confirmedManualOwner && row.data.name === 'nour');
  const field = rows.find(row => row.path.startsWith('fields/') &&
    row.data.ownerId === confirmedManualOwner && row.data.name === 'ghh' &&
    row.data.facilityId === facility?.path.split('/')[1]);
  assert.ok(facility && field, 'The approved facility and field relationship must match the inventory.');
  manualDocs.add(profile.path);
  manualDocs.add('ownerDirectory/'+confirmedManualOwner);
  manualDocs.add(facility.path);
  manualDocs.add(field.path);
  const fieldId = field.path.split('/')[1];
  const bookings = rows.filter(row => row.path.startsWith('bookings/') &&
    row.data.ownerId === confirmedManualOwner && row.data.fieldId === fieldId &&
    (row.data.kind === 'block' || row.data.customerId === admin?.id));
  const bookingIds = new Set(bookings.map(row => row.path.split('/')[1]));
  for (const row of bookings) manualDocs.add(row.path);
  for (const row of rows) {
    if (row.path.startsWith('bookingEvents/') && bookingIds.has(row.data.bookingId) ||
        row.path.startsWith('calendars/'+fieldId+'_') && bookingIds.has(row.data.bookingId)) {
      manualDocs.add(row.path);
    }
  }
}
const proposed = rows.filter(row => !row.missing && (knownQa(row) || manualDocs.has(row.path)))
  .map(row => row.path);
const held = rows.filter(row => !row.missing && !knownQa(row) && !manualDocs.has(row.path) &&
  row.path !== 'users/'+admin?.id).map(row => row.path);

console.log(JSON.stringify({
  project, firebaseDefaultBucket:settings.resources?.storageBucket ?? null,
  counts, auth:users,
  proposedCleanup: {authIds:[...qaIds, ...(confirmedManualOwner ? [confirmedManualOwner] : [])], documentPaths:proposed},
  heldForOwnerClassification: {authIds:users.filter(user=>user.kind === 'unclassified' && user.id !== confirmedManualOwner).map(user=>user.id),documentPaths:held},
  preservedAdminUid:admin?.id,
  documents:rows,
}, null, 2));
