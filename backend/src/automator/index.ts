import automator from 'miniprogram-automator';
import { config } from '../config';

type MiniProgram = Awaited<ReturnType<typeof automator.connect>>;

let mp: MiniProgram | null = null;

export async function connect(): Promise<void> {
  if (!config.connectDevtools) return;
  try {
    mp = await automator.connect({ wsEndpoint: `ws://localhost:${config.automatorPort}` });
    console.log(`[automator] connected on port ${config.automatorPort}`);
  } catch (err) {
    console.warn('[automator] failed to connect, screenshot/click unavailable:', (err as Error).message);
  }
}

export async function screenshot(): Promise<string | null> {
  if (!mp) return null;
  try {
    // screenshot() is on MiniProgram, returns base64 string or void
    const result = await mp.screenshot();
    return typeof result === 'string' ? result : null;
  } catch (err) {
    console.error('[automator] screenshot error:', (err as Error).message);
    return null;
  }
}

const CLICK_SELECTORS = ['button', 'navigator', 'input', 'switch', 'picker', 'view', 'image', 'scroll-view'];

export async function click(xRatio: number, yRatio: number): Promise<boolean> {
  console.log(`[automator] click enter xRatio=${xRatio} yRatio=${yRatio} connected=${mp !== null}`);
  if (!mp) {
    console.warn('[automator] click skipped: not connected');
    return false;
  }
  try {
    const page = await mp.currentPage();
    if (!page) {
      console.warn('[automator] click skipped: no current page');
      return false;
    }
    console.log(`[automator] click page=${page.path}`);

    const size = await page.size();
    const pw = parseFloat(size.width) || 375;
    const ph = parseFloat(size.height) || 667;
    const targetX = xRatio * pw;
    const targetY = yRatio * ph;
    console.log(`[automator] click pageSize=${pw}x${ph} target=(${targetX.toFixed(1)}, ${targetY.toFixed(1)})`);

    let bestEl: any = null;
    let bestArea = Infinity;
    let totalFound = 0;

    for (const sel of CLICK_SELECTORS) {
      const elements = await page.$$(sel);
      console.log(`[automator] click selector="${sel}" elements=${elements.length}`);
      for (const el of elements) {
        try {
          // offset() returns {left, top, width?, height?} from Element.getOffset
          const off = await el.offset();
          const left = parseFloat(off.left ?? 0);
          const top = parseFloat(off.top ?? 0);
          let elW = parseFloat(off.width);
          let elH = parseFloat(off.height);
          if (isNaN(elW) || isNaN(elH)) {
            const s = await el.size();
            elW = parseFloat(s.width);
            elH = parseFloat(s.height);
          }
          if (elW <= 0 || elH <= 0) continue;
          totalFound++;
          const hit = targetX >= left && targetX <= left + elW && targetY >= top && targetY <= top + elH;
          if (hit) {
            const area = elW * elH;
            console.log(`[automator] click hit sel="${sel}" rect=(${left.toFixed(0)},${top.toFixed(0)},${elW.toFixed(0)}x${elH.toFixed(0)}) area=${area.toFixed(0)}`);
            if (area < bestArea) {
              bestArea = area;
              bestEl = el;
            }
          }
        } catch (e) {
          console.warn(`[automator] click offset error sel="${sel}":`, (e as Error).message);
        }
      }
    }

    console.log(`[automator] click totalElements=${totalFound} bestEl=${bestEl !== null} bestArea=${isFinite(bestArea) ? bestArea.toFixed(0) : 'none'}`);

    if (!bestEl) {
      console.warn(`[automator] click no element at (${targetX.toFixed(0)}, ${targetY.toFixed(0)})`);
      return false;
    }

    console.log(`[automator] click tapping bestEl tagName=${bestEl.tagName}`);
    await bestEl.tap();
    console.log('[automator] click tap done');
    return true;
  } catch (err) {
    console.error('[automator] click error:', (err as Error).message);
    return false;
  }
}

export async function navigateTo(pagePath: string): Promise<boolean> {
  if (!mp) return false;
  try {
    await mp.navigateTo(pagePath);
    return true;
  } catch (err) {
    console.error('[automator] navigate error:', (err as Error).message);
    return false;
  }
}
