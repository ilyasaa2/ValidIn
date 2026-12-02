const app = require('../api/index');

const PORT = Number(process.env.PORT || 8000);
const HOST = process.env.HOST || '0.0.0.0';

const server = app.listen(PORT, HOST, () => {
  console.log(`[ValidIn API v0.4.0] Aktif di http://${HOST === '0.0.0.0' ? '127.0.0.1' : HOST}:${PORT}/api/v1`);
});

function shutdown() {
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 1000);
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
