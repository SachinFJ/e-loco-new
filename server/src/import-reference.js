import { basename } from 'node:path';
import AdmZip from 'adm-zip';
import { load } from 'cheerio';
import { cleanContent, mediaId, searchableText } from './content.js';
import { pool } from './db.js';
import { storeEntry, storeMedia, writeCatalog } from './catalog-writes.js';
import { readReferenceRoutes } from './reference-routes.js';

const [archivePath, dumpPath] = process.argv.slice(2);
if (!archivePath) throw new Error('Pass the path to the source APK or assets ZIP, then the optional dexdump text.');
const source = 'Indian Railways · e-Locos TSD v1.1';
const archive = new AdmZip(archivePath);
const assets = new Map();
for (const entry of archive.getEntries()) {
  if (entry.isDirectory || !/\.(html?|jpg|jpeg|png)$/i.test(entry.name)) continue;
  const key = entry.name.toLowerCase();
  if (!assets.has(key) || entry.entryName.startsWith('assets/')) assets.set(key, entry);
}
const routes = await readReferenceRoutes(dumpPath, [...assets.keys()]);
const media = new Map();

function assetName(link = '') {
  try {
    const path = decodeURIComponent(link.trim().split(/[?#]/, 1)[0]);
    if (/^(https?:|data:|\/\/)/i.test(path)) return '';
    return basename(path.replaceAll('\\', '/')).toLowerCase();
  } catch {
    return '';
  }
}

function imagePath(name) {
  const entry = assets.get(name);
  if (!entry || !/\.(jpg|jpeg|png)$/i.test(name)) return null;
  const bytes = entry.getData();
  // Check the file signature before serving the imported asset as an image.
  const png = bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]));
  const jpeg = bytes.subarray(0, 3).equals(Buffer.from([255, 216, 255]));
  if (!png && !jpeg) return null;
  const id = mediaId(bytes);
  media.set(id, { bytes, type: png ? 'image/png' : 'image/jpeg' });
  return 'media/' + id;
}

const collapse = (text) => text.replace(/\s+/g, ' ').trim();
const familyHeader = /^(?:3\s*(?:phase|फेज|फेज़|फेझ)\s*(?:locos?|लोको)|(?:conventional|microprocessor)(?:\s+(?:MU|SIV))?\s+locos?|MEMU\s+(?:Troubleshooting|Instructions)|कन्वेंशनल लोको)\s*[:–-]?$/i;
const sectionHeader = /^(?:quick troubleshooting|detailed troubleshooting|शीघ्र दोष निवारण|विस्तृत दोष निवारण)\s*[:–-]?$/i;
const faultFile = /^h?(f\d{4})\s*(p[125])?/i;
const specialFiles = new Set(['test.html', 'test 14.5.html', 'ss2.html']);
// The original navigation supplies these translations under different file names.
const translatedNames = new Map(Object.entries({
  'ceonoff': 'h3pceoffon', 'coolingmode': 'hcooling', '3p1': 'h3pbogiso', '3p2': 'h3p160',
  '3p3': 'h3p152', '3p4': 'h3phb1', '3p5': 'h3psb1', '3p6': 'h3phfiso',
  '3p7': 'h3pbogieme', '3p8': 'h3plspte', '3p10': 'h3pmutrop', '3p11': 'h3pigbttm',
  '3p12': 'h3ptpws', '3p13': 'h3pdopradr', '3p14': 'h3ptfp', '3p15': 'h3pcorrlit',
  '3p16': 'h3pohetrip', '3p17': 'h3pmrdrop', '3p18': 'h3pcabchbpdro', '3p19': 'h3p300kn',
  '3p20': 'hspeed1kmph', '3p21': 'hsp10kmph', '3p22': 'hsp15 kmph', '3p23': 'h3plbnr',
  '3p24': 'h3pvcb', '3p25': 'h3pcatvoltol', '3p26': 'h3pblkey', '3p27': 'h3pbpcs',
  '3p28': 'h3pcabiso', '3p29': 'h3pcoolmod', '3p30': 'h3pgerenfai', '3p31': 'h3pvcd',
  '3p33': 'h3phlnw', 'tcmodmemu': 'hmodtcemu', 'gdkeymemu': 'hgdktemu',
  'stablememu': 'hstabemu', 'ssrelayemu': 'hssremu', 'pbtestemu': 'hpbtemu',
  'lttestemu': 'hlttemu', 'instruemu': 'hingenemu', 'gdbvtestemu': 'hgdbvtemu',
  'energemu': 'heneremu', 'emuground': 'hgremu', 'drivrermcemu': 'hdrrmc',
  'dmhtestemu': 'hdmhteemu', 'checksbeforeenerg': 'hchbeeneremu', 'bpeftestemu': 'hbpetemu',
  'bogiemu': 'hbcemu', 'addlchcksemu': 'hatemu', 'abtemu': 'habtmem',
}).flatMap(([english, hindi]) => [[english + '.html', hindi + '.html'], [hindi + '.html', english + '.html']]));
const generated = [];

