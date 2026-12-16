/**
 * Syncs the browser VisualViewport dimensions into CSS custom properties on <html>
 * so bottom-docked mobile sheets and drawers lift smoothly above the on-screen
 * keyboard and re-dock flush to the bottom bezel when the keyboard dismisses.
 */
export function setupVisualViewportSync(): () => void {
  if (typeof window === "undefined") return () => {};

  const root = document.documentElement;

  const updateViewportVars = () => {
    const vv = window.visualViewport;
    if (!vv) {
      root.style.setProperty("--visual-viewport-height", `${window.innerHeight}px`);
      root.style.setProperty("--visual-viewport-offset-top", "0px");
      root.style.setProperty("--keyboard-inset-height", "0px");
      root.dataset.keyboardOpen = "false";
      return;
    }

    const height = Math.round(vv.height);
    const offsetTop = Math.max(0, Math.round(vv.offsetTop));
    const keyboardInset = Math.max(0, Math.round(window.innerHeight - vv.height - vv.offsetTop));

    root.style.setProperty("--visual-viewport-height", `${height}px`);
    root.style.setProperty("--visual-viewport-offset-top", `${offsetTop}px`);
    root.style.setProperty("--keyboard-inset-height", `${keyboardInset}px`);
    root.dataset.keyboardOpen = keyboardInset > 100 ? "true" : "false";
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

    window.setTimeout(() => {
      updateViewportVars();
      target.scrollIntoView({ block: "nearest", behavior: "smooth" });
    }, 140);
  };

  const handleFocusOut = () => {
    window.setTimeout(updateViewportVars, 120);
  };

  updateViewportVars();

  const vv = window.visualViewport;
  vv?.addEventListener("resize", updateViewportVars);
  vv?.addEventListener("scroll", updateViewportVars);
  window.addEventListener("resize", updateViewportVars);
  document.addEventListener("focusin", handleFocusIn);
  document.addEventListener("focusout", handleFocusOut);

  return () => {
    vv?.removeEventListener("resize", updateViewportVars);
    vv?.removeEventListener("scroll", updateViewportVars);
    window.removeEventListener("resize", updateViewportVars);
    document.removeEventListener("focusin", handleFocusIn);
    document.removeEventListener("focusout", handleFocusOut);
  };
}
