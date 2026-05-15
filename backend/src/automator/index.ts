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
        const rect = await getElRect(el);
        if (!rect) continue;
        totalFound++;
        if (containsPt(rect, targetX, targetY)) {
          const area = rect.w * rect.h;
          console.log(`[automator] click hit sel="${sel}" rect=(${rect.left.toFixed(0)},${rect.top.toFixed(0)},${rect.w.toFixed(0)}x${rect.h.toFixed(0)}) area=${area.toFixed(0)}`);
          if (area < bestArea) { bestArea = area; bestEl = el; }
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

// 获取元素矩形，返回 null 表示失败
async function getElRect(el: any): Promise<{ left: number; top: number; w: number; h: number } | null> {
  try {
    const off = await el.offset();
    const left = parseFloat(off.left ?? 0);
    const top = parseFloat(off.top ?? 0);
    let w = parseFloat(off.width);
    let h = parseFloat(off.height);
    if (isNaN(w) || isNaN(h)) {
      const s = await el.size();
      w = parseFloat(s.width);
      h = parseFloat(s.height);
    }
    if (w <= 0 || h <= 0) return null;
    return { left, top, w, h };
  } catch (_) {
    return null;
  }
}

function containsPt(rect: { left: number; top: number; w: number; h: number }, x: number, y: number) {
  return x >= rect.left && x <= rect.left + rect.w && y >= rect.top && y <= rect.top + rect.h;
}

export async function swipe(
  x1Ratio: number, y1Ratio: number,
  x2Ratio: number, y2Ratio: number,
): Promise<boolean> {
  console.log(`[automator] swipe enter (${x1Ratio.toFixed(3)},${y1Ratio.toFixed(3)}) -> (${x2Ratio.toFixed(3)},${y2Ratio.toFixed(3)})`);
  if (!mp) {
    console.warn('[automator] swipe skipped: not connected');
    return false;
  }
  try {
    const page = await mp.currentPage();
    if (!page) return false;

    const size = await page.size();
    const pw = parseFloat(size.width) || 375;
    const ph = parseFloat(size.height) || 667;
    const x1 = x1Ratio * pw, y1 = y1Ratio * ph;
    const dx = (x2Ratio - x1Ratio) * pw;
    const dy = (y2Ratio - y1Ratio) * ph;
    console.log(`[automator] swipe startPx=(${x1.toFixed(0)},${y1.toFixed(0)}) delta=(${dx.toFixed(0)},${dy.toFixed(0)})`);

    // ── 1. scroll-view：用 scrollTo ───────────────────────────────────
    const scrollViews = await page.$$('scroll-view');
    for (const el of scrollViews) {
      const rect = await getElRect(el);
      if (!rect || !containsPt(rect, x1, y1)) continue;

      const curTop  = parseFloat(await el.property('scrollTop'))  || 0;
      const curLeft = parseFloat(await el.property('scrollLeft')) || 0;
      const newTop  = Math.max(0, curTop  - dy);
      const newLeft = Math.max(0, curLeft - dx);
      console.log(`[automator] swipe scroll-view scrollTo(${newLeft.toFixed(0)},${newTop.toFixed(0)}) ` +
                  `from (${curLeft.toFixed(0)},${curTop.toFixed(0)})`);
      await el.scrollTo(newLeft, newTop);
      console.log('[automator] swipe done (scroll-view)');
      return true;
    }

    // ── 2. overflow: scroll/auto 的 view：用 touch 事件 ──────────────
    const SCROLL_STYLES = new Set(['scroll', 'auto']);
    const views = await page.$$('view');
    let overflowEl: any = null;
    let overflowArea = Infinity;

    for (const el of views) {
      const rect = await getElRect(el);
      if (!rect || !containsPt(rect, x1, y1)) continue;

      try {
        const overflowY = await el.style('overflow-y');
        const overflow  = await el.style('overflow');
        const scrollable = SCROLL_STYLES.has(overflowY) || SCROLL_STYLES.has(overflow);
        console.log(`[automator] swipe view overflow-y="${overflowY}" overflow="${overflow}" area=${(rect.w*rect.h).toFixed(0)}`);
        if (scrollable) {
          const area = rect.w * rect.h;
          if (area < overflowArea) { overflowArea = area; overflowEl = el; }
        }
      } catch (_) {}
    }

    if (!overflowEl) {
      console.warn(`[automator] swipe no scrollable element at (${x1.toFixed(0)},${y1.toFixed(0)})`);
      return false;
    }

    console.log(`[automator] swipe overflow el area=${overflowArea.toFixed(0)} → touch events`);
    const x2 = x1 - dx, y2 = y1 - dy; // 目标坐标（与 delta 方向相反）
    const t1 = { identifier: 0, pageX: x1, pageY: y1, clientX: x1, clientY: y1 };
    await overflowEl.touchstart({ touches: [t1], changeTouches: [t1] });

    const STEPS = 8;
    for (let i = 1; i <= STEPS; i++) {
      const r = i / STEPS;
      const mx = x1 + (x2 - x1) * r, my = y1 + (y2 - y1) * r;
      const tm = { identifier: 0, pageX: mx, pageY: my, clientX: mx, clientY: my };
      await overflowEl.touchmove({ touches: [tm], changeTouches: [tm] });
    }
    const t2 = { identifier: 0, pageX: x2, pageY: y2, clientX: x2, clientY: y2 };
    await overflowEl.touchend({ touches: [], changeTouches: [t2] });
    console.log('[automator] swipe done (overflow touch)');
    return true;
  } catch (err) {
    console.error('[automator] swipe error:', (err as Error).message);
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
