import { config } from '../config';
import { runClaude } from './claude';
import { runOpenAI } from './openai';

export interface AiMessage {
  role: 'user' | 'assistant';
  content: string;
}

export interface AiResult {
  reply: string;
  screenshotBase64?: string;
  claudeSessionId?: string;
}

export async function runAI(
  history: AiMessage[],
  userMessage: string,
  sessionId?: string,
): Promise<AiResult> {
  if (config.aiProvider === 'openai') {
    return runOpenAI(history, userMessage);
  }
  return runClaude(history, userMessage, sessionId);
}
