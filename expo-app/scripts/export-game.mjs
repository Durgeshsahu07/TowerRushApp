import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';

const expoRoot = fileURLToPath(new URL('../', import.meta.url));
const gameRoot = fileURLToPath(new URL('../../', import.meta.url));
const gameOutput = join(expoRoot, 'modules', 'towerrush-game', 'android', 'src', 'main', 'assets', 'towerrush');
const portableGodot = join(tmpdir(), 'stack-to-space-godot-4.7.2', 'Godot_v4.7.2-stable_win64_console.exe');
const godot = process.env.GODOT_BIN || (process.platform === 'win32' && existsSync(portableGodot) ? portableGodot : 'godot');

mkdirSync(gameOutput, { recursive: true });
runGodot(['--editor', '--import', '--quit']);
runGodot(['--export-release', 'Expo Web', join(gameOutput, 'index.html')]);
for (const file of ['index.html', 'index.js', 'index.wasm', 'index.pck']) {
  if (!existsSync(join(gameOutput, file))) throw new Error('Missing Web export file: ' + file);
}
const gameIcon = join(gameOutput, 'index.icon.png');
if (existsSync(gameIcon)) copyFileSync(gameIcon, join(expoRoot, 'assets', 'icon.png'));

function runGodot(args) {
  const task = spawnSync(godot, ['--headless', '--path', gameRoot, ...args], { stdio: 'inherit' });
  if (task.error) throw task.error;
  if (task.status !== 0) process.exit(task.status ?? 1);
}
