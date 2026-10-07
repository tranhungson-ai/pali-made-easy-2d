import { Router, Request, Response, NextFunction } from 'express';
import { requireAuth, AuthRequest, verifyGoogleIdToken } from './auth.js';
import { upsertSave, getSave, getLeaderboard } from './store.js';
import { gradeWithLLM } from './grade.js';

export const router = Router();

router.get('/health', (_req: Request, res: Response) => {
  res.json({ status: 'ok' });
});

router.get('/llm-status', (_req: Request, res: Response) => {
  const key = process.env.GRADE_LLM_API_KEY || '';
  const base = process.env.GRADE_LLM_API_BASE || '';
  const model = process.env.GRADE_LLM_MODEL || '';
  if (!key) {
    res.json({ ok: false, reason: 'no_key' });
    return;
  }
  // gọi thử model với prompt tối thiểu, đo độ trễ
  const started = Date.now();
  fetch(`${base}/chat/completions`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${key}` },
    body: JSON.stringify({
      model,
      max_tokens: 16,
      messages: [{ role: 'user', content: 'ping' }],
    }),
    signal: AbortSignal.timeout(10_000),
  })
    .then(async (r) => {
      const ok = r.ok;
      const ms = Date.now() - started;
      res.json({ ok, model, ms });
    })
    .catch((e: unknown) => {
      const err = e as { name?: string };
      const isTimeout = err?.name === 'AbortError' || err?.name === 'TimeoutError';
      const reason = isTimeout ? 'timeout' : String(e);
      res.json({ ok: false, model, reason, ms: Date.now() - started });
    });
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

router.post(
  '/grade',
  (req: Request, res: Response, next: NextFunction) => {
    if (!process.env.GRADE_LLM_OR_API_KEY && !process.env.GRADE_LLM_API_KEY && !process.env.GRADE_LLM_FALLBACK_API_KEY) {
      res.status(503).json({ fallback: true });
      return;
    }
    next();
  },
  requireAuth,
  async (req: AuthRequest, res: Response): Promise<void> => {
    try {
      const rawBody = req.body;
      if (!rawBody || typeof rawBody !== 'object') {
        res.status(400).json({ error: 'Invalid payload' });
        return;
      }
      if (JSON.stringify(rawBody).length > 4096) {
        res.status(400).json({ error: 'Payload exceeds 4 KiB limit' });
        return;
      }
      const { prompt, expected, given } = rawBody as Record<string, unknown>;
      if (typeof prompt !== 'string' || typeof given !== 'string' || !Array.isArray(expected)) {
        res.status(400).json({ error: 'Missing or invalid fields (prompt, expected, given required)' });
        return;
      }
      if (expected.length > 20 || expected.some((e: unknown) => typeof e !== 'string')) {
        res.status(400).json({ error: 'expected must be an array of strings with at most 20 elements' });
        return;
      }
      const result = await gradeWithLLM({ prompt, expected: expected as string[], given });
      if (!result) {
        res.status(503).json({ fallback: true });
        return;
      }
      res.json(result);
    } catch {
      res.status(503).json({ fallback: true });
    }
  }
);

