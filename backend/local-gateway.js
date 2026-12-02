const http = require('http');
const path = require('path');
const { spawn } = require('child_process');

const GATEWAY_PORT = Number(process.env.PORT || 8000);

const SERVICES = [
  {
    name: 'auth-service',
    prefix: '/api/v1/auth',
    port: 8001,
    entry: path.join(__dirname, 'services', 'auth-service', 'index.js'),
    env: { PORT: '8001' }
  },
  {
    name: 'document-service',
    prefix: '/api/v1/documents',
    port: 8002,
    entry: path.join(__dirname, 'services', 'document-service', 'index.js'),
    env: { PORT: '8002', VERIFICATION_SVC_URL: 'http://127.0.0.1:8004' }
  },
  {
    name: 'notary-service',
    prefix: '/api/v1/notary',
    port: 8003,
    entry: path.join(__dirname, 'services', 'notary-service', 'index.js'),
    env: { PORT: '8003', VERIFY_CACHE_URL: 'http://127.0.0.1:8004' }
  },
  {
    name: 'verification-service',
    prefix: '/api/v1/verification',
    port: 8004,
    entry: path.join(__dirname, 'services', 'verification-service', 'index.js'),
    env: { PORT: '8004' }
  }
];

const children = [];

function startServices() {
  for (const svc of SERVICES) {
    const child = spawn(process.execPath, [svc.entry], {
      cwd: path.dirname(svc.entry),
      env: { ...process.env, ...svc.env },
      stdio: 'inherit'
    });
    child.on('exit', (code) => {
      if (code !== null && code !== 0) {
        console.error(`[Gateway] ${svc.name} exited with code ${code}`);
      }
    });
    children.push(child);
  }
}

function setCorsHeaders(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type, Accept, Origin, X-Requested-With');
}

const server = http.createServer((req, res) => {
  setCorsHeaders(res);

  if (req.method === 'OPTIONS') {
    res.writeHead(204);
    return res.end();
  }

  const reqPath = (req.url || '/').split('?')[0];

  if (reqPath === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    return res.end(
      JSON.stringify({
        status: 'healthy',
        system: 'ValidIn Local Node Gateway (No Docker)',
        services: SERVICES.map((s) => ({ name: s.name, port: s.port, prefix: s.prefix }))
      })
    );
  }

  const target = SERVICES.find((s) => reqPath.startsWith(s.prefix));
  if (!target) {
    res.writeHead(404, { 'Content-Type': 'application/json' });
    return res.end(JSON.stringify({ status: 'error', message: `Endpoint ${reqPath} tidak ditemukan di API Gateway` }));
  }

  const proxyReq = http.request(
    {
      hostname: '127.0.0.1',
      port: target.port,
      path: req.url,
      method: req.method,
      headers: { ...req.headers, host: `127.0.0.1:${target.port}` }
    },
    (proxyRes) => {
      const headers = { ...proxyRes.headers };
      headers['access-control-allow-origin'] = '*';
      headers['access-control-allow-methods'] = 'GET, POST, PUT, PATCH, DELETE, OPTIONS';
      headers['access-control-allow-headers'] = 'Authorization, Content-Type, Accept, Origin, X-Requested-With';
      res.writeHead(proxyRes.statusCode || 500, headers);
      proxyRes.pipe(res, { end: true });
    }
  );

  proxyReq.on('error', (err) => {
    res.writeHead(502, { 'Content-Type': 'application/json' });
    res.end(
      JSON.stringify({
        status: 'error',
        message: `Layanan ${target.name} belum siap: ${err.message}`
      })
    );
  });

  req.pipe(proxyReq, { end: true });
});

function shutdown() {
  console.log('\n[ValidIn Gateway] Menghentikan semua layanan...');
  for (const child of children) {
    try {
      child.kill();
    } catch (_) {}
  }
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 1000);
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);

startServices();
server.listen(GATEWAY_PORT, () => {
  console.log(`[ValidIn Local API Gateway] Aktif di http://localhost:${GATEWAY_PORT}`);
  console.log('Tekan Ctrl+C untuk menghentikan seluruh layanan.');
});
