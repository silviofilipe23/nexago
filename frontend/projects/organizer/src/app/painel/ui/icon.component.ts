import { ChangeDetectionStrategy, Component, input } from '@angular/core';

export type OgIconName =
  | 'home'
  | 'trophy'
  | 'users'
  | 'cash'
  | 'gear'
  | 'bell'
  | 'search'
  | 'chevron'
  | 'chevronUp'
  | 'chevronDown'
  | 'check'
  | 'edit'
  | 'download'
  | 'plus'
  | 'mail'
  | 'flag'
  | 'bracket'
  | 'whistle'
  | 'alert'
  | 'info'
  | 'clock'
  | 'grid'
  | 'calendar'
  | 'back'
  | 'close'
  | 'logout'
  | 'share'
  | 'team'
  | 'tv'
  | 'broadcast'
  | 'shirt'
  | 'flame'
  | 'phone'
  | 'whatsapp'
  | 'copy'
  | 'menu'
  | 'grip'
  | 'shuffle'
  | 'pin'
  | 'more'
  | 'pause'
  | 'play'
  | 'star'
  | 'video'
  | 'court'
  | 'mic'
  | 'instagram'
  | 'link'
  | 'smartphone'
  | 'image'
  | 'trash'
  | 'eye'
  | 'arrowRight'
  | 'receipt'
  | 'review'
  | 'megaphone'
  | 'sidebarCollapse'
  | 'sidebarExpand'
  | 'store'
  | 'trendingUp'
  | 'help'
  | 'crown';

