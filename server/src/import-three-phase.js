import { mkdtemp, writeFile, rm, rmdir } from 'node:fs/promises';
import { basename, join } from 'node:path';
import { tmpdir } from 'node:os';
import { DatabaseSync } from 'node:sqlite';
import AdmZip from 'adm-zip';
import { load } from 'cheerio';
import { cleanContent, mediaId, searchableText } from './content.js';
import { pool } from './db.js';
import { storeEntry, storeMedia, writeCatalog } from './catalog-writes.js';

const [file] = process.argv.slice(2);
if (!file) throw new Error('Supply the Three Phase Troubleshooting Directory APK.');
const assets = new Map(new AdmZip(file).getEntries()
  .filter((entry) => !entry.isDirectory && entry.entryName.startsWith('assets/'))
  .map((entry) => [entry.name.toLowerCase(), entry]));
const source = 'Three Phase Troubleshooting Directory v2.1';
const pages = new Map();
const media = new Map();

const menus = {
  circuits: 'a9ckt.jpg auxpowerckts.jpg bur1iso.jpg bur2iso.jpg bur3iso.jpg cabact.jpg ccb2ckt.jpg chbackt.jpg controlcards.jpg cooling.jpg e70ckt.jpg faultmsg.jpg infomsgs.jpg 110vmcbckt.jpg sa9ckt.jpg statuscodes.jpg tpcontactors.jpg wag7power.jpg wag9power.jpg',
  locations: 'p7mrlayout.jpg p5mrlayout.jpg hotelload.jpg hb1.jpg hb2.jpg sb1.jpg sb2.jpg e70.jpg ccb2.jpg locoroof.jpg front.jpg bogie.jpg cbc.jpg',
  tests: '3pafltest 3pbpleakatest 3pcpeft 3pfpleaktest 3plbptest 3pshed 3penerg 3pccexam 3pchenroute 3pexonrun 3pstabl 3pccb2dl',
  instructions: '3pespb 3pvcd 3pptdc 3pfire 3pcabchsl 3pmucabch 3pmuprep 3pmuslave 3ptdmu 3pmutmo 3pconfmod 3pbm 3pinching 3pcmode 3pcsc 3pground 3pmcbreset 3penergysav wskid stalling trainpart',
  'other-faults': '3pbnr 3pthnr 3pindicalampsnw 3pocr78 3prooflash 3pnotcharging 3pbpchccb 3plbnrccb 3pccb2bbinding 3phltroub pantoentan 3pbur1bur2 3pbur2bur1 3pbur2bur3 3pbur3bur1 3pbur3bur2',
};
const sections = { faults: 'faults', 'other-faults': 'quick', circuits: 'circuits', locations: 'equipment',
  tests: 'instructions', instructions: 'instructions', quiz: 'reference' };
const routing = new Map(Object.entries(menus).flatMap(([group, keys]) =>
  keys.split(' ').map((key, index) => [key.includes('.') ? key : key + '.html', { group, order: index + 1 }])));
const artwork = new Set(['ettc.jpg', 'ettc logo.png', 'ic_launcher_foreground.png']);
const imageName = /\.(jpe?g|png)$/i;
const tidy = (s) => String(s ?? '').replace(/\s+/g, ' ').trim();
const idFor = (name) => 'tpd-' + (name.endsWith('.html') ? name : name + '.html');

