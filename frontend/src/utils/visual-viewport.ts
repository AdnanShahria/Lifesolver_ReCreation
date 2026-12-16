/**
 * Syncs the browser VisualViewport dimensions into CSS custom properties on <html>
 * so bottom-docked mobile sheets and drawers lift smoothly above the on-screen
 * keyboard and re-dock flush to the bottom bezel when the keyboard dismisses.
 */
export function setupVisualViewportSync(): () => void {
  if (typeof window === "undefined") return () => {};

  const root = document.documentElement;
  let rafId = 0;
  let lastHeight = -1;
  let lastOffsetTop = -1;
  let lastKeyboardInset = -1;
  let focusTimer: number | undefined;
  let blurTimer: number | undefined;

  const commitViewportVars = () => {
    rafId = 0;
    const vv = window.visualViewport;
    const height = vv ? Math.round(vv.height) : window.innerHeight;
    const offsetTop = vv ? Math.max(0, Math.round(vv.offsetTop)) : 0;
    const keyboardInset = vv
      ? Math.max(0, Math.round(window.innerHeight - vv.height - vv.offsetTop))
      : 0;

    if (height !== lastHeight) {
      lastHeight = height;
      root.style.setProperty("--visual-viewport-height", `${height}px`);
    }
    if (offsetTop !== lastOffsetTop) {
      lastOffsetTop = offsetTop;
      root.style.setProperty("--visual-viewport-offset-top", `${offsetTop}px`);
    }
    if (keyboardInset !== lastKeyboardInset) {
      lastKeyboardInset = keyboardInset;
      root.style.setProperty("--keyboard-inset-height", `${keyboardInset}px`);
      root.dataset.keyboardOpen = keyboardInset > 100 ? "true" : "false";
    }
  };

  const scheduleViewportVars = () => {
    if (rafId) return;
    rafId = window.requestAnimationFrame(commitViewportVars);
  };

  const handleFocusIn = (event: FocusEvent) => {
    const target = event.target;
    if (
      !(
        target instanceof HTMLInputElement ||
        target instanceof HTMLTextAreaElement ||
        target instanceof HTMLSelectElement
      )
    ) {
      return;
    }
    const dialog = target.closest('[role="dialog"], [role="alertdialog"]');
    if (!dialog) return;

    window.clearTimeout(focusTimer);
    focusTimer = window.setTimeout(() => {
      commitViewportVars();
      const rect = target.getBoundingClientRect();
      const vvHeight = window.visualViewport?.height ?? window.innerHeight;
      if (rect.bottom > vvHeight - 12 || rect.top < 0) {
        target.scrollIntoView({ block: "nearest", behavior: "auto" });
      }
    }, 240);
  };

  const handleFocusOut = () => {
    window.clearTimeout(blurTimer);
    blurTimer = window.setTimeout(scheduleViewportVars, 120);
  };

  commitViewportVars();

  const vv = window.visualViewport;
  vv?.addEventListener("resize", scheduleViewportVars);
  vv?.addEventListener("scroll", scheduleViewportVars);
  window.addEventListener("resize", scheduleViewportVars);
  document.addEventListener("focusin", handleFocusIn);
  document.addEventListener("focusout", handleFocusOut);

  return () => {
    if (rafId) window.cancelAnimationFrame(rafId);
    window.clearTimeout(focusTimer);
    window.clearTimeout(blurTimer);
    vv?.removeEventListener("resize", scheduleViewportVars);
    vv?.removeEventListener("scroll", scheduleViewportVars);
    window.removeEventListener("resize", scheduleViewportVars);
    document.removeEventListener("focusin", handleFocusIn);
    document.removeEventListener("focusout", handleFocusOut);
  };
}