/** Ícones de contorno do design system NexaGO — mesmo traçado do protótipo (stroke 24, 1.8–2.2px). */
@Component({
  selector: 'og-icon',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <svg
      [attr.width]="size()"
      [attr.height]="size()"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      [attr.stroke-width]="strokeWidth()"
      stroke-linecap="round"
      stroke-linejoin="round"
      aria-hidden="true"
    >
      @switch (name()) {
        @case ('home') {
          <path d="M3 10.5 12 3l9 7.5" /><path d="M5 9.5V21h14V9.5" /><path d="M9 21v-6h6v6" />
        }
        @case ('trophy') {
          <path d="M8 21h8M12 17v4" /><path d="M7 4h10v6a5 5 0 0 1-10 0V4z" /><path d="M7 6H4a3 3 0 0 0 3 4M17 6h3a3 3 0 0 1-3 4" />
        }
        @case ('users') {
          <circle cx="9" cy="8" r="3.5" /><path d="M3 20c0-3.3 2.7-6 6-6s6 2.7 6 6" /><path d="M16 5a3.5 3.5 0 0 1 0 6.8M21 20c0-2.6-1.6-4.8-4-5.6" />
        }
        @case ('cash') {
          <rect x="2.5" y="6" width="19" height="12" rx="2" /><circle cx="12" cy="12" r="2.6" /><path d="M6 6v0M18 18v0" />
        }
        @case ('gear') {
          <circle cx="12" cy="12" r="3" /><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M18.7 5.3l-2.1 2.1M7.4 16.6l-2.1 2.1" />
        }
        @case ('bell') {
          <path d="M6 9a6 6 0 0 1 12 0c0 5 2 6 2 6H4s2-1 2-6" /><path d="M10 20a2.2 2.2 0 0 0 4 0" />
        }
        @case ('store') {
          <path d="M4 10.5V20h16v-9.5" /><path d="M3 4h18l-1.2 4.4a2.4 2.4 0 0 1-4.6.1 2.4 2.4 0 0 1-4.4 0 2.4 2.4 0 0 1-4.4 0 2.4 2.4 0 0 1-4.6-.1L3 4z" /><path d="M10 20v-5h4v5" />
        }
        @case ('trendingUp') {
          <path d="m3 17 6.5-6.5 4 4L21 7" /><path d="M15 7h6v6" />
        }
        @case ('search') {
          <circle cx="11" cy="11" r="7" /><path d="m20 20-3.5-3.5" />
        }
        @case ('sidebarCollapse') {
          <rect x="3" y="4" width="18" height="16" rx="2.5" /><path d="M9 4v16" /><path d="m16 9.5-2.5 2.5 2.5 2.5" />
        }
        @case ('sidebarExpand') {
          <rect x="3" y="4" width="18" height="16" rx="2.5" /><path d="M9 4v16" /><path d="m13.5 9.5 2.5 2.5-2.5 2.5" />
        }
        @case ('chevron') {
          <path d="m9 6 6 6-6 6" />
        }
        @case ('chevronUp') {
          <path d="m6 15 6-6 6 6" />
        }
        @case ('chevronDown') {
          <path d="m6 9 6 6 6-6" />
        }
        @case ('check') {
          <path d="m4.5 12.5 5 5 10-11" />
        }
        @case ('edit') {
          <path d="M4 20h4L20 8l-4-4L4 16v4z" /><path d="m13.5 6.5 4 4" />
        }
        @case ('download') {
          <path d="M12 4v11M7.5 11 12 15.5 16.5 11" /><path d="M4 19h16" />
        }
        @case ('plus') {
          <path d="M12 5v14M5 12h14" />
        }
        @case ('mail') {
          <rect x="2" y="4" width="20" height="16" rx="2" /><path d="m22 7-8.97 5.7a1.94 1.94 0 0 1-2.06 0L2 7" />
        }
        @case ('flag') {
          <path d="M5 21V4" /><path d="M5 4h13l-2.5 4L18 12H5" />
        }
        @case ('bracket') {
          <path d="M4 5h4v4H4zM4 15h4v4H4zM16 10h4v4h-4z" /><path d="M8 7h3a2 2 0 0 1 2 2v0M8 17h3a2 2 0 0 0 2-2v0M13 12h3" />
        }
        @case ('whistle') {
          <circle cx="8" cy="15" r="5" /><path d="M13 12h5a3 3 0 0 0 3-3V7l-3 2h-5" /><path d="M8 12v0" />
        }
        @case ('alert') {
          <circle cx="12" cy="12" r="10" /><path d="M12 8v4M12 16h.01" />
        }
        @case ('help') {
          <circle cx="12" cy="12" r="10" /><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01" />
        }
        @case ('info') {
          <circle cx="12" cy="12" r="10" /><path d="M12 16v-4.5M12 8h.01" />
        }
        @case ('clock') {
          <circle cx="12" cy="12" r="9" /><path d="M12 7v5l3.5 2" />
        }
        @case ('grid') {
          <rect x="3" y="3" width="8" height="8" rx="1.5" /><rect x="13" y="3" width="8" height="8" rx="1.5" /><rect x="3" y="13" width="8" height="8" rx="1.5" /><rect x="13" y="13" width="8" height="8" rx="1.5" />
        }
        @case ('calendar') {
          <rect x="3" y="5" width="18" height="16" rx="2" /><path d="M3 10h18M8 3v4M16 3v4" />
        }
        @case ('back') {
          <path d="m15 6-6 6 6 6" />
        }
        @case ('close') {
          <path d="M6 6l12 12M18 6 6 18" />
        }
        @case ('logout') {
          <path d="M9 4H6a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h3" /><path d="m16 17 5-5-5-5M21 12H9" />
        }
        @case ('team') {
          <circle cx="12" cy="7.5" r="3.5" /><path d="M5 21c0-3.9 3.1-7 7-7s7 3.1 7 7" />
        }
        @case ('tv') {
          <rect x="2.5" y="4.5" width="19" height="13" rx="2" /><path d="M8.5 21h7" />
        }
        @case ('broadcast') {
          <circle cx="12" cy="12" r="2" /><path d="M16.24 7.76a6 6 0 0 1 0 8.49M7.76 16.24a6 6 0 0 1 0-8.49M19.07 4.93a10 10 0 0 1 0 14.14M4.93 19.07a10 10 0 0 1 0-14.14" />
        }
        @case ('shirt') {
          <path d="M9 3.5 12 6l3-2.5 4.5 2.2-1.5 4.3 2 .8V20a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1v-9.2l2-.8L4.5 5.7 9 3.5z" />
        }
        @case ('flame') {
          <path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z" />
        }
        @case ('phone') {
          <path d="M6.5 3h3l1.5 4-2 1.4a13 13 0 0 0 6.6 6.6L17 13l4 1.5v3a2.5 2.5 0 0 1-2.7 2.5C10.4 19.5 4.5 13.6 4 5.7A2.5 2.5 0 0 1 6.5 3z" />
        }
        @case ('whatsapp') {
          <path d="M3.5 20.5 5 16.4A8.2 8.2 0 1 1 8 19.3l-4.5 1.2z" /><path d="M9 9.2c.3 1 .8 2 1.6 2.8.8.8 1.7 1.3 2.7 1.6" />
        }
        @case ('copy') {
          <rect x="9" y="9" width="11" height="11" rx="2" /><path d="M15 6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2" />
        }
        @case ('menu') {
          <path d="M4 7h16M4 12h16M4 17h16" />
        }
        @case ('pin') {
          <path d="M20 10c0 6-8 12-8 12s-8-6-8-12a8 8 0 0 1 16 0z" /><circle cx="12" cy="10" r="3" />
        }
        @case ('pause') {
          <path d="M8 5v14M16 5v14" />
        }
        @case ('play') {
          <path d="M7 4.5v15l12-7.5z" />
        }
        @case ('megaphone') {
          <path d="M3 11v2a1 1 0 0 0 1 1h3l6 4V6L7 10H4a1 1 0 0 0-1 1z" />
          <path d="M16.5 8.5a5 5 0 0 1 0 7M7 14l1.5 5.5h2.5L10 15.6" />
        }
        @case ('review') {
          <path d="M4.5 5.5h15v10.5H10l-5.5 4z" />
          <path d="M8.5 9.5h7M8.5 12.5h4.5" />
        }
        @case ('star') {
          <path d="M12 3.5l2.6 5.3 5.9.9-4.25 4.15 1 5.85L12 16.95 6.75 19.7l1-5.85L3.5 9.7l5.9-.9z" />
        }
        @case ('more') {
          <circle cx="5" cy="12" r="1.6" fill="currentColor" stroke="none" />
          <circle cx="12" cy="12" r="1.6" fill="currentColor" stroke="none" />
          <circle cx="19" cy="12" r="1.6" fill="currentColor" stroke="none" />
        }
        @case ('grip') {
          <circle cx="9" cy="6" r="1.2" fill="currentColor" stroke="none" />
          <circle cx="15" cy="6" r="1.2" fill="currentColor" stroke="none" />
          <circle cx="9" cy="12" r="1.2" fill="currentColor" stroke="none" />
          <circle cx="15" cy="12" r="1.2" fill="currentColor" stroke="none" />
          <circle cx="9" cy="18" r="1.2" fill="currentColor" stroke="none" />
          <circle cx="15" cy="18" r="1.2" fill="currentColor" stroke="none" />
        }
        @case ('shuffle') {
          <path d="M2 18h1.4c1.3 0 2.5-.6 3.3-1.7l6.1-8.6c.7-1.1 2-1.7 3.3-1.7H22" />
          <path d="m18 2 4 4-4 4" />
          <path d="M2 6h1.9c1.5 0 2.9.9 3.6 2.2" />
          <path d="M22 18h-5.9c-1.3 0-2.6-.7-3.3-1.8l-.5-.8" />
          <path d="m18 14 4 4-4 4" />
        }
        @case ('video') {
          <rect x="2.5" y="6" width="14" height="12" rx="2" /><path d="m16.5 10 5-3v10l-5-3" />
        }
        @case ('image') {
          <rect x="3" y="4" width="18" height="16" rx="2" /><circle cx="9" cy="10" r="2" /><path d="m21 16-5-5-9 9" />
        }
        @case ('eye') {
          <path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z" /><circle cx="12" cy="12" r="3" />
        }
        @case ('arrowRight') {
          <path d="M5 12h14M13 6l6 6-6 6" />
        }
        @case ('receipt') {
          <path d="M6 3h12v18l-3-2-3 2-3-2-3 2V3z" /><path d="M9 8h6M9 12h6M9 16h3" />
        }
        @case ('trash') {
          <path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3" />
        }
        @case ('court') {
          <rect x="3" y="5" width="18" height="14" rx="1.5" /><path d="M12 5v14M3 12h18" />
        }
        @case ('mic') {
          <rect x="9" y="3" width="6" height="11" rx="3" /><path d="M5 11a7 7 0 0 0 14 0M12 18v3" />
        }
        @case ('share') {
          <circle cx="18" cy="5" r="2.7" /><circle cx="6" cy="12" r="2.7" /><circle cx="18" cy="19" r="2.7" />
          <path d="m8.4 10.7 7.2-4.1M8.4 13.3l7.2 4.1" />
        }
        @case ('instagram') {
          <rect x="3" y="3" width="18" height="18" rx="5" /><circle cx="12" cy="12" r="4" /><circle cx="17.3" cy="6.7" r=".6" fill="currentColor" />
        }
        @case ('link') {
          <path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1" /><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1" />
        }
        @case ('crown') {
          <path d="M4 18 2.8 7.5 8 11.5 12 5l4 6.5 5.2-4L20 18z" /><path d="M4.5 21h15" />
        }
        @case ('smartphone') {
          <rect x="6" y="2.5" width="12" height="19" rx="2.5" /><path d="M10.5 18h3" />
        }
      }
    </svg>
  `,
})
export class OgIconComponent {
  readonly name = input.required<OgIconName>();
  readonly size = input(18);
  readonly strokeWidth = input(1.8);
}