function resolveAsset(raw) {
  if (!raw || /^(?:https?:|data:|javascript:|\/\/)/i.test(raw)) return null;
  let name;
  try { name = basename(decodeURIComponent(raw.split(/[?#]/, 1)[0]).replaceAll('\\', '/')).toLowerCase().trim(); }
  catch { return null; }
  if (assets.has(name)) return name;
  if (name === 'sa9ckt') return 'sa9ckt.jpg';
  if (name === '3pur3bur1.html') return '3pbur3bur1.html';
  // The source index still uses old suffixed filenames for consolidated fault pages.
  const base = name.match(/^(f\d{4}p\d)(?:b|bl|tbl)\.html$/)?.[1];
  return base && assets.has(base + '.html') ? base + '.html' : null;
}

function picture(name) {
  if (!name || !imageName.test(name) || artwork.has(name)) return null;
  const bytes = assets.get(name).getData();
  const png = bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]));
  const jpeg = bytes.subarray(0, 3).equals(Buffer.from([255, 216, 255]));
  if (!png && !jpeg) throw new Error('Invalid source image: ' + name);
  const id = mediaId(bytes);
  media.set(id, { bytes, type: png ? 'image/png' : 'image/jpeg' });
  return 'media/' + id;
}

const scratch = await mkdtemp(join(tmpdir(), 'tsd-directory-'));
try {
  async function readTable(name, statement) {
    const asset = assets.get(name);
    if (!asset) throw new Error('Missing ' + name);
    const path = join(scratch, name);
    await writeFile(path, asset.getData());
    const sqlite = new DatabaseSync(path, { readOnly: true });
    try { return sqlite.prepare(statement).all(); }
    finally { sqlite.close(); }
  }
  const aliases = new Map();
  const indexRows = await readTable('flist.db', 'SELECT "Desc" AS label, fname AS name FROM sear ORDER BY rowid');
  for (const row of indexRows) {
    const name = resolveAsset(row.name);
    if (!name) throw new Error('Unresolved source search target: ' + row.name);
    if (!aliases.has(name)) aliases.set(name, []);
    aliases.get(name).push(tidy(row.label));
  }
  for (const [name, asset] of assets) {
    if (!name.endsWith('.html') && (!imageName.test(name) || artwork.has(name))) continue;
    const topics = aliases.get(name) || [];
    const codeParts = name.match(/^f(\d{4})(p\d)/i);
    const code = codeParts ? 'F' + codeParts[1] + ' ' + codeParts[2].toUpperCase() : '';
    const route = routing.get(name);
    const group = route?.group || (code ? 'faults' : imageName.test(name) ? 'locations' : 'instructions');
    const $ = load(name.endsWith('.html') ? asset.getData().toString('utf8') : '');
    $('script,style,noscript,iframe,object,embed,audio,video').remove();
    for (const node of $('form').toArray()) {
      const form = $(node);
      const target = resolveAsset(form.attr('action'));
      const label = form.find('input[type=submit]').attr('value') || form.find('button').text();
      if (target && label) form.replaceWith($('<p>').append($('<a>').attr('href', target).text(label)));
      else form.remove();
    }
    $('input,button').remove();
    const heading = tidy($('h2,h3,h1,title').first().text());
    const title = topics.find((topic) => !/^f\s*\d/i.test(topic)) || (code ? code : heading)
      || name.replace(/\.[^.]+$/, '').replaceAll(/[-_]/g, ' ');
    if (imageName.test(name)) $('body').append($('<img>').attr({ src: name, alt: title }));
    $('h1').each((_, node) => { node.name = 'h2'; });
    for (const item of $('img').toArray()) {
      const image = $(item);
      const path = picture(resolveAsset(image.attr('src')));
      if (path) image.attr('src', path);
      else image.remove();
    }
    for (const item of $('a').toArray()) {
      const link = $(item);
      const target = resolveAsset(link.attr('href'));
      const path = picture(target);
      if (path) link.attr('href', path);
      else if (target?.endsWith('.html')) link.attr('href', 'article/' + encodeURIComponent(idFor(target)));
      else link.removeAttr('href');
    }
    const html = cleanContent($('body').html() || '');
    if (!html) throw new Error('Empty source document: ' + name);
    pages.set(idFor(name), {
      name, title, code, group, html, order: route?.order ?? 200,
      searchText: [title, ...topics, name, searchableText(html)].join(' '),
    });
  }
  const quiz = await readTable('prem.db', 'SELECT * FROM tpquiz ORDER BY sno');
  for (const row of quiz) {
    const question = tidy(row.ques);
    const suppliedOptions = [row.op1, row.op2, row.op3, row.op4].map(tidy);
    const answerSlot = ['a', 'b', 'c', 'd'].indexOf(tidy(row.ansa).toLowerCase());
    const options = suppliedOptions.filter(Boolean);
    const correct = suppliedOptions.slice(0, answerSlot).filter(Boolean).length;
    const level = tidy(row.level).toLowerCase();
    if (!question || !suppliedOptions[answerSlot] || options.length < 2 || !['easy', 'medium', 'tough'].includes(level)) {
      throw new Error('Unexpected quiz record ' + row.sno);
    }
    const $ = load('', {}, false);
    $.root().append($('<ol>').append(options.map((option) => $('<li>').text(option))));
    $.root().append($('<p>').append($('<strong>').text('Answer: '), $('<span>').text(options[correct])));
    pages.set('tpd-quiz-' + row.sno + '.html', {
      name: 'prem.db #' + row.sno, title: question, code: '', group: 'quiz', order: row.sno,
      html: cleanContent($.html()), searchText: [question, ...options].join(' '),
      quiz: { question, options, correct, level },
    });
  }
  const result = await writeCatalog(async (client) => {
    let changed = 0;
    for (const [id, item] of media) {
      if (await storeMedia(client, id, item)) changed++;
    }
    for (const [id, entry] of pages) {
      if (await storeEntry(client, {
        ...entry,
        id,
        articleKey: id,
        locale: 'en',
        family: 'three-phase',
        section: sections[entry.group],
        title: entry.title.slice(0, 350),
        source,
        sourceFile: entry.name,
        directoryGroup: entry.group,
        directoryOrder: entry.order,
      })) changed++;
    }
    if (changed) await client.query('UPDATE tsd_catalog SET revision = revision + 1 WHERE id = 1');
    return changed;
  });
  console.log(JSON.stringify({ documents: pages.size - quiz.length, quiz: quiz.length, indexRows: indexRows.length, media: media.size, changed: result }));
} finally {
  await pool.end();
  for (const name of ['flist.db', 'prem.db']) await rm(join(scratch, name), { force: true });
  await rmdir(scratch);
}
