import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';

const project = 'vertex-82993';
const apply = process.argv.includes('--apply');
assert.ok(!process.env.FIRESTORE_EMULATOR_HOST, 'Use an explicit hosted preflight or apply.');
if (apply) {
  assert.equal(process.env.VERTEX_APPROVED_SPORT_BACKFILL, project, 'Owner approval is required.');
}

const require = createRequire(import.meta.url);
const cli = join(process.env.APPDATA, 'npm/node_modules/firebase-tools/lib');
const {getGlobalDefaultAccount} = require(join(cli, 'auth.js'));
const {requireAuth} = require(join(cli, 'requireAuth.js'));
const {getAccessToken} = require(join(cli, 'apiv2.js'));
const account = getGlobalDefaultAccount();
await requireAuth({project, user:account.user, tokens:account.tokens});
const headers = {Authorization:'Bearer '+await getAccessToken(), 'Content-Type':'application/json'};
const documents = `https://firestore.googleapis.com/v1/projects/${project}/databases/(default)/documents`;
const rulesApi = 'https://firebaserules.googleapis.com/v1';

async function request(url, body) {
  const response = await fetch(url, {headers, ...(body && {method:'POST', body:JSON.stringify(body)})});
  const result = await response.json();
  if (!response.ok) throw new Error(`Firebase request failed (${response.status} ${result.error?.status ?? ''}).`);
  return result;
}

async function list(collection, fields) {
  const rows = [];
  const query = new URLSearchParams({pageSize:'250'});
  for (const field of fields) query.append('mask.fieldPaths', field);
  do {
    const page = await request(`${documents}/${collection}?${query}`);
    rows.push(...(page.documents ?? []));
    if (page.nextPageToken) query.set('pageToken', page.nextPageToken);
    else query.delete('pageToken');
  } while (query.has('pageToken'));
  return rows;
}

if (apply) {
  // The new rules freeze membership changes on legacy facilities until their
  // counters exist. Backfilling while old rules are active would race clients.
  const release = await request(`${rulesApi}/projects/${project}/releases/cloud.firestore`);
  assert.ok(release.rulesetName.startsWith(`projects/${project}/rulesets/`));
  const deployed = await request(`${rulesApi}/${release.rulesetName}`);
  const normalize = value => value.replaceAll('\r\n','\n').trim();
  const checkedIn = normalize(readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'));
  assert.ok(deployed.source.files.some(file => normalize(file.content) === checkedIn),
    'Deploy this workspace’s tested rules before applying the backfill.');
}

const facilities = await list('facilities', ['ownerId','sports','sportCounts','sportChange']);
const fields = await list('fields', ['ownerId','facilityId','status','sport']);
const idOf = item => item.name.split('/').at(-1);
const byId = new Map(facilities.map(venue => [idOf(venue), {venue, counts:{football:0,padel:0}}]));
for (const field of fields) {
  const {ownerId,facilityId,status,sport} = field.fields;
  const entry = byId.get(facilityId?.stringValue);
  if (status?.stringValue === 'removed') continue;
  assert.ok(entry && ownerId?.stringValue === entry.venue.fields.ownerId?.stringValue &&
    ['active','inactive'].includes(status?.stringValue), `Invalid facility relation for field ${idOf(field)}.`);
  const assigned = sport?.stringValue;
  assert.ok(Object.hasOwn(entry.counts, assigned) &&
    entry.venue.fields.sports?.arrayValue?.values?.some(value => value.stringValue === assigned),
    `Facility and field sports disagree for field ${idOf(field)}. Reconcile explicitly before rolling out.`);
  entry.counts[assigned]++;
}

const pending = [];
for (const {venue,counts} of byId.values()) {
  const stored = venue.fields.sportCounts?.mapValue?.fields;
  if (stored) {
    assert.ok(Object.entries(counts).every(([sport,count]) => Number(stored[sport]?.integerValue) === count),
      `Existing sport counts disagree for facility ${idOf(venue)}. Recheck after concurrent writes finish.`);
    continue;
  }
  pending.push({
    update:{name:venue.name, fields:{
      sportCounts:{mapValue:{fields:Object.fromEntries(Object.entries(counts)
        .map(([sport,count]) => [sport,{integerValue:String(count)}]))}},
      sportChange:{stringValue:''},
    }},
    updateMask:{fieldPaths:['sportCounts','sportChange']},
    currentDocument:{updateTime:venue.updateTime},
  });
}

console.log(`${facilities.length} facilities and ${fields.length} fields checked. ${pending.length} facility counters pending.`);
if (apply) {
  for (let offset = 0; offset < pending.length; offset += 200) {
    await request(`${documents}:commit`, {writes:pending.slice(offset,offset+200)});
  }
  console.log(`Backfilled ${pending.length} facilities in ${project}.`);
} else {
  console.log('Read-only preflight.');
}