function scriptRatio(text) {
  const hindiCount = [...text.matchAll(/[\u0900-\u097f]/g)].length;
  const latinCount = [...text.matchAll(/[a-z]/gi)].length;
  return hindiCount >= 3 && hindiCount / Math.max(1, hindiCount + latinCount) > 0.12;
}

function sourceRecord(name, file) {
  const text = file.getData().toString('utf8').replaceAll('\u0000', '');
  const $ = load(text);
  $('script, style, noscript, iframe, object, embed, svg, audio, video').remove();
  const $body = $('body');
  let selectors = 0;
  $body.find('form').each((_, element) => {
    const $form = $(element);
    const target = assetName($form.attr('action'));
    const label = collapse($form.find('input[type=submit]').attr('value') || $form.find('button').text());
    if (target && label && /\.html?$/.test(target) && assets.has(target)) {
      $form.replaceWith($('<p>').append($('<a>').attr('href', target).text(label)));
      selectors++;
    } else {
      $form.remove();
    }
  });
  $body.find('input, button').remove();
  const originalHeadings = $body.find('h1,h2,h3,h4,h5,h6').toArray();
  const headings = originalHeadings.map((heading) => collapse($(heading).text()));
  const options = headings.filter((heading) => heading && !familyHeader.test(heading) && !sectionHeader.test(heading));
  const tamilOrHindi = scriptRatio($body.text());
  const locale = tamilOrHindi || (selectors && /^hf\d/.test(name)) ? 'hi' : 'en';
  const codeMatch = name.match(faultFile);
  const code = codeMatch ? [codeMatch[1], codeMatch[2]].filter(Boolean).join(' ').toUpperCase() : '';
  const route = routes.pages.get(name);
  const firstHeading = headings[0] || '';
  const firstSection = headings.find((heading) => sectionHeader.test(heading)) || '';
  const titleTag = collapse($('title').text());
  let title = options[0] || (/^(lightbox example)?$/i.test(titleTag) ? '' : titleTag);
  if (codeMatch) {
    // Use the message as the title while retaining the source fault code and any variant label.
    const message = $body.find('h2,h3,h4,h5').filter((_, element) =>
      /fault\s*message|फॉल्ट\s*(?:मैसेज|मेसेज|संदेश)/i.test($(element).text())).first();
    const detail = collapse(message.next('p,div,blockquote').text());
    if (detail && detail.length <= 180) title = detail + (title && !/^f\s*\d/i.test(title) ? ' · ' + title : '');
    else if (!title) title = code;
    if (selectors) title = locale === 'hi' ? 'उपकरण का प्रकार चुनें' : 'Select equipment variant';
  }
  if (!title) {
    const label = collapse($body.children('p,strong,b,center').first().text());
    title = label && label.length <= 105 ? label : name.replace(/\.html?$/, '').replace(/[_-]/g, ' ');
  }
  const familyClue = headings.join(' ').slice(0, 420);
  let family = route?.family;
  if (codeMatch || /^3p|^h3p|^wag9|^hwag9|^wap[57]|^hwap[57]/i.test(name)) family = 'three-phase';
  if (!family && (/memu/i.test(name + ' ' + firstHeading) || /mem(?:\d+)?\.html$/.test(name))) family = 'emu-memu';
  if (!family && /3\s*(?:phase|फेज|फेज़)/i.test(firstHeading)) family = 'three-phase';
  if (!family && /conventional|कन्वेंशनल/i.test(firstHeading)) family = 'conventional';
  const section = codeMatch ? 'faults'
    : route?.section || (/quick troubleshooting|शीघ्र दोष/.test(firstSection.toLowerCase()) ? 'quick'
      : /circuit|सर्किट/i.test(title) ? 'circuits'
      : /brake|ब्रेक/i.test(title) ? 'brakes'
      : /locations?|equipment panel|लोकेशन/i.test(title) ? 'equipment'
      : /checklist|instructions|procedure|अनुदेश/i.test(familyClue) ? 'instructions' : 'reference');

  if (!codeMatch && originalHeadings.length) {
    const firstTopic = originalHeadings.find((element) => collapse($(element).text()) === title);
    if (firstTopic) $(firstTopic).remove();
  }
  $body.find('h1,h2,h3').each((_, element) => {
    const heading = collapse($(element).text());
    if (familyHeader.test(heading) || sectionHeader.test(heading)) $(element).remove();
    else if (element.name === 'h1') element.name = 'h2';
  });
  $body.find('img').each((_, element) => {
    const $image = $(element);
    const path = imagePath(assetName($image.attr('src')));
    if (!path) $image.remove();
    else $image.attr('src', path).attr('alt', /^(test|image)$/i.test($image.attr('alt') || '') ? '' : ($image.attr('alt') || ''));
  });
  $body.find('a').each((_, element) => {
    const $link = $(element);
    const target = assetName($link.attr('href'));
    const path = imagePath(target);
    if (path) $link.attr('href', path);
    else if (/\.html?$/.test(target) && assets.has(target) && !specialFiles.has(target)) {
      $link.attr('href', 'article/' + encodeURIComponent(target));
    }
    else $link.removeAttr('href');
  });
  const html = cleanContent($body.html() || '');
  const searchText = searchableText(html);
  if (searchText.length < 12 && !html.includes('<img ') && !selectors) return null;
  return { id: name, locale, family, section, title: title.slice(0, 350), code, html, searchText, sourceFile: file.name };
}

