import * as fs from 'fs';
import * as path from 'path';
import { config } from '../config';

export function writeFile(filePath: string, content: string): void {
  const abs = path.resolve(config.projectPath, filePath);
  if (!abs.startsWith(path.resolve(config.projectPath))) {
    throw new Error('Path outside project directory');
  }
  fs.mkdirSync(path.dirname(abs), { recursive: true });
  fs.writeFileSync(abs, content, 'utf-8');
}
