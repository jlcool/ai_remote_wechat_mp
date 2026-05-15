// Shared tool definitions used by both Claude and OpenAI providers

export const TOOL_NAMES = {
  READ_FILE: 'read_file',
  WRITE_FILE: 'write_file',
  LIST_FILES: 'list_files',
  TAKE_SCREENSHOT: 'take_screenshot',
  CLICK_ELEMENT: 'click_element',
  NAVIGATE_TO: 'navigate_to',
  GIT_UNDO: 'git_undo',
} as const;

export const toolSchemas = [
  {
    name: TOOL_NAMES.READ_FILE,
    description: 'Read a file from the mini program project',
    input_schema: {
      type: 'object' as const,
      properties: { path: { type: 'string', description: 'Relative path from project root' } },
      required: ['path'],
    },
  },
  {
    name: TOOL_NAMES.WRITE_FILE,
    description: 'Write content to a file in the mini program project',
    input_schema: {
      type: 'object' as const,
      properties: {
        path: { type: 'string', description: 'Relative path from project root' },
        content: { type: 'string', description: 'File content to write' },
      },
      required: ['path', 'content'],
    },
  },
  {
    name: TOOL_NAMES.LIST_FILES,
    description: 'List files in a directory of the mini program project',
    input_schema: {
      type: 'object' as const,
      properties: { dir: { type: 'string', description: 'Relative directory path (use "." for root)' } },
      required: ['dir'],
    },
  },
  {
    name: TOOL_NAMES.TAKE_SCREENSHOT,
    description: 'Take a screenshot of the current mini program UI',
    input_schema: { type: 'object' as const, properties: {}, required: [] },
  },
  {
    name: TOOL_NAMES.CLICK_ELEMENT,
    description: 'Click at a position on the mini program screen (coordinates are 0-1 ratios)',
    input_schema: {
      type: 'object' as const,
      properties: {
        x: { type: 'number', description: 'Horizontal ratio 0-1 (left to right)' },
        y: { type: 'number', description: 'Vertical ratio 0-1 (top to bottom)' },
      },
      required: ['x', 'y'],
    },
  },
  {
    name: TOOL_NAMES.NAVIGATE_TO,
    description: 'Navigate to a page in the mini program',
    input_schema: {
      type: 'object' as const,
      properties: { pagePath: { type: 'string', description: 'Page path e.g. /pages/index/index' } },
      required: ['pagePath'],
    },
  },
  {
    name: TOOL_NAMES.GIT_UNDO,
    description: 'Undo the last git commit (reverts the last AI change)',
    input_schema: { type: 'object' as const, properties: {}, required: [] },
  },
];
