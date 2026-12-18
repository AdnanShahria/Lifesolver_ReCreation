export type ThemeMode = 'light' | 'dark';

/**
 * Exact route-to-surface hex colors matching every vertical's top chrome and outer backdrop.
 * Keeps browser titlebar, PWA Window Controls Overlay, and mobile status bar seamlessly unified.
 */
export function resolveRouteSurfaceColor(pathname: string, theme: ThemeMode): string {
  const path = pathname.toLowerCase();
  const isDark = theme === 'dark';

  if (path.startsWith('/planner')) {
    return isDark ? '#171717' : '#f7f7f7';
  }
  if (path.startsWith('/mind')) {
    return isDark ? '#07090f' : '#f1f5f9';
  }
  if (path.startsWith('/finance')) {
    return isDark ? '#06070c' : '#e9eef5';
  }
  if (path.startsWith('/dashboard')) {
    return isDark ? '#08080a' : '#f4f7fb';
  }
  if (path.startsWith('/settings')) {
    return isDark ? '#171717' : '#f7f7f7';
  }
  if (path.startsWith('/admin') || path.startsWith('/sysadmin')) {
    return isDark ? '#121212' : '#ffffff';
  }
  if (path.startsWith('/auth') || path.startsWith('/login') || path.startsWith('/register')) {
    return isDark ? '#090b10' : '#fbfbfd';
  }

  return isDark ? '#121212' : '#ffffff';
}

export function applyDocumentChromeColors(pathname: string, theme: ThemeMode): string {
  if (typeof document === 'undefined') {
    return resolveRouteSurfaceColor(pathname, theme);
  }

  const surfaceColor = resolveRouteSurfaceColor(pathname, theme);
  const root = document.documentElement;

  if (theme === 'dark') {
    root.classList.remove('light');
    root.classList.add('dark');
    root.style.colorScheme = 'dark';
  } else {
    root.classList.remove('dark');
    root.classList.add('light');
    root.style.colorScheme = 'light';
  }

  root.style.setProperty('--ls-statusbar-bg', surfaceColor);
  root.style.backgroundColor = surfaceColor;
  if (document.body) {
    document.body.style.backgroundColor = surfaceColor;
  }

  let themeMeta = document.querySelector('meta[name="theme-color"]');
  if (!themeMeta) {
    themeMeta = document.createElement('meta');
    themeMeta.setAttribute('name', 'theme-color');
    document.head.appendChild(themeMeta);
  }
  themeMeta.setAttribute('content', surfaceColor);

  let appleStatusMeta = document.querySelector('meta[name="apple-mobile-web-app-status-bar-style"]');
  if (!appleStatusMeta) {
    appleStatusMeta = document.createElement('meta');
    appleStatusMeta.setAttribute('name', 'apple-mobile-web-app-status-bar-style');
    document.head.appendChild(appleStatusMeta);
  }
  appleStatusMeta.setAttribute('content', theme === 'dark' ? 'black-translucent' : 'default');

  return surfaceColor;
}
