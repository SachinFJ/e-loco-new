// Run from the repository root. Keep PDF, text, illustrations and credentials outside Git.
import assert from 'node:assert/strict';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { isDeepStrictEqual } from 'node:util';
import { mcbGuide, topicEntries, validTopicBook } from '../../server/src/book-topics.js';
import { mediaId } from '../../server/src/content.js';

const dir = join('data/book-slices', mcbGuide.slug);
const file = join(dir, 'book.json');
const book = JSON.parse(await readFile(file, 'utf8'));
assert.equal(book.format, 'topics');
assert.ok(validTopicBook(book, mcbGuide));
const rows = topicEntries(book, mcbGuide);
const blocks = book.chapters[0].slices[0].blocks;
const figures = blocks.filter(b => b.type === 'image').map(b => b.mediaId);
const sources = book.pages.map(p => p.sourceMediaId);
assert.deepEqual(book.pages.map(p => p.number), [1,2,3,4,5,6,7,8,9]);
assert.deepEqual(blocks.filter(b => b.type === 'image').map(b => b.page), [2,2,3,3,4,5,6,7,7,8,8]);
assert.equal(new Set([...sources, ...figures]).size, 20);
const files = new Map();
for (const id of [...sources, ...figures]) {
  const bytes = await readFile(join(dir, 'media', id + '.jpg'));
  assert.equal(mediaId(bytes), id);
  files.set(id, bytes);
}
for (const row of rows) {
  assert.deepEqual([...row.html.matchAll(/src="media\/([a-f0-9]+)"/g)].map(m => m[1]), figures);
  assert.equal(row.html.match(/<h3>/g).length, 7);
  assert.doesNotMatch(row.html, /View original|मूल प्रति देखें|PDF [0-9]/);
}
console.log('MCB guide verified: 9 sources, 11 illustrations, 7 headings, both languages.');
if (process.argv.includes('--bundle')) {
  const assets = 'mobile/assets/mcb';
  await mkdir(assets, {recursive: true});
  for (const id of figures) await writeFile(join(assets, id + '.jpg'), files.get(id));
  await writeFile(join(assets, 'entries.json'), JSON.stringify(rows));
  console.log('Offline reader assets prepared.');
}

if (process.argv.includes('--publish') || process.argv.includes('--verify-live')) {
  const api = 'https://locotsd.shikshaksaathi.in/api';
  const path = '/admin/book-slices/' + mcbGuide.slug;
  const publish = process.argv.includes('--publish');
  const {EMAIL: email, PASSWORD: password} = process.env;
  if (!email || !password) throw new Error('Set EMAIL and PASSWORD for this run.');
  const json = { 'content-type':'application/json' };
  const request = async (url, options = {}, allowMissing = false) => {
    const res = await fetch(api + url, { ...options, redirect:'error', signal:AbortSignal.timeout(60000) });
    if (res.status === 404 && allowMissing) return null;
    if (!res.ok) throw new Error(url + ' HTTP ' + res.status);
    return res;
  };
  const signIn = audience => request('/auth/login', {
    method:'POST', headers:json, body:JSON.stringify({email,password,audience}),
  });
  const cookie = (await signIn('admin')).headers.getSetCookie()[0].split(';')[0];
  const headers = {cookie};
  let authorization;
  try {
    const existing = await request(path, {headers}, true);
    if (existing) {
      const before = (await existing.json()).book;
      if (!isDeepStrictEqual(before,book)) throw new Error('Remote guide differs. Review before replacing.');
    } else if (!publish) throw new Error('Guide is not published.');
    for (const [id,bytes] of files) {
      const url = '/admin/media/' + id;
      let res = await request(url, {headers}, true);
      if (!res && publish) {
        await request('/admin/book-slices/media/' + id, {
          method:'PUT', headers:{cookie, 'content-type':'image/jpeg'}, body:bytes,
        });
        res = await request(url, {headers});
      }
      if (!res || mediaId(Buffer.from(await res.arrayBuffer())) !== id) throw new Error('Image mismatch: ' + id);
    }
    if (!existing) await request(path,{method:'PUT',headers:{cookie,...json},body:JSON.stringify(book)});
    if (!isDeepStrictEqual((await (await request(path,{headers})).json()).book, book))
      throw new Error('Published manifest did not match the local guide.');
    console.log('Production book and all 20 media records verified.');
    authorization = 'Bearer ' + (await (await signIn('app')).json()).token;
    const snapshot = await (await request('/tsd/snapshot', {headers:{authorization}})).json();
    const matches = snapshot.entries.filter(e => e.articleKey.startsWith(mcbGuide.prefix));
    assert.equal(matches.length,2);
    for (const row of rows) {
      const actual = matches.find(e => e.id === row.id);
      for (const key of Object.keys(row)) if (actual?.[key] !== row[key]) throw new Error('Snapshot mismatch: ' + key);
    }
    assert.ok(figures.every(id => snapshot.media.includes(id)));
    console.log('Reader snapshot verified, revision', snapshot.revision);
  } finally {
    if (authorization) await request('/auth/logout',{method:'POST',headers:{authorization}}).catch(()=>{});
    await request('/auth/admin/logout',{method:'POST',headers}).catch(()=>{});
  }
}
