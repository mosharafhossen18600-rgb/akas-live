import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import { randomUUID } from 'node:crypto';
import { AccessToken, RoomServiceClient } from 'livekit-server-sdk';

const { LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET, PORT = 3000 } = process.env;
if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) {
  console.error('.env ফাইলে LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET বসান');
  process.exit(1);
}

const rooms = new RoomServiceClient(
  LIVEKIT_URL.replace(/^wss:/, 'https:').replace(/^ws:/, 'http:'),
  LIVEKIT_API_KEY,
  LIVEKIT_API_SECRET
);

const app = express();
app.use(cors());
app.use(express.json());

// চলমান লাইভ রুমের তালিকা
app.get('/rooms', async (_req, res) => {
  try {
    const list = await rooms.listRooms();
    res.json(
      list
        .filter((r) => r.numParticipants > 0)
        .map((r) => {
          let meta = {};
          try { meta = JSON.parse(r.metadata || '{}'); } catch {}
          return {
            room: r.name,
            title: meta.title || '',
            host: meta.host || '',
            viewers: Math.max(0, r.numParticipants - 1),
          };
        })
    );
  } catch (e) {
    res.status(500).json({ error: String(e) });
  }
});

// হোস্ট বা দর্শকের জন্য টোকেন
app.post('/join', async (req, res) => {
  try {
    const role = req.body.role === 'host' ? 'host' : 'viewer';
    const name = String(req.body.name || '').trim().slice(0, 30) || 'অতিথি';
    const identity = `${name}-${randomUUID().slice(0, 6)}`;
    let roomName = String(req.body.room || '');

    if (role === 'host') {
      roomName = `live-${randomUUID().slice(0, 8)}`;
      const title = String(req.body.title || 'আমার লাইভ').slice(0, 60);
      await rooms.createRoom({
        name: roomName,
        emptyTimeout: 60,
        metadata: JSON.stringify({ title, host: name }),
      });
    } else if (!roomName) {
      return res.status(400).json({ error: 'room লাগবে' });
    }

    const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
      identity,
      name,
      ttl: '2h',
    });
    at.addGrant({
      room: roomName,
      roomJoin: true,
      canPublish: role === 'host',        // দর্শক ভিডিও পাঠাতে পারবে না
      canSubscribe: true,
      canPublishData: true,               // চ্যাটের জন্য
    });
    res.json({ url: LIVEKIT_URL, token: await at.toJwt(), room: roomName });
  } catch (e) {
    res.status(500).json({ error: String(e) });
  }
});

app.listen(PORT, () => console.log(`Akah Live server চলছে: http://localhost:${PORT}`));
