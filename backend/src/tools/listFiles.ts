import * as fs from 'fs';
import * as path from 'path';
import { config } from '../config';

export function listFiles(dir: string): string[] {
  const abs = path.resolve(config.projectPath, dir);
  if (!abs.startsWith(path.resolve(config.projectPath))) {
    throw new Error('Path outside project directory');
  }
  if (!fs.existsSync(abs)) return [];
  return fs.readdirSync(abs).map((f) => path.join(dir, f));
}