for (const [name, file] of assets) {
  if (!/\.html?$/.test(name) || specialFiles.has(name)) continue;
  const record = sourceRecord(name, file);
  if (record) generated.push(record);
}
const byName = new Map(generated.map((entry) => [entry.id, entry]));
for (const entry of generated) {
  const candidate = translatedNames.get(entry.id)
    || (entry.locale === 'hi' && entry.id.startsWith('h') ? entry.id.slice(1) : 'h' + entry.id);
  const twin = byName.get(candidate);
  const hasTwin = twin && twin.locale !== entry.locale && (!entry.family || !twin.family || entry.family === twin.family);
  if (hasTwin) {
    entry.family ||= twin.family;
    if (entry.section === 'reference') entry.section = twin.section;
  }
  entry.articleKey = hasTwin ? (entry.locale === 'en' ? entry.id : twin.id) : entry.id;
  entry.family ||= 'conventional';
}

const nativeLabels = {
  'cab.jpg': 'WAG-9 cab', 'hb1.jpg': 'HB-1 panel', 'hb2.jpg': 'HB-2 panel',
  'sb1.jpg': 'SB-1 panel', 'sb2.jpg': 'SB-2 panel', 'mrb.jpg': 'Machine room blower',
  'knorcoc.jpg': 'Knorr brake cut-out cocks', 'g5corr.jpg': 'WAG-5 corridor',
  'g728corr.jpg': 'WAG-7 corridor', 'p4corr.jpg': 'WAP-4 corridor',
};
for (const [key, { family, section, name }] of routes.diagrams) {
  const path = imagePath(name);
  if (!path) continue;
  const title = nativeLabels[name] || name.replace(/\.(jpg|png)$/, '').replace(/[_-]/g, ' ').toUpperCase();
  const articleKey = 'diagram/' + key;
  for (const locale of ['en', 'hi']) {
    const $image = load('', {}, false);
    const html = $image.html($image('<img>').attr('src', path).attr('alt', title));
    generated.push({
      id: articleKey + '/' + locale, articleKey, family, section, locale, title,
      code: '', html, searchText: title, sourceFile: name,
    });
  }
}

if (!generated.length) throw new Error('No TSD pages were found. Check the source archive.');

try {
  const result = await writeCatalog(async (client) => {
    let entriesChanged = 0;
    let mediaChanged = 0;
    let groupsChanged = 0;
    for (const [id, item] of media) {
      if (await storeMedia(client, id, item)) mediaChanged++;
    }
    for (const entry of generated) {
      if (await storeEntry(client, { ...entry, source })) entriesChanged++;
    }
    for (const [id, groups] of routes.faultGroups) {
      const [result] = await client.execute(
        'UPDATE tsd_entries SET fault_groups = ? WHERE id = ?',
        [JSON.stringify([...groups].sort()), id],
      );
      groupsChanged += result.affectedRows;
    }
    if (entriesChanged || mediaChanged || groupsChanged) await client.query('UPDATE tsd_catalog SET revision = revision + 1 WHERE id = 1');
    return { entriesChanged, mediaChanged, groupsChanged };
  });
  console.log(JSON.stringify({ ...result, entries: generated.length, media: media.size,
    routes: routes.pages.size, nativeDiagrams: routes.diagrams.size }));
} finally {
  await pool.end();
}
