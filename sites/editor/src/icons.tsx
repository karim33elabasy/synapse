// The editor's own line icons (no icon font: the editor CSP allows its own files only). 24×24, stroke 1.75.

const P: Record<string, string> = {
  // interface
  folder: "M3 6h6l2 2h10v11H3z", crop: "M6 2v16h16M2 6h16v16", rotl: "M4 12a8 8 0 1 0 2.3-5.7L4 8.6M4 3v5.6h5.6",
  rotr: "M20 12a8 8 0 1 1-2.3-5.7L20 8.6M20 3v5.6h-5.6", history: "M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5M12 7v5l3 2",
  help: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.1 9a3 3 0 0 1 5.8 1c0 2-3 2.5-3 4M12 17h.01", flag: "M5 21V4h11l-2 4 2 4H5",
  compare: "M3 4h8v16H3zM13 4h8v16h-8z", sort: "M7 4v16M3 8l4-4 4 4M17 20V4M13 16l4 4 4-4", phone2: "M8 2h8v20H8zM11 18h2",
  desktop: "M3 4h18v12H3zM8 20h8M12 16v4", tablet: "M6 2h12v20H6zM11 18h2", phone: "M8 2h8v20H8zM11 18h2",
  undo: "M9 14 4 9l5-5M4 9h11a5 5 0 0 1 0 10h-3", redo: "M15 14l5-5-5-5M20 9H9a5 5 0 0 0 0 10h3",
  copy: "M8 8h12v12H8zM4 16V4h12", trash: "M3 6h18M8 6V4h8v2M6 6l1 14h10l1-14M10 11v6M14 11v6",
  spark: "M12 3l1.8 4.6L18 9.4l-4.2 1.8L12 16l-1.8-4.8L6 9.4l4.2-1.8zM19 15l.8 2 2 .8-2 .8-.8 2-.8-2-2-.8 2-.8z",
  up: "M12 19V5M5 12l7-7 7 7", down: "M12 5v14M19 12l-7 7-7-7", parent: "M9 14 4 9l5-5M4 9h8a8 8 0 0 1 8 8v3",
  drag: "M9 5h.01M15 5h.01M9 12h.01M15 12h.01M9 19h.01M15 19h.01", more: "M5 12h.01M12 12h.01M19 12h.01",
  eye: "M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z",
  eyeOff: "M3 3l18 18M10.6 5.1A10 10 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3.2 4.1M6.6 6.6A17 17 0 0 0 2 12s3.6 7 10 7a9.7 9.7 0 0 0 5.4-1.6M9.9 9.9a3 3 0 0 0 4.2 4.2",
  search: "M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM21 21l-4.3-4.3", close: "M6 6l12 12M18 6 6 18", plus: "M12 5v14M5 12h14",
  check: "M5 12l5 5 9-11", warn: "M12 3 2 20h20zM12 10v4M12 17h.01", info: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 11v5M12 8h.01",
  layers: "M12 3 2 8l10 5 10-5zM2 13l10 5 10-5M2 17.5l10 5 10-5", blocks: "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z",
  library: "M4 5h16v5H4zM4 13h7v6H4zM14 13h6v6h-6z", upload: "M12 16V4M7 9l5-5 5 5M4 20h16",
  pages: "M7 3h7l5 5v13H7zM14 3v5h5", palette: "M12 3a9 9 0 0 0 0 18c1.1 0 1.5-.8 1.5-1.6 0-1.2-1-1.4-1-2.4 0-.8.7-1.5 1.5-1.5H17a4 4 0 0 0 4-4c0-4.7-4-8.5-9-8.5zM7.5 11h.01M10 7h.01M15 7h.01",
  gear: "M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z",
  bold: "M7 4h6a4 4 0 0 1 0 8H7zM7 12h7a4 4 0 0 1 0 8H7z", italic: "M19 4h-9M14 20H5M15 4 9 20", underline: "M6 4v6a6 6 0 0 0 12 0V4M4 21h16",
  linkI: "M10 13a5 5 0 0 0 7.5.5l3-3a5 5 0 0 0-7-7l-1.7 1.7M14 11a5 5 0 0 0-7.5-.5l-3 3a5 5 0 0 0 7 7l1.7-1.7",
  ul: "M9 6h11M9 12h11M9 18h11M4.5 6h.01M4.5 12h.01M4.5 18h.01", ol: "M10 6h10M10 12h10M10 18h10M4 4h1v4M4 10h2l-2 3h2M4 16h2v4H4M4 18h1.5",
  alignStart: "M4 6h16M4 10h10M4 14h16M4 18h10", alignCenter: "M4 6h16M7 10h10M4 14h16M7 18h10", alignEnd: "M4 6h16M10 10h10M4 14h16M10 18h10",
  text: "M4 7V5h16v2M9 19h6M12 5v14", droplet: "M12 3s6 6.5 6 11a6 6 0 0 1-12 0c0-4.5 6-11 6-11z", image: "M3 5h18v14H3zM3 16l5-5 4 4 3-3 6 6M15.5 9a1.5 1.5 0 1 0 0-.01",
  columns: "M3 4h18v16H3zM12 4v16", code: "M8 8l-4 4 4 4M16 8l4 4-4 4M14 5l-4 14", lock: "M6 11h12v10H6zM8 11V7a4 4 0 0 1 8 0v4",
  save: "M5 3h11l3 3v15H5zM8 3v6h8M8 21v-7h8v7", external: "M14 4h6v6M20 4l-9 9M18 14v6H4V6h6", rename: "M4 20h4L19 9l-4-4L4 16zM13 7l4 4",
  wand: "M15 4V2M15 10V8M11 6h2M17 6h2M4 20 14 10M18 14l1 2 2 1-2 1-1 2-1-2-2-1 2-1z", sun: "M12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4",
  moon: "M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8z", chevron: "M9 6l6 6-6 6", grid4: "M4 4h16v16H4zM12 4v16M4 12h16",
  // tiles (by node type)
  heading: "M5 5v14M15 5v14M5 12h10M19 9l2-1v11", section: "M3 5h18v14H3zM3 9h18", row: "M3 7h18v10H3zM9 7v10M15 7v10",
  textT: "M5 6h14M5 10h14M5 14h14M5 18h9", button: "M3 8h18v8H3zM8 12h8", buttons: "M2 8h9v8H2zM13 8h9v8h-9z",
  icon: "M12 3l2.6 5.6 6.1.7-4.5 4.2 1.2 6L12 16.6 6.6 19.5l1.2-6L3.3 9.3l6.1-.7z", divider: "M3 12h18M7 7l5-3 5 3M7 17l5 3 5-3",
  spacer: "M12 3v18M8 7l4-4 4 4M8 17l4 4 4-4", list: "M9 6h12M9 12h12M9 18h12M4 6l1 1 2-2M4 12l1 1 2-2M4 18l1 1 2-2",
  quote: "M7 7h4v5c0 3-2 5-4 5M15 7h4v5c0 3-2 5-4 5", badge: "M4 7h9l7 5-7 5H4zM8 12h.01",
  gallery: "M3 3h8v8H3zM13 3h8v8h-8zM3 13h8v8H3zM13 13h8v8h-8z", slides: "M2 6h4v12H2zM8 4h8v16H8zM18 6h4v12h-4z",
  video: "M3 5h18v14H3zM10 9l5 3-5 3z", logo: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM8 12l3 3 5-6", logos: "M3 8h5v8H3zM10 8h4v8h-4zM16 8h5v8h-5z",
  map: "M9 4 3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14", accordion: "M3 4h18v5H3zM3 11h18v4H3zM3 17h18v4H3zM16 6.5l1.5 1 1.5-1",
  tabs: "M3 8h18v12H3zM3 8V5h6v3M9 5h6v3", counter: "M4 19V9M10 19V5M16 19v-7M22 19H2", countdown: "M12 8v5l3 2M9 2h6M12 22a8 8 0 1 0 0-16 8 8 0 0 0 0 16z",
  card: "M3 4h18v16H3zM3 12h18M7 16h6", social: "M18 8a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM6 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM18 22a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM8.6 13.5l6.8 4M15.4 6.5l-6.8 4",
  menu: "M3 6h18M3 12h18M3 18h18", services: "M9 11l3 3 8-8M20 12v7H4V5h11", doctors: "M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM22 21v-2a4 4 0 0 0-3-3.9M16 3.1a4 4 0 0 1 0 7.8",
  doctor: "M6 3v6a6 6 0 0 0 12 0V3M12 15v3a3 3 0 0 0 6 0v-2M18 16a2 2 0 1 0 0-.01", specialties: "M20.8 4.6a5.5 5.5 0 0 0-7.8 0L12 5.7l-1-1.1a5.5 5.5 0 0 0-7.8 7.8L12 21l8.8-8.6a5.5 5.5 0 0 0 0-7.8z",
  hours: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM12 7v5l3 3", branches: "M12 22s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12zM12 7a3 3 0 1 0 0 6 3 3 0 0 0 0-6z",
  stats: "M3 3v18h18M7 15l4-4 3 3 5-6", insurance: "M12 3l8 3v6c0 5-3.5 8.5-8 9-4.5-.5-8-4-8-9V6z", booking: "M4 5h16v16H4zM4 9h16M8 3v4M16 3v4M8 13h3v3H8z",
  form: "M4 4h16v16H4zM8 9h8M8 13h8M8 17h5", whatsapp: "M3 21l1.7-5A9 9 0 1 1 8 19.6zM9 9c0 3 3 6 6 6l1.5-1.5-2-1-1 1c-1-.5-2.5-2-3-3l1-1-1-2z",
  call: "M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3.1 19.5 19.5 0 0 1-6-6A19.8 19.8 0 0 1 2.1 4.2 2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1 1 .4 1.9.7 2.8a2 2 0 0 1-.5 2.1L8 9.9a16 16 0 0 0 6 6l1.3-1.3a2 2 0 0 1 2.1-.5c.9.3 1.8.6 2.8.7a2 2 0 0 1 1.7 2z",
  contact: "M3 11l19-9-9 19-2-8z", qr: "M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h3v3h-3zM18 18h3v3h-3zM14 20h2M20 14v2",
  testimonials: "M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2zM8 9h8M8 13h5", before_after: "M3 5h18v14H3zM12 5v14M8 10l-2 2 2 2M16 10l2 2-2 2",
  faq: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01", offer: "M20.6 13.4 13.4 20.6a2 2 0 0 1-2.8 0L3 13V3h10l7.6 7.6a2 2 0 0 1 0 2.8zM7.5 7.5h.01",
  header: "M3 4h18v16H3zM3 9h18M6 6.5h4", footer: "M3 4h18v16H3zM3 15h18M6 17.5h4", lang_switch: "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18",
};

