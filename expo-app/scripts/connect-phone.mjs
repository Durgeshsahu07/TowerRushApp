import { spawnSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { tmpdir } from 'node:os';

const args = process.argv.slice(2);
const pairByQr = args.includes('--pair-qr');
const pairByCode = args.includes('--pair-code');
const metroPort = Number(args.find(arg => arg !== '--pair-qr' && arg !== '--pair-code') ?? '8085');
if (!Number.isInteger(metroPort) || metroPort < 1 || metroPort > 65535) {
  throw new Error('Specify a valid Metro port.');
}
if (pairByQr && pairByCode) throw new Error('Choose one pairing method.');

const binary = process.platform === 'win32' ? 'adb.exe' : 'adb';
const sdkLocations = [
  process.env.ANDROID_HOME,
  process.env.ANDROID_SDK_ROOT,
  join(tmpdir(), 'towerrush-apk-472', 'sdk'),
].filter(Boolean);
const adb = sdkLocations
  .map(sdk => join(sdk, 'platform-tools', binary))
  .find(existsSync) ?? binary;

if (pairByQr || pairByCode) {
  let target = '--qr';
  let directEndpoint;
  if (pairByCode) {
    const discovery = spawnSync(adb, ['mdns', 'services'], { encoding: 'utf8' });
    const services = Array.from((discovery.stdout ?? '').matchAll(/\s_adb-tls-(pairing|connect)\._tcp[ \t]+(\S+)/g));
    const pairingEndpoints = [...new Set(services.filter(service => service[1] === 'pairing').map(service => service[2]))];
    if (pairingEndpoints.length !== 1) {
      console.error('Open Pair device with pairing code on one Android phone, leave the six-digit code visible, and run this command again.');
      process.exit(1);
    }
    target = pairingEndpoints[0];
    const hostPrefix = target.slice(0, target.lastIndexOf(':') + 1);
    directEndpoint = services.find(service => service[1] === 'connect' && service[2].startsWith(hostPrefix))?.[2];
  }

  const pairing = spawnSync(adb, ['pair', target], { stdio: 'inherit' });
  if (pairing.error || pairing.status !== 0) process.exit(1);

  if (directEndpoint) spawnSync(adb, ['connect', directEndpoint], { timeout: 8000, stdio: 'inherit' });

  // Pairing and the initial debug connection arrive separately over Wi-Fi.
  const connection = spawnSync(adb, ['wait-for-device'], { timeout: 8000, stdio: 'inherit' });
  if (connection.error || connection.status !== 0) {
    console.error('ADB could not connect after pairing. Use adb connect with the IP address and port shown on the main Wireless debugging screen, then run npm run phone.');
    process.exit(1);
  }
}

for (const port of new Set([8877, metroPort])) {
  const forwarded = spawnSync(adb, ['reverse', 'tcp:' + port, 'tcp:' + port], { stdio: 'inherit' });
  if (forwarded.error || forwarded.status !== 0) {
    console.error('Connect an Android phone by USB and allow debugging, or pair it over Wi-Fi with npm run phone -- --pair-code.');
    process.exit(1);
  }
}

console.log('Open exp://127.0.0.1:' + metroPort + ' in Expo Go.');
