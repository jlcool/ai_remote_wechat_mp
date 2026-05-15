import { Router, Request, Response } from 'express';
import simpleGit from 'simple-git';
import { config } from '../config';
import { runAI } from '../ai';
import * as db from '../db';

const router = Router();

router.post('/', async (req: Request, res: Response) => {
  const { message, conversationId, newSession } = req.body as {
    message: string;
    conversationId?: string;
    newSession?: boolean;
  };
  if (!message) {
    res.status(400).json({ error: 'message is required' });
    return;
  }

  // Get or create conversation
  let conv = conversationId ? db.getConversation(conversationId) : null;
  if (!conv) {
    conv = db.createConversation();
  }

  // Use Claude Code session resume when available; fall back to manual history
  const existingSessionId = newSession ? undefined : conv.claudeSessionId;
  const history = conv.turns.flatMap((t) => [
    { role: 'user' as const, content: t.userMessage },
    { role: 'assistant' as const, content: t.aiReply },
  ]);

  console.log(`[chat] conv=${conv.id} session=${existingSessionId ?? 'none'} newSession=${!!newSession}`);

  let result;
  try {
    result = await runAI(history, message, existingSessionId);
  } catch (err) {
    res.status(500).json({ error: (err as Error).message });
    return;
  }

  // Persist new session ID so future turns can resume
  if (result.claudeSessionId) {
    db.setClaudeSessionId(conv.id, result.claudeSessionId);
    console.log(`[chat] saved session=${result.claudeSessionId} conv=${conv.id}`);
  }

  // Commit any changes the AI made
  let commitSha: string | undefined;
  try {
    const git = simpleGit(config.projectPath);
    const status = await git.status();
    if (!status.isClean()) {
      await git.add('-A');
      const commit = await git.commit(`AI turn: ${message.slice(0, 60)}`);
      commitSha = commit.commit;
    }
  } catch {
    // git not available or no changes — not fatal
  }

  const turn = db.appendTurn(conv.id, {
    userMessage: message,
    aiReply: result.reply,
    screenshotBase64: result.screenshotBase64,
    commitSha,
  });

  res.json({
    conversationId: conv.id,
    turnId: turn.turnId,
    reply: result.reply,
    screenshotBase64: result.screenshotBase64,
    commitSha,
  });
});

export default router;
