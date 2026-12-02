// Use NODE_OPTIONS=--require=<absolute path> for no-secrets/no-database tests.
// ponytail: installed CommonJS clients only; add a guard if another driver is introduced.
const { createRequire } = require('node:module');
const { resolve } = require('node:path');
for (const base of ['../../package.json', '../../backend/package.json']) {
  const load = createRequire(resolve(__dirname, base));
  const dotenv = load('dotenv');
  dotenv.config = dotenv.configDotenv = () => ({ parsed: {} });
  const mysql = load('mysql2');
  const promise = load('mysql2/promise');
  const blocked = () => { throw new Error('OFFLINE TEST: real database access forbidden'); };
  mysql.createConnection = promise.createConnection = blocked;
  for (const driver of [mysql, promise]) {
    const createPool = driver.createPool;
    driver.createPool = (...args) => {
      const pool = createPool(...args);
      pool.query = pool.execute = pool.getConnection = blocked;
      return pool;
    };
  }
}
