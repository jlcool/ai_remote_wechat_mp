import * as fs from 'fs';
import * as path from 'path';
import { randomUUID } from 'crypto';

const DATA_DIR = path.resolve(__dirname, '../../data/conversations');

export interface Turn {
  turnId: string;
  userMessage: string;
  aiReply: string;
  screenshotBase64?: string;
  commitSha?: string;
  createdAt: string;
}

export interface Conversation {
  id: string;
  title: string;
  turns: Turn[];
  updatedAt: string;
  claudeSessionId?: string;
}

function filePath(id: string): string {
  return path.join(DATA_DIR, `${id}.json`);
}

function ensureDir(): void {
  fs.mkdirSync(DATA_DIR, { recursive: true });
}

export function createConversation(): Conversation {
  ensureDir();
  const conv: Conversation = {
    id: randomUUID(),
    title: '新对话',
    turns: [],
    updatedAt: new Date().toISOString(),
  };
  fs.writeFileSync(filePath(conv.id), JSON.stringify(conv, null, 2), 'utf-8');
  return conv;
}

export function getConversation(id: string): Conversation | null {
  const fp = filePath(id);
  if (!fs.existsSync(fp)) return null;
  return JSON.parse(fs.readFileSync(fp, 'utf-8')) as Conversation;
}

export function saveConversation(conv: Conversation): void {
  ensureDir();
  conv.updatedAt = new Date().toISOString();
  fs.writeFileSync(filePath(conv.id), JSON.stringify(conv, null, 2), 'utf-8');
}

export function listConversations(): Pick<Conversation, 'id' | 'title' | 'updatedAt'>[] {
  ensureDir();
  return fs
    .readdirSync(DATA_DIR)
    .filter((f) => f.endsWith('.json'))
    .map((f) => {
      const conv = JSON.parse(fs.readFileSync(path.join(DATA_DIR, f), 'utf-8')) as Conversation;
      return { id: conv.id, title: conv.title, updatedAt: conv.updatedAt };
    })
    .sort((a, b) => (a.updatedAt > b.updatedAt ? -1 : 1));
}

export function appendTurn(conversationId: string, turn: Omit<Turn, 'turnId' | 'createdAt'>): Turn {
  const conv = getConversation(conversationId);
  if (!conv) throw new Error(`Conversation ${conversationId} not found`);
  const newTurn: Turn = { ...turn, turnId: randomUUID(), createdAt: new Date().toISOString() };
  // Use first user message as title if still default
  if (conv.title === '新对话' && conv.turns.length === 0) {
    conv.title = turn.userMessage.slice(0, 30);
  }
  conv.turns.push(newTurn);
  saveConversation(conv);
  return newTurn;
}

export function setClaudeSessionId(conversationId: string, sessionId: string): void {
  const conv = getConversation(conversationId);
  if (!conv) return;
  conv.claudeSessionId = sessionId;
  saveConversation(conv);
}

export function truncateAfterTurn(conversationId: string, targetTurnId: string): void {
  const conv = getConversation(conversationId);
  if (!conv) throw new Error(`Conversation ${conversationId} not found`);
  const idx = conv.turns.findIndex((t) => t.turnId === targetTurnId);
  if (idx === -1) throw new Error(`Turn ${targetTurnId} not found`);
  conv.turns = conv.turns.slice(0, idx + 1);
  saveConversation(conv);
}

export function getTurnSummaries(conversationId: string): Pick<Turn, 'turnId' | 'userMessage' | 'createdAt' | 'commitSha'>[] {
  const conv = getConversation(conversationId);
  if (!conv) return [];
  return conv.turns.map(({ turnId, userMessage, createdAt, commitSha }) => ({
    turnId,
    userMessage,
    createdAt,
    commitSha,
  }));
}
