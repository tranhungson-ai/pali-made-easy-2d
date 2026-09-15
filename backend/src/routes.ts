import { Router, Request, Response } from 'express';
import { requireAuth, AuthRequest } from './auth.js';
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

router.post('/save', requireAuth, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const payload = (req.body && typeof req.body === 'object') ? req.body : {};
    const result = await upsertSave(req.user!.uid, payload as Record<string, unknown>);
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
