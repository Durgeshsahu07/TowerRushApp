import { spawn } from 'node:child_process';
import { createReadStream, existsSync } from 'node:fs';
import { stat } from 'node:fs/promises';
import { createServer } from 'node:http';
import { createRequire } from 'node:module';
import { extname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const assetDirectory = fileURLToPath(new URL('../modules/towerrush-game/android/src/main/assets/towerrush/', import.meta.url));
if (!existsSync(join(assetDirectory, 'index.html'))) {
  console.error('Export the game first with npm run game:export.');
  process.exit(1);
}

const port = 8877;
const contentTypes = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.wasm': 'application/wasm',
  '.pck': 'application/octet-stream',
  '.png': 'image/png',
};

const server = createServer(async (request, response) => {
  const path = request.url?.split('?', 1)[0];
  const filename = path === '/' ? 'index.html' : path?.slice(1);
  if (!filename || !/^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/.test(filename)) {
    response.writeHead(404).end();
    return;
  }
  if (request.method !== 'GET' && request.method !== 'HEAD') {
    response.writeHead(405, { Allow: 'GET, HEAD' }).end();
    return;
  }

  const file = join(assetDirectory, filename);
  const info = await stat(file).catch(() => null);
  if (!info?.isFile()) {
    response.writeHead(404).end();
    return;
  }
  response.writeHead(200, {
    'Content-Type': contentTypes[extname(filename)] || 'application/octet-stream',
    'Content-Length': info.size,
    'Cache-Control': 'no-store',
  });
  if (request.method === 'HEAD') response.end();
  else createReadStream(file).on('error', () => response.destroy()).pipe(response);
});

server.on('error', (error) => {
  console.error('Game preview server:', error.message);
  process.exit(1);
});

server.listen(port, '127.0.0.1', () => {
  console.log('Towerrush game preview listening on port ' + port);
  const supplied = process.argv.slice(2);
  const networkFlags = ['--host', '--lan', '--localhost', '--tunnel'];
  const host = supplied.some(arg => networkFlags.includes(arg)) ? [] : ['--localhost'];
  const metroPort = supplied.some(arg => arg === '--port' || arg.startsWith('--port=')) ? [] : ['--port', '8085'];
  const expo = spawn(process.execPath, [require.resolve('expo/bin/cli'), 'start', '--go', ...host, ...metroPort, ...supplied], {
    stdio: 'inherit',
  });
  expo.on('exit', (code) => server.close(() => process.exit(code ?? 0)));
  for (const signal of ['SIGINT', 'SIGTERM']) {
    process.on(signal, () => expo.kill(signal));
  }
});
