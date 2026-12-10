import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';
import { AccessToken, RoomServiceClient } from 'livekit-server-sdk';
import { OAuth2Client } from 'google-auth-library';

const { LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET, GOOGLE_CLIENT_ID, PORT = 3000 } = process.env;
if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) {
  console.error('Set LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET');
  process.exit(1);
}

const rooms = new RoomServiceClient(
  LIVEKIT_URL.replace(/^wss:/, 'https:').replace(/^ws:/, 'http:'),
  LIVEKIT_API_KEY,
  LIVEKIT_API_SECRET
);
// GOOGLE_CLIENT_ID থাকলে Google লগইন বাধ্যতামূলক, না থাকলে গেস্ট মোড (টেস্টের জন্য)
const google = GOOGLE_CLIENT_ID ? new OAuth2Client(GOOGLE_CLIENT_ID) : null;
const here = path.dirname(fileURLToPath(import.meta.url));

const app = express();
app.use(cors());
app.use(express.json());
app.use(express.static(path.join(here, 'public')));

app.get('/config', (_req, res) => res.json({ googleClientId: GOOGLE_CLIENT_ID || null }));

async function whoami(body) {
  if (!google) {
    const name = String(body.name || '').trim().slice(0, 30) || 'Guest';
    return { name, picture: '', id: 'g' };
  }
  if (!body.idToken) throw Object.assign(new Error('Google login required'), { status: 401 });
  const ticket = await google.verifyIdToken({ idToken: body.idToken, audience: GOOGLE_CLIENT_ID });
  const p = ticket.getPayload();
  return { name: String(p.name || p.email || 'User').slice(0, 30), picture: p.picture || '', id: p.sub };
}

app.get('/rooms', async (_req, res) => {
  try {
    const list = await rooms.listRooms();
    res.json(
      list
        .filter((r) => r.numParticipants > 0)
        .map((r) => {
          let m = {};
          try { m = JSON.parse(r.metadata || '{}'); } catch {}
          return {
            room: r.name,
            title: m.title || '',
            host: m.host || '',
            type: m.type === 'audio' ? 'audio' : 'video',
            viewers: Math.max(0, r.numParticipants - 1),
          };
        })
    );
  } catch (e) {
    res.status(500).json({ error: String(e) });
  }
});

app.post('/join', async (req, res) => {
  try {
    const user = await whoami(req.body);
    const role = req.body.role === 'host' ? 'host' : 'viewer';
    let roomName = String(req.body.room || '');
    let type = req.body.type === 'audio' ? 'audio' : 'video';

    if (role === 'host') {
      roomName = `live-${randomUUID().slice(0, 8)}`;
      const title = String(req.body.title || '').trim().slice(0, 60) || 'Live';
      await rooms.createRoom({
        name: roomName,
        emptyTimeout: 60,
        metadata: JSON.stringify({ title, host: user.name, type }),
      });
    } else {
      if (!roomName) return res.status(400).json({ error: 'room required' });
      const found = (await rooms.listRooms([roomName]))[0];
      if (!found) return res.status(404).json({ error: 'room not found' });
      try { type = JSON.parse(found.metadata || '{}').type === 'audio' ? 'audio' : 'video'; } catch {}
    }

    const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
      identity: `${user.id}-${randomUUID().slice(0, 6)}`,
      name: user.name,
      metadata: JSON.stringify({ picture: user.picture }),
      ttl: '3h',
    });
    at.addGrant({
      room: roomName,
      roomJoin: true,
      canPublish: role === 'host' || type === 'audio', // ভয়েস রুমে সবাই মাইক নিতে পারে
      canSubscribe: true,
      canPublishData: true,
    });
    res.json({ url: LIVEKIT_URL, token: await at.toJwt(), room: roomName, type });
  } catch (e) {
    res.status(e.status || 500).json({ error: e.message || String(e) });
  }
});

app.listen(PORT, () => console.log(`Akah Live running on :${PORT}`));
