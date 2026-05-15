import express from 'express';
import * as fs from 'fs';
import * as path from 'path';
import simpleGit from 'simple-git';
import { config } from './config';
import { authMiddleware } from './middleware/auth';
import * as automatorService from './automator';
import screenshotRouter from './routes/screenshot';
import clickRouter from './routes/click';
import swipeRouter from './routes/swipe';
import chatRouter from './routes/chat';
import conversationsRouter from './routes/conversations';
import historyRouter from './routes/history';

const app = express();
app.use(express.json());

app.use((req, _res, next) => {
  const params: Record<string, unknown> = {};
  if (Object.keys(req.query).length) params.query = req.query;
  if (req.body && Object.keys(req.body).length) params.body = req.body;
  const suffix = Object.keys(params).length ? ` ${JSON.stringify(params)}` : '';
  console.log(`[req] ${req.method} ${req.path}${suffix}`);
  next();
});

async function ensureGit(): Promise<void> {
  const { projectPath } = config;
  if (!fs.existsSync(projectPath)) {
    console.warn(`[git] projectPath does not exist: ${projectPath}`);
    return;
  }
  const gitDir = path.join(projectPath, '.git');
  if (!fs.existsSync(gitDir)) {
    await simpleGit(projectPath).init();
    console.log(`[git] initialized repo at ${projectPath}`);
  } else {
    console.log(`[git] repo already exists at ${projectPath}`);
  }
}

app.get('/health', (_req, res) => {
  res.json({ ok: true });
});

app.use(authMiddleware);
app.use('/screenshot', screenshotRouter);
app.use('/click', clickRouter);
app.use('/swipe', swipeRouter);
app.use('/chat', chatRouter);
app.use('/conversations', conversationsRouter);
app.use('/history', historyRouter);

const PORT = process.env.PORT ? parseInt(process.env.PORT) : 3000;

async function main(): Promise<void> {
  await ensureGit();
  await automatorService.connect();
  app.listen(PORT, () => {
    console.log(`[server] listening on http://localhost:${PORT}`);
  });
}

main().catch((err) => {
  console.error('[server] startup error:', err);
  process.exit(1);
});