/** Tile icon per node type (catalogue `icon` names are generic; the editor draws a specific one where it has it). */
const TILE: Record<string, string> = {
  heading: "heading", text: "textT", image: "image", button: "button", buttons: "buttons", icon: "icon", divider: "divider", spacer: "spacer",
  list: "list", steps: "list", quote: "quote", badge: "badge", section: "section", row: "row", column: "columns", gallery: "gallery", slideshow: "slides",
  video: "video", logo: "logo", logos: "logos", map: "map", accordion: "accordion", tabs: "tabs", counter: "counter", countdown: "countdown",
  card: "card", social: "social", menu: "menu", code: "code", services: "services", doctors: "doctors", doctor: "doctor",
  specialties: "specialties", hours: "hours", branches: "branches", stats: "stats", insurance: "insurance", booking: "booking", form: "form",
  whatsapp: "whatsapp", call: "call", contact: "contact", qr: "qr", testimonials: "testimonials", before_after: "before_after", faq: "faq",
  offer: "offer", header: "header", footer: "footer", lang_switch: "lang_switch",
};

export function Icon({ n, size = 18, className }: { n: string; size?: number; className?: string }) {
  const d = P[n] ?? P[TILE[n] ?? ""] ?? P.plus;
  return (
    <svg className={className} width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.75"
      strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false"><path d={d} /></svg>
  );
}

export const tileIcon = (type: string) => TILE[type] ?? "plus";
