import { Router, Request, Response } from 'express';
import simpleGit from 'simple-git';
import { config } from '../config';
import * as db from '../db';

const router = Router();

router.post('/rollback', async (req: Request, res: Response) => {
  const { conversationId, targetTurnId } = req.body as { conversationId: string; targetTurnId: string };
  if (!conversationId || !targetTurnId) {
    res.status(400).json({ error: 'conversationId and targetTurnId are required' });
    return;
  }

  const conv = db.getConversation(conversationId);
  if (!conv) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  const targetTurn = conv.turns.find((t) => t.turnId === targetTurnId);
  if (!targetTurn) {
    res.status(404).json({ error: 'Turn not found' });
    return;
  }

  // Git reset to the commit of the target turn
  if (targetTurn.commitSha) {
    try {
      const git = simpleGit(config.projectPath);
      await git.reset(['--hard', targetTurn.commitSha]);
    } catch (err) {
      res.status(500).json({ error: `git reset failed: ${(err as Error).message}` });
      return;
    }
  }

  // Truncate conversation history
  db.truncateAfterTurn(conversationId, targetTurnId);

  res.json({ ok: true, targetTurnId });
});

export default router;
