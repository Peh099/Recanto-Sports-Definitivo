// Forward one ENet client through a fixed delay in each direction.
// node tools/udp_delay_proxy.js <listen-port> <host-port> <delay-ms> [variation-ms] [drop-every] [activation-file]
const dgram = require('dgram');
const { existsSync } = require('fs');
const [listenPort, hostPort, delayMs, variationMs = 0, dropEvery = 0] = process.argv.slice(2, 7).map(Number);
const activationFile = process.argv[7];
if (!Number.isInteger(listenPort) || listenPort < 1 || listenPort > 65535 ||
    !Number.isInteger(hostPort) || hostPort < 1 || hostPort > 65535 ||
    listenPort === hostPort || !Number.isFinite(delayMs) || delayMs < 0 ||
    !Number.isFinite(variationMs) || variationMs < 0 || variationMs > delayMs ||
    !Number.isInteger(dropEvery) || dropEvery < 0 || dropEvery === 1) {
  console.error('Usage: node tools/udp_delay_proxy.js <listen-port> <host-port> <delay-ms> [variation-ms] [drop-every] [activation-file]');
  process.exit(1);
}
const socket = dgram.createSocket('udp4');
let client;
const packetCounts = [0, 0];
const delayPattern = [0, -1, 1, -0.5, 0.5];
socket.on('message', (message, peer) => {
  const fromHost = peer.address === '127.0.0.1' && peer.port === hostPort;
  if (!fromHost) client = peer;
  const destination = fromHost ? client : { address: '127.0.0.1', port: hostPort };
  if (!destination) return;
  if (activationFile && !existsSync(activationFile)) {
    socket.send(message, destination.port, destination.address);
    return;
  }
  const ordinal = ++packetCounts[fromHost ? 0 : 1];
  if (dropEvery > 0 && ordinal % dropEvery === 0) {
    console.log(`Dropped datagram ${ordinal} from ${fromHost ? 'host' : 'guest'}`);
    return;
  }
  const delay = delayMs + variationMs * delayPattern[(ordinal - 1) % delayPattern.length];
  setTimeout(() => socket.send(message, destination.port, destination.address), delay);
});
socket.bind(listenPort, '127.0.0.1');
