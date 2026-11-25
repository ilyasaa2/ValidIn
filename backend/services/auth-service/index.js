const express = require('express');
const app = express();
app.use(express.json());

const PORT = process.env.PORT || 8001;

// 5 Official UNTIDAR Roles: 4 Officers + Security Guard (Satpam)
const USERS = [
  {
    id: 'usr-1',
    role: 'sekretaris',
    name: 'Hanif Abdillah Alatas',
    idNum: 'NPM. 2420506041',
    title: 'Sekretaris Panitia DigitalWave 2026',
    email: 'hanif.abdillah@students.untidar.ac.id'
  },
  {
    id: 'usr-2',
    role: 'ketua_pelaksana',
    name: 'Emannuel Henji Pratama Putra',
    idNum: 'NPM. 2505060012',
    title: 'Ketua Panitia Pelaksana',
    email: 'emannuel.henji@students.untidar.ac.id'
  },
  {
    id: 'usr-3',
    role: 'ketua_himatif',
    name: 'Naufal Miftakhul Siddiq',
    idNum: 'NPM. 2440506060',
    title: 'Ketua Umum HIMATIF UNTIDAR',
    email: 'naufal.miftakhul@students.untidar.ac.id'
  },
  {
    id: 'usr-4',
    role: 'wadek',
    name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
    idNum: 'NIP. 197510302021211005',
    title: 'Wakil Dekan Bidang Akademik & Kemahasiswaan FT UNTIDAR',
    email: 'sigit.iswahyudi@untidar.ac.id'
  },
  {
    id: 'usr-5',
    role: 'satpam',
    name: 'Sutrisno',
    idNum: 'SAT-UNTIDAR-09',
    title: 'Petugas Keamanan Kampus FT UNTIDAR',
    email: 'keamanan.ft@untidar.ac.id'
  }
];

// Health check
app.get('/health', (req, res) => res.json({ status: 'healthy', service: 'auth-service' }));

// List all roles (Public / Diagnostic)
app.get('/api/v1/auth/users', (req, res) => res.json({ status: 'success', data: USERS }));

// Login
app.post('/api/v1/auth/login', (req, res) => {
  const { role } = req.body;
  const user = USERS.find(u => u.role === role) || USERS[0];
  const token = `token_untidar_${user.role}_${Date.now()}`;

  res.json({
    status: 'success',
    data: {
      user,
      token,
      expiresIn: '24h'
    }
  });
});

// Profile & Validate Token
app.get('/api/v1/auth/me', (req, res) => {
  const authHeader = req.headers.authorization || '';
  let role = 'sekretaris';
  if (authHeader.includes('wadek')) role = 'wadek';
  else if (authHeader.includes('ketua_himatif')) role = 'ketua_himatif';
  else if (authHeader.includes('ketua_pelaksana')) role = 'ketua_pelaksana';
  else if (authHeader.includes('satpam')) role = 'satpam';

  const user = USERS.find(u => u.role === role) || USERS[0];
  res.json({ status: 'success', data: user });
});

if (require.main === module) {
  app.listen(PORT, () => {
    console.log(`[Auth Service] Running on port ${PORT}`);
  });
}

module.exports = app;
