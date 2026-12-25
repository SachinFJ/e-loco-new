// Run from the repo root with EMAIL and PASSWORD set for the admin session.
import {readFile, mkdir, writeFile} from 'node:fs/promises';
import {isDeepStrictEqual} from 'node:util';
import assert from 'node:assert/strict';
import {mediaId} from '../server/src/content.js';
import {topicEntries,validTopicBook,trafficBook,conventionalBook} from '../server/src/book-topics.js';

const conventional=process.argv.includes('--conventional');
const spec=conventional?conventionalBook:trafficBook;
const dir='data/book-slices/'+spec.slug;
const {pages,figures}=JSON.parse(await readFile(dir+'/images.json','utf8'));
const publish=process.argv.includes('--publish');
const stage=process.argv.includes('--stage');
const verify=process.argv.includes('--verify-live');
const base='https://locotsd.shikshaksaathi.in/api';
const manifest='/admin/book-slices/'+spec.slug;
const ids=[...new Set([...pages.map(p=>p.sourceMediaId), ...Object.values(figures)])];
const bytes=async id=>{
  const data=await readFile(dir+'/media/'+id+'.jpg');
  assert.equal(mediaId(data),id);
  return data;
};
let book,entries;
if(!stage){
  book=JSON.parse(await readFile(dir+'/book.json','utf8'));
  assert.ok(validTopicBook(book,spec));
  entries=topicEntries(book,spec);
  assert.equal(entries.length,conventional ? book.chapters.flatMap(c=>c.slices).length*2 : 70);
  assert.deepEqual(book.pages,pages);
  const inline=book.chapters.flatMap(c=>c.slices.flatMap(s=>s.blocks.filter(b=>b.type==='image').map(b=>b.mediaId)));
  assert.deepEqual(inline,Object.values(figures));
  for(const id of ids)await bytes(id);
  console.log('Validated',entries.length,'catalog entries and',ids.length,'media records.');
  if(process.argv.includes('--bundle')){
    const out='mobile/assets/'+spec.family;
    await mkdir(out,{recursive:true});
    for(const id of inline) await writeFile(out+'/'+id+'.jpg',await bytes(id));
    await writeFile(out+'/entries.json',JSON.stringify(entries));
  }
}
if(!publish&&!verify&&!stage)process.exit(0);
const {EMAIL:email,PASSWORD:password}=process.env;
if(!email||!password)throw Error('Missing admin login');
const json={'content-type':'application/json'};
async function request(path,opts={},optional=false){
  for(let attempt=0;;attempt++){
    let res;
    try{
      res=await fetch(base+path,{...opts,redirect:'error',signal:AbortSignal.timeout(75000)});
    }catch(e){if(attempt>=3||opts.method==='POST')throw e;}
    if(res?.ok)return res;
    if(res?.status===404&&optional)return null;
    if(attempt>=3||res&&![429,502,503,504].includes(res.status))throw Error(path+' HTTP '+res?.status);
    await new Promise(r=>setTimeout(r,2000*(attempt+1)));
  }
}
const login=audience=>request('/auth/login',{method:'POST',headers:json,body:JSON.stringify({email,password,audience})});
const cookie=(await login('admin')).headers.getSetCookie()[0].split(';')[0];
const headers={cookie};
let authorization;
try{
  const existing=await request(manifest,{headers},true);
  let update=false;
  if(existing&&!stage){
    const remote=(await existing.json()).book;
    if(!isDeepStrictEqual(remote,book)){
      // Only permit reflow of punctuation in an otherwise identical book.
      if(!conventional&&publish&&process.argv.includes('--spacing')){
        for(const chapter of remote.chapters)for(const block of chapter.slices[0].blocks){
          if(block.type==='text'&&block.role!=='chapter'){
            block.text=block.text.replace(/ +(?=।)/g,'').replaceAll(' ·  ',' · ');
          }
        }
        update=isDeepStrictEqual(remote,book);
      }
      if(!update)throw Error('Remote book differs. Review before replacing.');
    }
  }
  let done=0;
  // After a complete --stage readback, the transactional import also checks
  // every reference against MySQL. Avoid sending the archive a second time.
  const queue=(publish && process.argv.includes('--staged') ? [] : ids).values();
  await Promise.all(Array.from({length:4},async()=>{
    for(const id of queue){
      const path='/admin/media/'+id;
      let result=stage?null:await request(path,{headers},true);
      if(!result&&(publish||stage)){
        await request('/admin/book-slices/media/'+id,{method:'PUT',headers:{cookie,'content-type':'image/jpeg'},body:await bytes(id)});
        result=await request(path,{headers});
      }
      if(!result||mediaId(Buffer.from(await result.arrayBuffer()))!==id)throw Error('Remote image mismatch: '+id);
      if(++done%30===0||done===ids.length)console.log('Verified',done,'of',ids.length);
    }
  }));
  if(!stage){
    if((!existing||update)&&publish)await request(manifest,{method:'PUT',headers:{cookie,...json},body:JSON.stringify(book)});
    if(!isDeepStrictEqual((await (await request(manifest,{headers})).json()).book,book))throw Error('Remote manifest mismatch');
    authorization='Bearer '+(await (await login('app')).json()).token;
    const snapshot=await (await request('/tsd/snapshot',{headers:{authorization}})).json();
    const rows=snapshot.entries.filter(e=>e.articleKey.startsWith(spec.prefix));
    assert.equal(rows.length,entries.length);
    for(const row of entries){
      const live=rows.find(e=>e.id===row.id);
      for(const key of Object.keys(row))if(row[key]!==live?.[key])throw Error('Reader mismatch '+row.id+' '+key);
    }
    assert.ok(ids.every(id=>snapshot.media.includes(id)));
    console.log('Book document, all chapters and reader catalog verified, revision',snapshot.revision);
  }
} finally {
  if(authorization)await request('/auth/logout',{method:'POST',headers:{authorization}}).catch(()=>{});
  await request('/auth/admin/logout',{method:'POST',headers}).catch(()=>{});
}
