// Trả mã 1 nếu có thư viện trong package.json chưa được cài, để file .bat biết mà cài thêm.
const { existsSync } = require('node:fs');
const { join } = require('node:path');

const root = join(__dirname, '..');
const { dependencies, devDependencies } = require('../package.json');
const names = Object.keys({ ...dependencies, ...devDependencies });
process.exit(names.every((n) => existsSync(join(root, 'node_modules', n))) ? 0 : 1);
