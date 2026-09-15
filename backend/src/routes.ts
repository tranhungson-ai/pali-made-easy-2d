import { Router, Request, Response } from 'express';
import { requireAuth, AuthRequest, verifyGoogleIdToken } from './auth.js';
import { upsertSave, getSave, getLeaderboard } from './store.js';

export const router = Router();

router.get('/health', (_req: Request, res: Response) => {
  res.json({ status: 'ok' });
});

router.all('/auth/verify', requireAuth, (req: AuthRequest, res: Response) => {
  res.json({
    uid: req.user!.uid,
    email: req.user?.email,
    name: req.user?.name,
  });
});


// OAuth authorization-code exchange (Plan B): the game navigates to Google,
// comes back with ?code=..., and the backend swaps it for an id_token using
// the client secret. No iframe, no FedCM, no popup dependency.
router.post('/auth/code', async (req: Request, res: Response): Promise<void> => {
  const code = String((req.body as Record<string, unknown>)?.code ?? '');
  const cid = process.env.GOOGLE_CLIENT_ID;
  const secret = process.env.GOOGLE_CLIENT_SECRET;
  const redirectUri = process.env.GOOGLE_REDIRECT_URI ?? 'https://pali-made-easy.vercel.app/';
  if (!code) { res.status(400).json({ error: 'missing code' }); return; }
  if (!cid || !secret) { res.status(500).json({ error: 'server oauth not configured' }); return; }
  const r = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({ code, client_id: cid, client_secret: secret, redirect_uri: redirectUri, grant_type: 'authorization_code' }),
  });
  const tok = (await r.json()) as Record<string, unknown>;
  if (!r.ok || typeof tok.id_token !== 'string') {
    res.status(401).json({ error: 'code exchange failed' });
    return;
  }
  const user = await verifyGoogleIdToken(tok.id_token);
  if (!user) { res.status(401).json({ error: 'invalid id token' }); return; }
  res.json({ uid: user.uid, email: user.email, name: user.name, id_token: tok.id_token });
});

router.post('/save', requireAuth, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const payload = (req.body && typeof req.body === 'object') ? req.body : {};
    const result = await upsertSave(req.user!.uid, payload as Record<string, unknown>, req.user?.email ?? '');
    res.json(result);
  } catch (error) {
    res.status(500).json({ error: 'Failed to persist save document' });
  }
});

router.get('/save', requireAuth, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const save = await getSave(req.user!.uid);
    if (!save) {
      res.status(404).json({ error: 'Save document not found' });
      return;
    }
    res.json(save);
  } catch (error) {
    res.status(500).json({ error: 'Failed to retrieve save document' });
  }
});

router.get('/leaderboard', async (req: Request, res: Response): Promise<void> => {
  try {
    const topParam = parseInt(req.query.top as string, 10);
    const top = isNaN(topParam) || topParam <= 0 ? 20 : topParam;
    const leaderboard = await getLeaderboard(top);
    res.json({ leaderboard });
  } catch (error) {
    res.status(500).json({ error: 'Failed to retrieve leaderboard' });
  }
});
