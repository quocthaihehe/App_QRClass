'use strict';

const http = require('node:http');
const path = require('node:path');
const { openDatabase } = require('./db');
const { createApp } = require('./app');

const PORT = Number.parseInt(process.env.PORT || '8080', 10);
const HOST = process.env.HOST || '0.0.0.0';
const DB_PATH = process.env.QRCLASS_DB_PATH || path.join(__dirname, '..', 'data', 'qrclass.db');

const db = openDatabase(DB_PATH);
const app = createApp(db);

const server = http.createServer((req, res) => {
  app(req, res);
});

server.listen(PORT, HOST, () => {
  console.log(`QRClass Backend listening on http://${HOST}:${PORT}`);
  console.log(`SQLite DB: ${DB_PATH}`);
});
