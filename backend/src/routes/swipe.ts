import { Router, Request, Response } from 'express';
import * as automatorService from '../automator';

const router = Router();

router.post('/', async (req: Request, res: Response) => {
  const { x1, y1, x2, y2 } = req.body as { x1: number; y1: number; x2: number; y2: number };
  if (
    typeof x1 !== 'number' || typeof y1 !== 'number' ||
    typeof x2 !== 'number' || typeof y2 !== 'number' ||
    [x1, y1, x2, y2].some(v => v < 0 || v > 1)
  ) {
    res.status(400).json({ error: 'x1/y1/x2/y2 must be numbers between 0 and 1' });
    return;
  }
  const ok = await automatorService.swipe(x1, y1, x2, y2);
  if (!ok) {
    res.status(503).json({ error: 'Automator not connected or swipe failed' });
    return;
  }
  res.json({ ok: true });
});

export default router;
