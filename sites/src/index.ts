// Public API of the sites module (used by the Worker, WP3, and later the editor).

export type {
  Branch,
  Doctor,
  Hours,
  I18n,
  Language,
  OutputFile,
  Page,
  PageDraft,
  RenderOptions,
  MediaSizes,
  SchemaError,
  Section,
  Service,
  Site,
  SiteData,
  Theme,
  ValidationResult,
} from "./types.ts";
export { consentGaps, CONSENT_TYPES, errorDetail, LIBRARY, MAX_PAGES, MAX_SECTIONS, MEDIA_PATH, isImagePath, RESERVED_SLUGS_LIST, SCHEMA_VERSION, validateSite } from "./schema.ts";
export type { ConsentGap, Field, SectionSpec } from "./schema.ts";
export {
  CONTENT_TYPES,
  CSP,
  CSP_META,
  editorCanvas,
  InvalidSiteError,
  normaliseData,
  PAGE_BUDGET_BYTES,
  pageFile,
  pagePath,
  previewPage,
  previewSections,
  render,
  REDIRECTS_FILE,
  RENDERER_VERSION,
  SECURITY_HEADERS,
} from "./render.ts";
export { escAttr, escHtml, jsonAttr, safeUrl } from "./escape.ts";
export type { CanvasRender, SectionPreview } from "./render.ts";
export { PALETTES, FONTS, CORNERS, STYLES } from "./theme.ts";
export { CONSENTS, DEFAULT_CONSENT, DEFAULT_LANGUAGES } from "./i18n.ts";
export { TEMPLATES, TEMPLATES_V1 } from "./templates/index.ts";
export { RICH_COLORS } from "./rich.ts";
export { bgImageSet, sizesAttr, sizesOf, srcsetOf, SIZE_WIDTHS } from "./sizes.ts";
export { FS as FONT_SIZE_CSS } from "./style.ts";

// Builder v2 (spec 025): the catalogue the editor builds its panels from, the upgrade, rich text, links, code.
export * from "./catalog.ts";
export { addSlugMove, cleanRedirects, isReservedPath, matchRedirect, normPath, redirectErrors, redirectTable, redirectWarnings, REDIRECTS_MAX } from "./redirects.ts";
export type { Redirect, RedirectTable } from "./redirects.ts";
export { checkField2, checkStyle, isColor, NODE_ID, validateDraftV2, walkNodes } from "./schema2.ts";
export { isV2, nid, upgradeDraft, upgradePages } from "./upgrade.ts";
export { richHtml, richParse, richPlain, richEscape } from "./rich.ts";
export { isLink, parseLink, ACTIONS, ANCHOR } from "./links.ts";
export { CODE_MAX_BYTES, CODE_MAX_PER_PAGE, CODE_SANDBOX, codeBytes, codeCsp, codeDoc, codeFile, codeHeaders, codeOrigin, CODE_FILE } from "./code.ts";
export { CREDIT_URL, GA4_ID, pageCsp, pageCssFile } from "./render2.ts";
export { EMBED_HOST, EMBED_SANDBOX, embedHost, embedParts, embedUrl, hostKey, isEmbedUrl, keyHost } from "./embed.ts";
export { nodeCss } from "./style.ts";
export { contrast, paletteReport, readableOn, tonalScale } from "./theme.ts";
export { CATEGORIES, DESIGNS, LEGACY_LIBRARY_THEME, LEGACY_TEMPLATE_THEME, LIBRARY_ALL, PAGE_TEMPLATES, THEME_TEMPLATES } from "./library/index.ts";
export type { Design, LibraryEntry, PageTemplate, ThemeTemplate } from "./library/index.ts";
export { SAMPLE_PATH, SAMPLES, sampleOf, samplePath, samplesIn } from "./samples.ts";
// Spec 026: the design language.
export { DEFAULT_THEME, FAMILY_TO_THEME, fontBytes, fontPlan, rolesOf, STYLE_TO_THEME, THEME_KEYS, themeKeyOf, THEMES } from "./themes/index.ts";
export type { ThemeDef, ThemeKey } from "./themes/index.ts";
export { FAMILIES as FONT_FAMILIES } from "./themes/fonts.ts";
export { isStock, STOCK_HOST, stockError, stocksIn, stockSrcset, stockUrl } from "./stock.ts";
export { confirmExample, examplesIn, settleExamples } from "./examples.ts";
export { clinicVertical, FACT_LABEL, heldLanding, PROMISES, promiseLabel, serviceLabel, siteFacts, soldService, VERTICALS } from "./honesty.ts";
export { claimLint, claimsToFix, draftClaims } from "./claims.ts";
export type { Vertical } from "./honesty.ts";
export type { ExampleKind, ExampleValue } from "./examples.ts";
export type { Stock } from "./stock.ts";
export type { Proof } from "./types.ts";
export { PLATE_KINDS, plateHtml } from "./plates.ts";
export { NUMERALS } from "./theme.ts";
export { UI_JS } from "./client/ui_js.ts";
export type { Template } from "./templates/index.ts";
export { FORM_JS } from "./client/form_js.ts";
export { BOOKING_JS } from "./client/booking_js.ts";
export { qrMatrix, qrSvg } from "./qr.ts";
export type { QrMatrix } from "./qr.ts";
export { cspFor, META_PIXEL_ID, pixelAllowed, pixelLoader, pixelOf, PIXEL_HOSTS } from "./pixel.ts";
