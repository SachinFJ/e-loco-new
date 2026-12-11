import { transaction } from './db.js';

export function writeCatalog(work) {
  return transaction(async (client) => {
    await client.query('SELECT revision FROM tsd_catalog WHERE id = 1 FOR UPDATE');
    return work(client);
  });
}

export async function storeMedia(client, id, { type, bytes }) {
  const [result] = await client.execute(
    'INSERT INTO tsd_media (id, content_type, bytes) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE id = id',
    [id, type, bytes],
  );
  return result.affectedRows > 0;
}

export async function storeEntry(client, entry) {
  const source = {
    article_key: entry.articleKey,
    locale: entry.locale,
    family: entry.family,
    section: entry.section,
    title: entry.title,
    fault_code: entry.code,
    body_html: entry.html,
    search_text: entry.searchText,
    source_label: entry.source,
    source_file: entry.sourceFile,
  };
  if (entry.directoryGroup) {
    source.directory_group = entry.directoryGroup;
    source.directory_order = entry.directoryOrder;
    source.quiz_data = entry.quiz == null ? null : JSON.stringify(entry.quiz);
  }
  const columns = Object.keys(source);
  const assignments = columns.map((column) => `${column} = IF(edited_at IS NULL, VALUES(${column}), ${column})`);
  const [result] = await client.execute(
    `INSERT INTO tsd_entries (id, fault_groups, ${columns.join(', ')})
     VALUES (?, '[]', ${columns.map(() => '?').join(', ')})
     ON DUPLICATE KEY UPDATE ${assignments.join(', ')}`,
    [entry.id, ...Object.values(source)],
  );
  return result.affectedRows > 0;
}
