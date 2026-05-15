import { Router, Request, Response } from 'express';
import * as automatorService from '../automator';

const router = Router();

router.get('/', async (_req: Request, res: Response) => {
  const base64 = await automatorService.screenshot();
  if (!base64) {
    res.status(503).json({ error: 'Automator not connected or screenshot failed' });
    return;
  }
  res.json({ screenshot: base64 });
});

export default router;
