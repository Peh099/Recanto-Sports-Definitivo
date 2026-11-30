// Forward one ENet client through a fixed delay in each direction.
// node tools/udp_delay_proxy.js <listen-port> <host-port> <delay-ms>
const dgram = require('dgram');
const [listenPort, hostPort, delayMs] = process.argv.slice(2).map(Number);
if (!Number.isInteger(listenPort) || listenPort < 1 || listenPort > 65535 ||
    !Number.isInteger(hostPort) || hostPort < 1 || hostPort > 65535 ||
    listenPort === hostPort || !Number.isFinite(delayMs) || delayMs < 0) {
  console.error('Usage: node tools/udp_delay_proxy.js <listen-port> <host-port> <delay-ms>');
  process.exit(1);
}
const socket = dgram.createSocket('udp4');
let client;
socket.on('message', (message, peer) => {
  const fromHost = peer.address === '127.0.0.1' && peer.port === hostPort;
  if (!fromHost) client = peer;
  const destination = fromHost ? client : { address: '127.0.0.1', port: hostPort };
  if (destination) setTimeout(() => socket.send(message, destination.port, destination.address), delayMs);
});
socket.bind(listenPort, '127.0.0.1');
