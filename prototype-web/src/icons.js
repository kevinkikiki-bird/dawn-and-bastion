const SVG_PATHS = {
  // Buildings & Ultimate Skill
  farm: `
    <circle cx="12" cy="12" r="8.5" fill="rgba(250,204,21,0.16)" stroke="#eab308" stroke-width="1.3"/>
    <path d="M12 19V7M12 15c-2.8 0-4.5-1.8-4.5-4.2 2.5 0 4.2 1.5 4.5 4.2zm0-3.2c2.8 0 4.5-1.8 4.5-4.2-2.5 0-4.2 1.5-4.5 4.2zM12 9.2C9.8 8.8 8.5 7.2 8.5 5c2.2.3 3.3 1.8 3.5 4.2zm0 0c2.2-.4 3.5-2 3.5-4.2-2.2.3-3.3 1.8-3.5 4.2z" fill="#facc15" stroke="#fde047" stroke-width="1.1" stroke-linecap="round" stroke-linejoin="round"/>
  `,
  arrow: `
    <path d="M5 19L18.5 5.5M18.5 5.5H13m5.5 0V11" stroke="#38bdf8" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M6.5 8.5c4.5-1.8 9.2 2.9 7.4 7.4" fill="none" stroke="#facc15" stroke-width="2" stroke-linecap="round"/>
    <path d="M6.5 8.5L4 17l8.5-2.5" fill="none" stroke="rgba(250,204,21,0.5)" stroke-width="1.2"/>
  `,
  mortar: `
    <circle cx="11" cy="13.5" r="5.8" fill="#334155" stroke="#94a3b8" stroke-width="1.5"/>
    <path d="M13.5 11L18.5 6" stroke="#f97316" stroke-width="3.2" stroke-linecap="round"/>
    <circle cx="19.2" cy="5.2" r="2" fill="#fde047"/>
    <path d="M6 19.5h10" stroke="#64748b" stroke-width="2" stroke-linecap="round"/>
  `,
  frost: `
    <polygon points="12,3 17.5,8.5 17.5,15.5 12,21 6.5,15.5 6.5,8.5" fill="rgba(56,189,248,0.22)" stroke="#67e8f9" stroke-width="1.7" stroke-linejoin="round"/>
    <path d="M12 5.5v13M7.5 9.5l9 5M16.5 9.5l-9 5" stroke="#e0f2fe" stroke-width="1.4" stroke-linecap="round"/>
  `,
  starfall: `
    <polygon points="13.5,2.5 6,13 11.5,13 10,21.5 18.5,10.5 13,10.5" fill="#facc15" stroke="#fef08a" stroke-width="1.3" stroke-linejoin="round"/>
  `,
  lock: `
    <rect x="6" y="11" width="12" height="9" rx="2.2" fill="rgba(51,65,85,0.9)" stroke="#94a3b8" stroke-width="1.6"/>
    <path d="M8.5 11V8a3.5 3.5 0 0 1 7 0v3" fill="none" stroke="#94a3b8" stroke-width="1.6" stroke-linecap="round"/>
  `,

  // Resources & Campaign
  coin: `
    <circle cx="12" cy="12" r="8.5" fill="#eab308" stroke="#fef08a" stroke-width="1.6"/>
    <polygon points="12,7.2 15.2,12 12,16.8 8.8,12" fill="#fef08a"/>
  `,
  crystal: `
    <polygon points="12,2.5 18.5,9.5 12,21.5 5.5,9.5" fill="#0ea5e9" stroke="#bae6fd" stroke-width="1.5" stroke-linejoin="round"/>
    <polyline points="5.5,9.5 12,12 18.5,9.5" fill="none" stroke="#e0f2fe" stroke-width="1.2"/>
    <line x1="12" y1="2.5" x2="12" y2="21.5" stroke="rgba(224,242,254,0.65)" stroke-width="1.1"/>
  `,
  sun: `
    <circle cx="12" cy="12" r="4.5" fill="#facc15"/>
    <path d="M12 3v2.2M12 18.8V21M3 12h2.2M18.8 12H21M5.6 5.6l1.6 1.6M16.8 16.8l1.6 1.6M18.4 5.6l-1.6 1.6M7.2 16.8l-1.6 1.6" stroke="#fde047" stroke-width="1.8" stroke-linecap="round"/>
  `,
  moon: `
    <path d="M15.5 4.2a7.8 7.8 0 1 0 4.3 13.9A6.8 6.8 0 0 1 15.5 4.2z" fill="#fb7185" stroke="#fecdd3" stroke-width="1.4" stroke-linejoin="round"/>
  `,
  map: `
    <polygon points="3.5,6 9,4 15,6 20.5,4 20.5,18 15,20 9,18 3.5,20" fill="rgba(56,189,248,0.18)" stroke="#93c5fd" stroke-width="1.6" stroke-linejoin="round"/>
    <line x1="9" y1="4" x2="9" y2="18" stroke="#93c5fd" stroke-width="1.4"/>
    <line x1="15" y1="6" x2="15" y2="20" stroke="#93c5fd" stroke-width="1.4"/>
  `,
  star_full: `
    <polygon points="12,2.8 14.8,8.5 21,9.4 16.5,13.8 17.6,20 12,17.1 6.4,20 7.5,13.8 3,9.4 9.2,8.5" fill="#facc15" stroke="#fef08a" stroke-width="1.3" stroke-linejoin="round"/>
  `,
  star_empty: `
    <polygon points="12,2.8 14.8,8.5 21,9.4 16.5,13.8 17.6,20 12,17.1 6.4,20 7.5,13.8 3,9.4 9.2,8.5" fill="rgba(15,23,42,0.5)" stroke="rgba(148,163,184,0.45)" stroke-width="1.4" stroke-linejoin="round"/>
  `,
  crown: `
    <polygon points="3.5,18 5,8 9.5,12 12,6 14.5,12 19,8 20.5,18" fill="#f59e0b" stroke="#fef08a" stroke-width="1.5" stroke-linejoin="round"/>
    <rect x="4" y="18" width="16" height="2.2" rx="1" fill="#fde047"/>
  `,
  shield: `
    <path d="M12 3l7.5 3v5.5c0 4.8-3.2 8.2-7.5 9.8-4.3-1.6-7.5-5-7.5-9.8V6L12 3z" fill="rgba(56,189,248,0.25)" stroke="#7dd3fc" stroke-width="1.7" stroke-linejoin="round"/>
    <path d="M9 12l2 2 4-4" fill="none" stroke="#e0f2fe" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
  `,
  shield_break: `
    <path d="M12 3l7.5 3v5.5c0 4.8-3.2 8.2-7.5 9.8-4.3-1.6-7.5-5-7.5-9.8V6L12 3z" fill="rgba(244,63,94,0.22)" stroke="#fb7185" stroke-width="1.7" stroke-linejoin="round"/>
    <polyline points="12.5,5.5 10,11 13.5,13 11,19.5" fill="none" stroke="#fecdd3" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>
  `,

  // Additional Blessing Icons
  vault: `
    <rect x="4" y="5" width="16" height="14" rx="2.5" fill="rgba(234,179,8,0.2)" stroke="#facc15" stroke-width="1.6"/>
    <circle cx="12" cy="12" r="3.5" fill="none" stroke="#fef08a" stroke-width="1.6"/>
    <path d="M12 8.5v7M8.5 12h7" stroke="#fef08a" stroke-width="1.3"/>
  `,
  wrench: `
    <path d="M14.7 6.3a4.5 4.5 0 0 0-5.8 5.8L4.5 16.5a1.8 1.8 0 0 0 2.5 2.5l4.4-4.4a4.5 4.5 0 0 0 5.8-5.8l-2.4 2.4-2.5-2.5 2.4-2.4z" fill="rgba(16,185,129,0.25)" stroke="#6ee7b7" stroke-width="1.5" stroke-linejoin="round"/>
  `,
  volcano: `
    <polygon points="4,19.5 9,10 15,10 20,19.5" fill="#9a3412" stroke="#fb923c" stroke-width="1.5" stroke-linejoin="round"/>
    <path d="M10 10c0-3 2-5.5 2-5.5s2 2.5 2 5.5" fill="#facc15" stroke="#fde047" stroke-width="1.3"/>
  `,

  // Enemy Species Badges
  slime: `
    <path d="M5.5 16.5c0-4.5 2.8-8 6.5-8s6.5 3.5 6.5 8a2.5 2.5 0 0 1-2.5 2.5h-8a2.5 2.5 0 0 1-2.5-2.5z" fill="#8b5cf6" stroke="#ddd6fe" stroke-width="1.4"/>
    <circle cx="9.8" cy="14" r="1.1" fill="#fff"/><circle cx="14.2" cy="14" r="1.1" fill="#fff"/>
  `,
  goblin: `
    <polygon points="3.5,10 8,11 7.5,14" fill="#4ade80"/>
    <polygon points="20.5,10 16,11 16.5,14" fill="#4ade80"/>
    <circle cx="12" cy="13" r="5.2" fill="#dc2626" stroke="#fca5a5" stroke-width="1.4"/>
    <circle cx="10" cy="12.5" r="1" fill="#fef08a"/><circle cx="14" cy="12.5" r="1" fill="#fef08a"/>
  `,
  golem: `
    <rect x="6" y="6" width="12" height="12" rx="2.2" fill="#475569" stroke="#cbd5e1" stroke-width="1.5"/>
    <circle cx="12" cy="12" r="2.4" fill="#38bdf8"/>
  `,
  bat: `
    <path d="M2.5 9.5L8.5 11l3.5-2.5L15.5 11l6-1.5-3.5 6.5-4-2-2 2.5-2-2.5-4 2z" fill="#ec4899" stroke="#fbcfe8" stroke-width="1.3" stroke-linejoin="round"/>
  `,
  boss: `
    <polygon points="5,18 6.5,7.5 10,11.5 12,5.5 14,11.5 17.5,7.5 19,18" fill="#dc2626" stroke="#fde047" stroke-width="1.5" stroke-linejoin="round"/>
  `,

  // UI & System Icons
  play: `
    <polygon points="7,5 19,12 7,19" fill="currentColor"/>
  `,
  music: `
    <path d="M9 17.5V6.5l10-2v11" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
    <circle cx="6.8" cy="17.5" r="2.3" fill="currentColor"/>
    <circle cx="16.8" cy="15.5" r="2.3" fill="currentColor"/>
  `,
  sound_on: `
    <polygon points="4.5,9.5 8.5,9.5 13.5,5.5 13.5,18.5 8.5,14.5 4.5,14.5" fill="currentColor"/>
    <path d="M16.5 8.8a4.5 4.5 0 0 1 0 6.4M19 6.5a8 8 0 0 1 0 11" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>
  `,
  sound_off: `
    <polygon points="4.5,9.5 8.5,9.5 13.5,5.5 13.5,18.5 8.5,14.5 4.5,14.5" fill="currentColor"/>
    <path d="M16.5 9.5l4.5 5M21 9.5l-4.5 5" stroke="#f87171" stroke-width="2" stroke-linecap="round"/>
  `,
  center: `
    <circle cx="12" cy="12" r="6.5" fill="none" stroke="currentColor" stroke-width="1.8"/>
    <circle cx="12" cy="12" r="2" fill="currentColor"/>
    <path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>
  `,
  help: `
    <circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="1.8"/>
    <path d="M9.6 9.4a2.5 2.5 0 1 1 3.7 2.2c-.9.5-1.3 1-1.3 2" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>
    <circle cx="12" cy="16.8" r="1" fill="currentColor"/>
  `,
  restart: `
    <path d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"/>
    <polyline points="19.5,4 19.5,8.2 15.3,8.2" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>
  `,
  close: `
    <path d="M6.5 6.5l11 11M17.5 6.5l-11 11" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>
  `,
  info: `
    <circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="1.8"/>
    <line x1="12" y1="11" x2="12" y2="16.2" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>
    <circle cx="12" cy="7.6" r="1.1" fill="currentColor"/>
  `,
  upgrade: `
    <path d="M12 18V6M7 10.5L12 5.5l5 5" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
  `,
  sell: `
    <path d="M6 9h11l-3.5-3.5M18 15H7l3.5 3.5" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
  `,
  target: `
    <circle cx="12" cy="12" r="7" fill="none" stroke="currentColor" stroke-width="1.7"/>
    <circle cx="12" cy="12" r="2.5" fill="currentColor"/>
  `,
  crank: `
    <circle cx="12" cy="12" r="3" fill="#facc15" stroke="#fef08a" stroke-width="1.4"/>
    <path d="M12 4.5v15M4.5 12h15" stroke="#fde047" stroke-width="2" stroke-linecap="round"/>
    <circle cx="12" cy="4" r="1.8" fill="#fef08a"/>
    <circle cx="12" cy="20" r="1.8" fill="#fef08a"/>
    <circle cx="4" cy="12" r="1.8" fill="#fef08a"/>
    <circle cx="20" cy="12" r="1.8" fill="#fef08a"/>
  `,
  glider: `
    <polygon points="12,5 19,9 12,13 5,9" fill="rgba(56,189,248,0.3)" stroke="#7dd3fc" stroke-width="1.5" stroke-linejoin="round"/>
    <path d="M5 16.5h14M8 14l-3 2.5L8 19M16 14l3 2.5L16 19" fill="none" stroke="#fde047" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
  `,
  illusion: `
    <polygon points="12,3 20,18 4,18" fill="none" stroke="#f0abfc" stroke-width="1.8" stroke-linejoin="round"/>
    <polygon points="12,7.5 16.8,16.2 7.2,16.2" fill="rgba(232,121,249,0.22)" stroke="#bae6fd" stroke-width="1.3" stroke-linejoin="round"/>
  `
};

export function svgIcon(name, size = 18, extraClass = '') {
  const inner = SVG_PATHS[name] || SVG_PATHS.crystal;
  const cls = extraClass ? ` class="svg-ico ${extraClass}"` : ' class="svg-ico"';
  return `<svg${cls} width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true">${inner}</svg>`;
}
