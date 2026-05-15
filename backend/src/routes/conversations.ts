import { Router, Request, Response } from 'express';
import * as db from '../db';

const router = Router();

router.get('/', (_req: Request, res: Response) => {
  res.json(db.listConversations());
});

router.get('/:id', (req: Request, res: Response) => {
  const id = req.params['id'] as string;
  const conv = db.getConversation(id);
  if (!conv) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }
  res.json(conv);
});

router.get('/:id/turns', (req: Request, res: Response) => {
  const id = req.params['id'] as string;
  const summaries = db.getTurnSummaries(id);
  res.json(summaries);
});

export default router;
