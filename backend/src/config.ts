import * as fs from 'fs';
import * as path from 'path';

export interface Config {
  apiKey: string;
  projectPath: string;
  automatorPort: number;
  connectDevtools: boolean;
  aiProvider: 'claude' | 'openai';
  aiModel: string;
  openaiApiKey: string;
}

const configPath = path.resolve(__dirname, '../config.json');

export function loadConfig(): Config {
  if (!fs.existsSync(configPath)) {
    throw new Error(`config.json not found at ${configPath}`);
  }
  return JSON.parse(fs.readFileSync(configPath, 'utf-8')) as Config;
}

export const config = loadConfig();
