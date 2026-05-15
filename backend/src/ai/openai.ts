import { spawn } from 'child_process';
import { config } from '../config';
import * as automatorService from '../automator';
import type { AiMessage, AiResult } from './index';

function buildPrompt(history: AiMessage[], userMessage: string): string {
  const lines: string[] = [];
  for (const m of history) {
    lines.push(`${m.role === 'user' ? 'User' : 'Assistant'}: ${m.content}`);
  }
  lines.push(`User: ${userMessage}`);
  return lines.join('\n\n');
}

// Uses the system-installed openai CLI: https://github.com/openai/openai-cli
// Command: openai chat --model <model> "<prompt>"
export function runOpenAI(history: AiMessage[], userMessage: string): Promise<AiResult> {
  return new Promise((resolve, reject) => {
    const prompt = buildPrompt(history, userMessage);
    const args = ['chat', '--model', config.aiModel, prompt];

    const proc = spawn('openai', args, { env: process.env });
    let stdout = '';
    let stderr = '';

    proc.stdout.on('data', (d: Buffer) => { stdout += d.toString(); });
    proc.stderr.on('data', (d: Buffer) => { stderr += d.toString(); });

    proc.on('close', async (code) => {
      if (code !== 0) {
        reject(new Error(stderr || `openai exited with code ${code}`));
        return;
      }
      const screenshotBase64 = (await automatorService.screenshot()) ?? undefined;
      resolve({ reply: stdout.trim(), screenshotBase64 });
    });

    proc.on('error', (err) => {
      reject(new Error(`Failed to spawn openai: ${err.message}`));
    });
  });
}
