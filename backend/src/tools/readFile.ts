import * as fs from 'fs';
import * as path from 'path';
import { config } from '../config';

export function readFile(filePath: string): string {
  const abs = path.resolve(config.projectPath, filePath);
  if (!abs.startsWith(path.resolve(config.projectPath))) {
    throw new Error('Path outside project directory');
  }
  return fs.readFileSync(abs, 'utf-8');
}
