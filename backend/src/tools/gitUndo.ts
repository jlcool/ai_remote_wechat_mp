import simpleGit from 'simple-git';
import { config } from '../config';

export async function gitUndo(): Promise<string> {
  const git = simpleGit(config.projectPath);
  await git.reset(['--hard', 'HEAD~1']);
  const log = await git.log(['-1', '--oneline']);
  return `Reverted to: ${log.latest?.hash ?? 'unknown'} ${log.latest?.message ?? ''}`;
}
