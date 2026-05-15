import { readFile } from '../tools/readFile';
import { writeFile } from '../tools/writeFile';
import { listFiles } from '../tools/listFiles';
import { gitUndo } from '../tools/gitUndo';
import * as automatorService from '../automator';
import { TOOL_NAMES } from './toolDefinitions';

export interface ToolCall {
  name: string;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  input: Record<string, any>;
}

export interface ToolResult {
  content: string;
  screenshotBase64?: string;
}

export async function executeTool(call: ToolCall): Promise<ToolResult> {
  switch (call.name) {
    case TOOL_NAMES.READ_FILE: {
      const content = readFile(call.input.path as string);
      return { content };
    }
    case TOOL_NAMES.WRITE_FILE: {
      writeFile(call.input.path as string, call.input.content as string);
      return { content: `Written: ${call.input.path}` };
    }
    case TOOL_NAMES.LIST_FILES: {
      const files = listFiles(call.input.dir as string);
      return { content: files.join('\n') };
    }
    case TOOL_NAMES.TAKE_SCREENSHOT: {
      const b64 = await automatorService.screenshot();
      if (!b64) return { content: 'Screenshot failed (automator not connected)' };
      return { content: 'Screenshot taken', screenshotBase64: b64 };
    }
    case TOOL_NAMES.CLICK_ELEMENT: {
      const ok = await automatorService.click(call.input.x as number, call.input.y as number);
      return { content: ok ? 'Click sent' : 'Click failed (automator not connected)' };
    }
    case TOOL_NAMES.NAVIGATE_TO: {
      const ok = await automatorService.navigateTo(call.input.pagePath as string);
      return { content: ok ? `Navigated to ${call.input.pagePath}` : 'Navigation failed' };
    }
    case TOOL_NAMES.GIT_UNDO: {
      const msg = await gitUndo();
      return { content: msg };
    }
    default:
      return { content: `Unknown tool: ${call.name}` };
  }
}
