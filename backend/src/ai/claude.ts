import { spawn, execFileSync } from 'child_process';
import { config } from '../config';
import * as automatorService from '../automator';
import type { AiMessage, AiResult } from './index';

function buildExtendedPath(): string {
  return [
    process.env.PATH,
    '/usr/local/bin',
    '/opt/homebrew/bin',
    `${process.env.HOME}/.npm-global/bin`,
    `${process.env.HOME}/.local/bin`,
  ].filter(Boolean).join(':');
}

function findClaude(extendedPath: string): string {
  try {
    return execFileSync('which', ['claude'], {
      env: { PATH: extendedPath },
      timeout: 3000,
    }).toString().trim();
  } catch {
    return '';
  }
}

// 最小化干净环境：避免继承失效的代理或 CLAUDE/ANTHROPIC 前缀变量
function buildMinimalEnv(extendedPath: string): NodeJS.ProcessEnv {
  const env: NodeJS.ProcessEnv = {};
  for (const key of ['HOME', 'USER', 'LOGNAME', 'TMPDIR', 'LANG', 'LC_CTYPE', 'LC_ALL']) {
    if (process.env[key]) env[key] = process.env[key];
  }
  env.PATH = extendedPath;
  env.NO_COLOR = '1';
  env.TERM = 'dumb';
  return env;
}

function buildPrompt(history: AiMessage[], userMessage: string): string {
  if (history.length === 0) return userMessage;
  const lines: string[] = [];
  for (const m of history) {
    lines.push(`${m.role === 'user' ? 'User' : 'Assistant'}: ${m.content}`);
  }
  lines.push(`User: ${userMessage}`);
  return lines.join('\n\n');
}

export function runClaude(
  history: AiMessage[],
  userMessage: string,
  sessionId?: string,
): Promise<AiResult> {
  return new Promise((resolve, reject) => {
    const extendedPath = buildExtendedPath();
    const claudePath = findClaude(extendedPath);
    if (!claudePath) {
      reject(new Error(`claude 命令未找到，搜索路径: ${extendedPath}`));
      return;
    }

    // 有 session 时用 --resume 续接（Claude Code 自己维护历史），否则带完整 history
    const prompt = sessionId ? userMessage : buildPrompt(history, userMessage);

    const args = [
      '-p', prompt,
      '--output-format', 'stream-json',
      '--verbose',
      '--dangerously-skip-permissions',
    ];
    if (config.aiModel) args.push('--model', config.aiModel);
    if (sessionId) args.push('--resume', sessionId);

    console.log(`[claude] spawn path=${claudePath} resume=${sessionId ?? 'none'} promptLen=${prompt.length}`);

    const env = buildMinimalEnv(extendedPath);
    const proc = spawn(claudePath, args, {
      cwd: config.projectPath,
      env,
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    proc.stdin.end();

    let lineBuf = '';
    let replyParts: string[] = [];
    let capturedSessionId: string | undefined;
    let sessionCaptured = false;
    let stderrBuf = '';

    function processLine(line: string) {
      const raw = line.trim();
      if (!raw) return;
      console.log('[claude stream]', raw.slice(0, 300));

      let event: any;
      try { event = JSON.parse(raw); } catch { return; }

      if (!sessionCaptured && event.session_id) {
        sessionCaptured = true;
        capturedSessionId = event.session_id;
        console.log(`[claude] session_id=${capturedSessionId}`);
      }

      switch (event.type) {
        case 'assistant': {
          const blocks: any[] = event.message?.content ?? [];
          for (const block of blocks) {
            if (block.type === 'text' && block.text) {
              replyParts.push(block.text);
            }
          }
          break;
        }
        case 'result':
          if (event.result) replyParts.push(event.result);
          if (event.total_cost_usd != null) {
            console.log(`[claude] cost=$${Number(event.total_cost_usd).toFixed(4)}`);
          }
          if (event.subtype === 'error' && event.error) {
            console.error('[claude] result error:', event.error);
          }
          break;
      }
    }

    proc.stdout.on('data', (chunk: Buffer) => {
      lineBuf += chunk.toString();
      const lines = lineBuf.split('\n');
      lineBuf = lines.pop() ?? '';
      for (const line of lines) processLine(line);
    });

    proc.stderr.on('data', (chunk: Buffer) => {
      const text = chunk.toString();
      stderrBuf += text;
      process.stderr.write(`[claude stderr] ${text}`);
    });

    proc.on('close', async (code) => {
      if (lineBuf.trim()) processLine(lineBuf);
      const exitCode = code ?? 0;
      console.log(`[claude] exited code=${exitCode} replyParts=${replyParts.length}`);
      if (exitCode !== 0) {
        reject(new Error(stderrBuf || `claude 退出码 ${exitCode}`));
        return;
      }
      const screenshotBase64 = (await automatorService.screenshot()) ?? undefined;
      resolve({
        reply: replyParts.join('').trim(),
        screenshotBase64,
        claudeSessionId: capturedSessionId,
      });
    });

    proc.on('error', (err) => {
      reject(new Error(`启动 claude 失败: ${err.message}`));
    });
  });
}
