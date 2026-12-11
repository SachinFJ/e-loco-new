import { createReadStream } from 'node:fs';
import { createInterface } from 'node:readline';

const routes = {
  'three-phase': {
    quick: ['tpqtlst', 'tpqtlst2'],
    faults: ['tptrobnam', 'tpmcbtrip', 'tprf', 'tpspeqpt', 'serfau'],
    equipment: ['g9loc', 'tploc', 'tpiso', 'tpdata'],
    circuits: ['tpelckts', 'tpckts', 'maintckts'],
    brakes: ['tpe70', 'tpccb1', 'tpccb2', 'tpdl', 'tpdl2', 'tpdl3', 'tppnckts', 'tppnpanl'],
    instructions: ['tpchlst', 'tpch2', 'tpch', 'tptst', 'tpinsa', 'tpinstru', 'tpserinstru'],
  },
  conventional: {
    quick: ['sertro', 'qtsdmisc', 'qtsdtripconv', 'icdjqtsd', 'qtsdpnu', 'qtsiv', 'trosign2',
      'qtmicr', 'qtsafty', 'qtsdtfcon', 'qtmu'],
    faults: ['convmis', 'convtf', 'mufail', 'convsafrel', 'convtrip', 'sivfail', 'icdj',
      'convqtt', 'mpfail', 'opa', 'opb', 'trosign'],
    equipment: ['convloc', 'convdata'],
    circuits: ['circuits'],
    brakes: ['convpnu', 'convbr'],
    instructions: ['ccptconv', 'convchlst', 'convinstru', 'convinsaf',
      'convtes', 'convintech', 'convope', 'convch', 'convch2'],
  },
  'emu-memu': {
    faults: ['memmis', 'mempn', 'memicdj', 'memtra', 'memtrip'],
    equipment: ['memloc'],
    circuits: ['cktsmemu'],
    instructions: ['meminstru'],
  },
};

const classes = new Map();
for (const [family, sections] of Object.entries(routes)) {
  for (const [section, names] of Object.entries(sections)) {
    for (const name of names) classes.set(name, { family, section });
  }
}

const nativeDiagrams = new Set(['g9loc', 'tploc', 'tpckts', 'tpelckts', 'tppnckts', 'tppnpanl',
  'maintckts', 'convloc', 'circuits', 'convbr', 'memloc', 'cktsmemu']);

const faultScreens = new Map([
  ['tptrobnam', 'without-number'], ['tpmcbtrip', 'mcb'], ['tprf', 'running'], ['tpspeqpt', 'special'],
]);

export async function readReferenceRoutes(dumpPath, assetNames) {
  const pages = new Map();
  const diagrams = new Map();
  const faultGroups = new Map();
  if (!dumpPath) return { pages, diagrams, faultGroups };
  const htmlNames = new Map(assetNames.filter((name) => name.endsWith('.html'))
    .map((name) => [name.slice(0, -5), name]));
  const allowed = new Set(assetNames);
  const lines = createInterface({ input: createReadStream(dumpPath), crlfDelay: Infinity });
  let activity = '';
  for await (const line of lines) {
    if (line.includes('Class descriptor')) activity = line.match(/Lettc\/bza\/scr\/([^;$]+)[;$]/)?.[1] || '';
    const route = classes.get(activity);
    if (!route || !line.includes('const-string')) continue;
    const value = line.match(/const-string v\d+, "([^"]+)"/)?.[1].toLowerCase();
    if (!value) continue;
    const html = htmlNames.get(value.replace(/\.html$/, ''));
    if (html) {
      const priority = activity === 'serfau' || activity === 'tpserinstru' ? 0 : route.section === 'quick' ? 2 : 1;
      if (!pages.has(html) || pages.get(html).priority < priority) pages.set(html, { ...route, priority });
      const group = faultScreens.get(activity);
      if (group) {
        if (!faultGroups.has(html)) faultGroups.set(html, new Set());
        faultGroups.get(html).add(group);
      }
    }
    if (nativeDiagrams.has(activity) && /\.(jpg|png)$/.test(value) && allowed.has(value)) {
      diagrams.set([route.family, route.section, value].join('/'), { ...route, name: value });
    }
  }
  return { pages, diagrams, faultGroups };
}
