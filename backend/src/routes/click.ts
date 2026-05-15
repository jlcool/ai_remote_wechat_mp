import { Router, Request, Response } from 'express';
import * as automatorService from '../automator';

const router = Router();

router.post('/', async (req: Request, res: Response) => {
  const { x, y } = req.body as { x: number; y: number };
  if (typeof x !== 'number' || typeof y !== 'number' || x < 0 || x > 1 || y < 0 || y > 1) {
    res.status(400).json({ error: 'x and y must be numbers between 0 and 1' });
    return;
  }
  const ok = await automatorService.click(x, y);
  if (!ok) {
    res.status(503).json({ error: 'Automator not connected or click failed' });
    return;
  }
  res.json({ ok: true });
});

export default router;
