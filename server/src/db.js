import mysql from 'mysql2/promise';

const { DB_HOST, DB_PORT, DB_USER, DB_PASSWORD, DB_NAME } = process.env;
if (!DB_USER || !DB_NAME || !DB_PASSWORD) throw new Error('Set DB_USER, DB_PASSWORD and DB_NAME');

export const pool = mysql.createPool({
  host: DB_HOST || '127.0.0.1',
  port: Number(DB_PORT || 3306),
  user: DB_USER,
  password: DB_PASSWORD,
  database: DB_NAME,
  charset: 'utf8mb4',
  timezone: 'Z',
  jsonStrings: true,
  flags: '-FOUND_ROWS',
  connectionLimit: 5,
});

export async function transaction(work, { snapshot = false } = {}) {
  const client = await pool.getConnection();
  try {
    if (snapshot) await client.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ');
    await client.beginTransaction();
    const result = await work(client);
    await client.commit();
    return result;
  } catch (error) {
    await client.rollback();
    throw error;
  } finally {
    client.release();
  }
}
