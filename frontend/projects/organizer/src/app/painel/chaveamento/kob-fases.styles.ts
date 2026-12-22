/** Estilos que os cards e diálogos das fases do Rei/Rainha da Praia dividem. */

export const KOB_CARD_STYLES = `
  :host { display: block; min-width: 0; }
  .card { background: var(--nx-surface-0); border: 1px solid var(--nx-line); border-radius: var(--nx-r-4); min-width: 0; overflow: hidden; }
  .head { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 8px; padding: 16px 20px 12px; }
  .head-text { display: flex; flex-wrap: wrap; align-items: baseline; gap: 4px 10px; min-width: 0; }
  h2, h3 { margin: 0; font-family: var(--nx-font-display); font-weight: 700; font-size: 17px; line-height: 1.3; letter-spacing: -0.01em; color: var(--nx-text); }
  .sub { margin: 0; font-family: var(--nx-font-ui); font-size: 13px; line-height: 1.5; color: var(--nx-text-mute); }
  .meta { font-family: var(--nx-font-ui); font-size: 12.5px; color: var(--nx-text-mute); }
  .pill { display: inline-flex; align-items: center; gap: 6px; height: 24px; box-sizing: border-box; padding: 0 10px; border-radius: var(--nx-r-pill); border: 1px solid var(--nx-line-strong); background: var(--nx-surface-1); color: var(--nx-text-mute); font-family: var(--nx-font-mono); font-size: 11px; font-weight: 600; letter-spacing: 0.04em; white-space: nowrap; }
  .pill.win { color: var(--nx-win); border-color: color-mix(in srgb, var(--nx-win) 34%, transparent); background: color-mix(in srgb, var(--nx-win) 10%, transparent); }
  .pill.live { color: var(--nx-live); border-color: color-mix(in srgb, var(--nx-live) 38%, transparent); background: color-mix(in srgb, var(--nx-live) 10%, transparent); }
  .pill.warn { color: var(--nx-pending); border-color: color-mix(in srgb, var(--nx-pending) 38%, transparent); background: color-mix(in srgb, var(--nx-pending) 10%, transparent); }
  .pill.active { color: var(--nx-orange-500); border-color: color-mix(in srgb, var(--nx-orange-500) 40%, transparent); background: var(--nx-orange-tint); }
  .dot { flex: none; width: 7px; height: 7px; border-radius: 50%; background: var(--nx-live); animation: kob-pulse 1.6s infinite; }
  @keyframes kob-pulse { 50% { opacity: 0.35; } }
  @media (prefers-reduced-motion: reduce) { .dot { animation: none; } }
  .person { display: flex; align-items: center; gap: 12px; min-height: 60px; box-sizing: border-box; padding: 8px 20px; border-top: 1px solid var(--nx-line); font-family: var(--nx-font-ui); }
  .person-text { flex: 1; min-width: 0; }
  .person-name { display: block; overflow-wrap: anywhere; font-family: var(--nx-font-display); font-weight: 600; font-size: 14px; color: var(--nx-text); }
  .person-note { display: flex; align-items: center; gap: 5px; margin-top: 2px; font-size: 12.5px; line-height: 1.4; color: var(--nx-text-mute); }
  .person-note.win { color: var(--nx-win); }
  .person-stats { flex: none; text-align: right; }
  .person-stats strong { display: block; font-family: var(--nx-font-mono); font-weight: 600; font-size: 15px; color: var(--nx-text); font-variant-numeric: tabular-nums; }
  .person-stats span { font-size: 12px; color: var(--nx-text-mute); }
  ul, ol { margin: 0; padding: 0; list-style: none; }
  og-avatar, og-icon { flex: none; }
  @media (max-width: 560px) { .person { flex-wrap: wrap; } }
`;

export const KOB_BUTTON_STYLES = `
  .btn { display: inline-flex; align-items: center; justify-content: center; gap: 8px; min-height: 44px; box-sizing: border-box; padding: 0 18px; border-radius: var(--nx-r-2); border: 1px solid var(--nx-line-strong); background: var(--nx-surface-1); color: var(--nx-text); font-family: var(--nx-font-display); font-weight: 600; font-size: 14px; text-decoration: none; cursor: pointer; }
  .btn:hover { background: var(--nx-surface-2); }
  .btn.primary { border-color: transparent; background: var(--nx-orange-500); color: var(--nx-text-on-orange); }
  .btn.primary:hover { background: var(--nx-orange-400); }
  .btn[disabled], .btn[aria-disabled='true'] { opacity: 0.5; cursor: default; }
`;

export const KOB_DIALOG_STYLES = `
  :host { position: fixed; inset: 0; z-index: 60; box-sizing: border-box; display: flex; align-items: flex-start; justify-content: center; overflow-y: auto; padding: clamp(16px, 8vh, 90px) 16px 32px; background: rgba(7, 7, 8, 0.72); }
  .dialog { box-sizing: border-box; width: 100%; max-width: 560px; padding: 24px; border: 1px solid var(--nx-line-strong); border-radius: var(--nx-r-4); background: var(--nx-surface-0); color: var(--nx-text); font-family: var(--nx-font-ui); outline: none; }
  .top { display: flex; align-items: flex-start; justify-content: space-between; gap: 14px; }
  h2 { margin: 0; font-family: var(--nx-font-display); font-weight: 700; font-size: 20px; line-height: 1.3; letter-spacing: -0.01em; }
  h3 { margin: 0; font-family: var(--nx-font-display); font-weight: 600; font-size: 15px; line-height: 1.3; }
  p { margin: 0; font-size: 13px; line-height: 1.5; color: var(--nx-text-mute); }
  .close { flex: none; display: grid; place-items: center; width: 40px; height: 40px; border: 0; border-radius: var(--nx-r-2); background: var(--nx-surface-1); color: var(--nx-text-mute); cursor: pointer; }
  .error { display: flex; align-items: flex-start; gap: 8px; margin-top: 14px; padding: 10px 12px; border-radius: var(--nx-r-2); border: 1px solid color-mix(in srgb, var(--nx-live) 40%, transparent); color: var(--nx-text); }
  .error og-icon { color: var(--nx-live); }
  .foot { margin-top: 16px; padding-top: 16px; border-top: 1px solid var(--nx-line); }
  .actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 10px; margin-top: 14px; }
  ol, ul { margin: 0; padding: 0; list-style: none; }
  og-avatar, og-icon { flex: none; }
  @media (max-width: 560px) { .dialog { padding: 18px; } .actions .btn { flex: 1 1 auto; } }
`;
