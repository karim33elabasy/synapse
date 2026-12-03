# Spec 026 · Research: how the best clinics in Egypt (and beyond) build their sites

**Status**: research complete (2026-12-03). No product code changed.
**Why**: the owner's verdict on the builder output (spec 025): it looks *basic* and *AI-made* — flat tinted cards, generic
gradients, cartoon placeholders, everything centred. This file grounds a new design language (`art-direction.md`) and
its implementation (`redesign-plan.md`) in what real, well-known clinics actually ship, Cairo first.

**Evidence** (scratch, not committed; regenerate with the scripts next to them):

| What | Path |
| --- | --- |
| Desktop captures (1440 × full page, jpg) + first screen (`*-fold.jpg`) | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/desk/` |
| Phone captures (390 × full page) | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/phone/` |
| Facts per site (fonts loaded, h1 font/size, WhatsApp / tel links, forms, fixed elements on phone, bytes, requests) | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/facts.jsonl` |
| Contact sheet, best 12, desktop | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/contact-best12-desktop.jpg` |
| Contact sheet, best 12, phone | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/contact-best12-phone.jpg` |
| Current output vs the three proposed themes | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/compare-current-vs-proposed.jpg` |
| Mockups (HTML + PNG, desktop + phone) | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/mock/` (`src/*.html`, `out/*.png`, `../mockups-sheet.jpg`) |
| Capture / sheet / mock scripts | `/tmp/claude-0/-home-user/89523e0c-46cd-54ac-b1b8-8854f39ec028/scratchpad/design-research/scripts/` |

Method: sites were **found by search** (Arabic and English, standard + extended mode: «أفضل عيادات أسنان في القاهرة»,
«أشهر مراكز الجلدية والليزر», «مركز حقن مجهري القاهرة», «عرض تبييض الأسنان», «عرض ليزر إزالة الشعر», "best dental clinic
Cairo", "top IVF center Egypt", "LASIK Cairo", "largest private hospitals Cairo", …), each URL loaded with Playwright
(Chromium, desktop UA, 1440 × 900 and 390 × 844 iPhone UA, scrolled to trigger lazy content, scroll-reveal forced visible),
and facts read from the live DOM (`getComputedStyle`, `document.fonts`). Meta Ad Library was searched through the Ads
Library API (active ads, country EG). No log-in, no form submitted. Page weight = sum of `content-length` headers seen
(a floor: chunked responses are not counted).

---

## 1. All sites

`V` = verified (loads, is the clinic named). Screenshot keys are file names in `desk/` and `phone/` (`<key>.jpg`,
`<key>-fold.jpg`). ★ = studied in depth (full page desktop + phone read section by section, facts extracted).

### 1.1 Egypt — hospitals and groups

| # | Name | URL | Category | V | Shot | Three observations |
| --- | --- | --- | --- | --- | --- | --- |
| 1 ★ | Cleopatra Hospitals Group | https://www.cleopatrahospitals.com/ | largest private hospital group | yes | `cleopatra` | Arabic-first, **Cairo** (one weight, 300 headings); hero is the *logo again* + a teal pill "search bar" (hospital / specialty / doctor → «احجز الآن»), i.e. booking-first. Floating dock: call · WhatsApp · FAQ + chat bot pop-up over content. Stock-illustration cards with 3D organs, news carousel, coloured "health info" cards — busy, dated. |
| 2 ★ | Alameda Healthcare (As-Salam Intl, Dar Al Fouad) | https://alameda-hc.com/ (assih.com and daralfouad.org redirect here) | hospital group | yes | `alameda` | English-first corporate; hero is a **campaign banner** (Arabic ad creative with QR code) — the ad *is* the hero. Facility cards with building photos; numbers counter left at "0+" (JS counters failed). Gold "Contact us" with 0 radius. |
| 3 | Andalusia Health | https://andalusiagroup.net/ | hospital group (EG/KSA) | yes | `andalusia` | Investor-style site, prints "homepage error!" three times on the live home; icon cards "Values / Vision / Mission". A cautionary example: big brand, broken page. |
| 4 | Saudi German Hospital Cairo | https://www.sghegypt.com/ | — | **no** | `sghegypt` | Domain is *Smart Group Holding* (real estate), not the hospital. Excluded. |
| 5 | Nile Badrawi Hospital | https://nilebadrawi.com/ | — | **no** | `nilebadrawi` | Parked domain ("Get this domain"). Excluded. |

### 1.2 Egypt — dental

| # | Name | URL | Category | V | Shot | Three observations |
| --- | --- | --- | --- | --- | --- | --- |
| 6 ★ | Capital Dental Clinic | https://capitaldental.clinic/ar | dental chain, 3 branches | yes | `capitaldental` | The most "premium" Egyptian dental site found: **black + gold**, full-bleed cinematic photo/video, Arabic headline in a light grotesk (*Montreal*/*Swissra*, licensed), short 3-line H1 «ابتسم / من جديد / على طبيعتك.» with the last line in gold. Phone: sticky 3-button bar «اتصل · واتساب · اختار نوع كشفك». Heavy (≈10.8 MB, 142 req). |
| 7 ★ | Cosmo Dental Center | https://cosmodental-center.com/ | dental chain (Mohandessin, New Cairo, New Giza) | yes | `cosmodental` | Claims «عيادة الأسنان رقم ١ في مصر»; **Tajawal** 72/700; real photo of the reception in a rounded frame with floating stat chips (+15 years, +20K patients, 4.9 ★). Phone: two full-width buttons (call blue / WhatsApp green) + a fixed bottom bar. Below the fold most content animates in (blank until scrolled). |
| 8 ★ | Dental 360 | https://dental360eg.com/ar | dental (Mohandessin, Zayed) | yes | `dental360` | Dark navy + lime accent, **Noto Kufi Arabic** 60/700; promo-code bar on top («كود العرض 360»); hero photo of teeth + glowing UI decorations; services as 6 photo cards (x-ray, implant render, aligners); cookie consent sheet covers half the phone screen. |
| 9 ★ | Guarantee Dental Clinics | https://guarantee-dental.net/en/ | dental chain (Nasr City, New Cairo, Zayed) | yes | `guarantee` | Cairo + Alexandria + *Dancing Script* script accents in gold; **real team photo** ("No one man show"); before/after triptych; hotline 15723 as the primary button. Hero photo slot failed to load (grey). |
| 10 ★ | Dent Pro (Zahraa El Maadi) | https://www.dentproclinic.com/ | single dental clinic, offer-led | yes | `dentpro` | Classic Egyptian "conversion" page: huge two-colour H1 «ابتسامة بتحكي عنك», hotline in the header, WhatsApp floating, **before/after cards with labels**, Google reviews strip (4.9/5), **transparent price table** and **payment methods** (InstaPay, valU, card, cash) — Cairo font. |
| 11 ★ | Professors Dental Clinic — whitening offer | https://professorsdentalclinic.com/عروض-تبييض-الأسنان/ | dental offer landing | yes | `professors_offer` | The "offer landing" is a **blog article**: H1 «أقوى عروض تبييض الأسنان – 20% خصم لفترة محدودة», hero = stock smile with Arabic overlay, then before/after, then prose with prices. Navy + gold, *Expo Arabic*. WhatsApp + call stacked on the side. |
| 12 | First Dental Center | https://www.firstdentalcenters.com/ | dental chain (Giza, Zamalek) | yes | `firstdental` | Wix; first thing on screen is a modal «Pay for your treatment in instalments, up to 5 years — valU, CIB, Banque Misr, FAB» + a WhatsApp chat pop-up; hotline 16329; "10K+ happy clients". Installments as the lead message. |
| 13 | Smart Dental Center (Dr. Hazem El-Beltagy) | https://smartdentalcenters.com/ | dental, medical tourism | yes | `smartdental` | Doctor **cut-out photo** with name plate in the hero; "Featured in" TV channel logos (Sada El Balad, Al Hayah…); light-blue Elementor look. Doctor-as-brand. |
| 14 | Asnan KB Dental | https://asnan-dental.com/ | dental (Agouza, Zayed) | yes | `asnan` | Full-width **team photo in black scrubs** as hero; serif wordmark; cookie banner first; 7 WhatsApp links on the page. |
| 15 | Capital/Cosmo/Guarantee/Smart: chains confirmed by search ("Cairo dental center chain branches New Cairo Sheikh Zayed") | — | — | — | — | Every chain lists **branches by district** (التجمع، الشيخ زايد، المهندسين، مدينة نصر) in hero copy or a top bar. |

### 1.3 Egypt — dermatology, laser, aesthetics, plastic

| # | Name | URL | Category | V | Shot | Three observations |
| --- | --- | --- | --- | --- | --- | --- |
| 16 ★ | NeoDerma Clinic | https://www.neodermaeg.com/ | derma / laser (New Cairo) | yes | `neoderma` | **Editorial**: warm ivory (oklch), serif *Sentient* headings in light weight + *Hanken Grotesk*, framed photo of the doctor treating a patient (real), a 4-figure numbers row with hairline dividers, treatments as a **hairline list** (icon · name · one line · "Book your session" link). English-first; Arabic via *Almarai*. 0.8 MB — light. |
| 17 ★ | RICCI Clinics | https://ricciclinics.com/ | aesthetic chain (4 branches Cairo/Alex) | yes | `ricci` | Gold-beige + *Poppins* 800 + *Fraunces* italic; **arch-masked** model photo with orbiting chips ("5 specialties", "4 branches", hotline 17647); WhatsApp pill as primary CTA (45 WhatsApp links!); specialties as **expanding photo panels**. 4.9 from 1,300+ Google reviews shown under CTAs. |
| 18 ★ | ZAT Aesthetic Clinics | https://zat-clinic.com/ | aesthetic (Madinaty, Rehab) | yes | `zat` | Thin display serif *Italiana* + *Cormorant* + script *Allura*; full-bleed treatment photo with teal overlay; 4 treatment photo cards with chips. Beautiful but 13.8 MB and English-only. |
| 19 ★ | Perla Derma & Dental | https://www.perladermadental.com/ar-EG | derma + dental (New Cairo) | yes | `perla` | Arabic-first, dark olive + gold; **doctor cards with real portraits** (hijab and non-hijab), years-of-experience badge, rating stars, syndicate number; clinic interior photos. **81 MB** page (uncompressed video/images) — the anti-pattern of luxury done wrong. |
| 20 ★ | Dr. Wafaa Awad | https://www.drwafaaawad.com/ | derma doctor (Maadi) | yes | `wafaaawad` | Off-white + gold pill CTA, *Cormorant Garamond* 96/400 + *Jost*; hero split: big serif title left, stock skincare model right; **real doctor portrait** in "About"; testimonials in italics on navy. Doctor-led. |
| 21 ★ | Dr. Lamiaa Abdel Wadoud (Jasmin Clinic) | https://www.jasmin-clinic.com/ | derma doctor (90th St, New Cairo) | yes | `jasmin` | Arabic, **Cairo 900**; hero = doctor photo inside a dark-green rounded panel + «احجزي موعدك أونلاين»; numbers; services as stock-photo cards; **offers as Instagram flyers** (Botox 2900 LE ~~4000~~, "Happy New Year 50%"). 14 tel links. |
| 22 ★ | Dr. Maha Samir — Misr Laser Center | https://dr-maha-samir.org/ | laser / derma doctor (3 branches) | yes | `mahasamir` | Dark espresso hero "Meet Dr. Maha Samir", *Playfair Display*; framed photo of the doctor in her clinic; 15+ / 3 branches / 20+ procedures. 15.5 MB. |
| 23 | Magenta Clinique | https://www.magentaclinique.com/ar | derma (New Cairo) | yes | `magenta` | Magenta brand everywhere; motion-blur hero video; 12 service tiles with **pink-tinted photos**; YouTube shorts block "فاتنا على اليوتيوب". Inter for Arabic (falls back to system Arabic). |
| 24 | Flawless Clinic | https://www.flawless-clinic.com/ | derma / plastic | yes | `flawless` | Wix; 100 px script title over a face close-up; turquoise/lavender colour-block grid of treatments; decorative watercolour brush art. Dated. |
| 25 | Search sources (lists of more derma clinics: Yellow Pages, Vezeeta, ekshef, misrconnect) | see Sources | directory | — | — | Most smaller derma clinics have **no website** — only Facebook/Instagram + Vezeeta. |

### 1.4 Egypt — fertility, eye, other specialties

| # | Name | URL | Category | V | Shot | Three observations |
| --- | --- | --- | --- | --- | --- | --- |
| 26 ★ | Sunrise Fertility Center | https://www.sunrisefertility.com/ar/ | IVF | yes | `sunrise` | Arabic, *Almarai* + *Lateef* body (!); carousel of OR photos with Arabic overlay; pregnant-woman cut-out stock; "first in Egypt" claims; Divi theme; 10.6 MB. |
| 27 ★ | Dr. Ashraf Sabry — ICSI page | https://drashrafsabry.com/ivf-icsi-ar/ | IVF doctor | yes | `ashrafsabry` | Service page = long **SEO article** (what is ICSI, steps, who needs it); Cairo 800; WhatsApp pill «احجزي على الواتس» in the header; no booking UI. |
| 28 ★ | El Nada Medical (IVF) | https://elnada-medical.com/ | IVF (Nasr City, Banha) | yes | `elnada` | Hero = **stat cards over a photo**: 30+ years, 70% ICSI success, 2 branches, 100% … ; huge wordmark mid-page; Almarai; orange CTA. |
| 29 ★ | Watany Eye Hospitals | https://watanyeyehospitals.com/ | eye / LASIK hospital | yes | `watany` | English-first dark navy, close-up eye photo, *Fraunces* headline + cyan italic accent; floating WhatsApp (Egypt / International) buttons; counters (149 professionals, 990.9K patients); LASIK guide page lists **prices in USD** for international patients. |
| 30 | Roayah Vision Correction | https://roayah.com/ | LASIK | **no** | `roayah` | Domain is parked/for sale (GoDaddy); headless load got "Access Denied". Excluded. |
| 31 | Magrabi Egypt | https://www.magrabi.com.eg/ | eye | **no** | — | TLS handshake failure from this network. Not studied. |
| 32 | Hair Egypt (Dr. Shady El-Maghraby) | https://hairegypt.net/ | hair transplant | **no** | — | Proxy CONNECT 502 (host unreachable from here). Hair-transplant clinics otherwise found only on directories. |
| 33 | Physiotherapy (Physioactive, Liberty, German Center…) | via WhatClinic / misrconnect | physio | — | — | Search in Arabic and English found **no own websites** for Cairo physio centres — they live on directories, Facebook and Vezeeta. Pediatrics: same (Vezeeta + Yellow Pages). This is a market gap our builder fills. |

### 1.5 Egypt — booking platforms and offer marketplaces

| # | Name | URL | Category | V | Shot | Three observations |
| --- | --- | --- | --- | --- | --- | --- |
| 34 ★ | Vezeeta | https://www.vezeeta.com/ar | booking platform | yes | `vezeeta` | Search-first hero (specialty · city · area · doctor name); **doctor cards with real portraits + rating + fee**; *TheSans* (licensed); red search button; "Shamel" discount plan banner. This is the baseline every Egyptian patient knows. |
| 35 ★ | Vezeeta Offers — laser | https://www.vezeeta.com/ar/offers/الليزر | offers marketplace | yes | `vezeeta_offers` | Grid of offer cards: photo · red **«خصم 40%»** badge · title · ★★★★★ (reviews) · ~~old price~~ · **new price in bold** · «احجز» button. Filters: price slider, area, sort. The visual grammar of an Egyptian medical offer. |
| 36 | Waffarha | https://waffarha.com/ar | deals | yes | — (landing redirect) | Clinic coupons with % off and expiry dates (search results quoted Iglo Clinique, Luminosa). |
| 37 | Altibbi | https://altibbi.com/ | MENA telehealth / content | yes | `altibbi` | Tajawal; content-portal layout; green «تحدث مع طبيب» chat pill; subscription price cards. |

### 1.6 Meta Ad Library (EG, active ads, searched 2026-12-03)

| Query | Active ads (est.) | What the creatives say (link titles) | Destination pattern |
| --- | --- | --- | --- |
| «تبييض الأسنان» | 759 | «تبييض + تنظيف وتلميع بـ 3,000 ج.م», «اسأل عن عروض التبييض في ROX», «دردش معنا», «Natural E-max veneers 💎» | Most have **no landing title** or «دردش معنا / Chat on Messenger»: click-to-WhatsApp / Messenger, not a website. |
| «ليزر إزالة الشعر» | 485 | «3 جلسات ليزر بـ 900 جنيه \| دردش معنا», «عروض علي الليزر في سيري الليان», «نعومة تستاهليها… ابعتيلنا واحجزي جلستك! 💌» | Same: messaging first; a few go to `fb.me` or a site. |
| «زراعة الأسنان تقسيط» | 73 | «خصم 50% على الزراعة، والباقي تقسيط بدون فوايد», «ازرع أسنانك دلوقتي بالتقسيط», «اسأل عن التقسيط المتاح» | **Price + installments** is the headline. |

Advertisers are overwhelmingly single-doctor pages («عيادة د. …», «مركز د. …») and small centres, not the big chains.
Ad snapshots (`facebook.com/ads/library/?id=…`) need a Facebook session and were not opened.

### 1.7 Gulf and international (contrast)

| # | Name | URL | Category | V | Shot | Three observations |
| --- | --- | --- | --- | --- | --- | --- |
| 38 ★ | Cleveland Clinic Abu Dhabi | https://www.clevelandclinicabudhabi.ae/ | UAE hospital | yes | `ccad` | Real patient-doctor photo; four **task tiles** overlapping the hero (Refer a patient · Find a doctor · International · Health library); action row «Whatsapp · 800 8 2223 · Request an appointment»; **insurance logo grid**; Noto Kufi Arabic for AR. Calm, systematic, 1.6 MB. |
| 39 ★ | Mediclinic Middle East | https://www.mediclinic.ae/en | UAE hospital group | yes | `mediclinic` | "I am a patient ▾" intent chips (I have symptoms / looking for a hospital / health check-up / insurance help); **facility map** with list by emirate; *Metropolis* uppercase hero. |
| 40 ★ | Drs. Nicolas & Asp | https://www.nicolasandasp.com/ | UAE dental group | yes | `nicolasasp` | Family photo full-bleed, condensed uppercase "LEADING DENTAL CARE PROVIDER — SINCE 1991"; red trust band (Since 1991 · 40+ dentists · 4 centres · ACHSI accredited); **clinic cards with Google rating per branch**. Header: phone · «Book your appointment» · WhatsApp icons. |
| 41 | King's College Hospital Dubai | https://kingscollegehospitaldubai.com/ | UAE hospital | yes | `kch_dubai` | Seasonal campaign carousel ("Unwrap your winter offers") as hero; serif small caps nav; consent modal; 15.7 MB. |
| 42 | Dr. Sulaiman Al Habib (HMG) | https://hmg.com/ | KSA hospital group | **no** | `hmg` | WAF "Request Rejected" for headless browser and WebFetch. Not studied. |
| 43 ★ | Tend | https://www.hellotend.com/ | US dental startup | yes | `tend` | Serif *Nantes* + *Founders Grotesk*; **real patients cut into rounded/arched masks** left and right of a centred headline; service chips; "Over 8,000 five-star reviews"; location list + map. Warm, human, specific ("no judgment, ever"). |
| 44 ★ | One Medical | https://www.onemedical.com/ | US primary care | yes | `onemedical` | *GT Super Display* serif headline, generous whitespace, a single thin circle line as decoration, editorial photo cards; mobile full-screen menu. |
| 45 ★ | Ever/Body | https://www.everbody.com/ | US cosmetic derma | yes | `everbody` | Wide-spaced wordmark, *Lora* + *Manrope*, 20 %-off first-visit card inside the hero, "I'm interested in treatments for" concern chips → treatment photos. |
| 46 ★ | Parsley Health | https://www.parsleyhealth.com/ | US health startup | yes | `parsley` | *Teodor* light serif 64/300 on a deep green photo; "Verify insurance" as primary CTA; outline icon row (Insurance accepted · Board-certified · Telehealth · HSA/FSA). 1.2 MB. |
| 47 | Skin Laundry | https://www.skinlaundry.com/ | US laser-facial chain | partly | `skinlaundry` | Bot loader blanked the capture; facts read: *Apris* 300 headline, gift-card promo hero. |

### 1.8 Design sources (what "modern" means now)

| # | Source | URL | V | Shot | What it shows |
| --- | --- | --- | --- | --- | --- |
| 48 | Framer Marketplace — Medical | https://www.framer.com/marketplace/templates/category/medical/ | yes | `framer_tpl` | Dark gallery; "Your smile deserves more" serif hero templates, 3D tooth renders, big type. |
| 49 | Webflow — Medical templates | https://webflow.com/templates/category/medical-websites | yes | `webflow_tpl` | 70+ templates: editorial serif + photography, beige/ivory backgrounds, generous whitespace, price US$49–129. |
| 50 | One Page Love — Medical | https://onepagelove.com/tag/medical | yes | `onepagelove` | 29 curated single pages: big statements, data figures as typography, one bold colour block. |
| 51 | Dribbble — "clinic website" | https://dribbble.com/search/clinic-website | yes | `dribbble` | Concept shots: cut-out smiles, 3D teeth, pastel blobs — the *template* look that real top clinics avoid. |
| 52 | Awwwards — Health | https://www.awwwards.com/websites/health/ | **no** | — | Connection reset through the proxy (blocked). |
| 53 | ThemeForest health themes / Lapa Ninja health | themeforest.net, lapa.ninja | **no** | — | HTTP 403 to headless clients. |

**Blocked or unreachable hosts** (not bypassed): awwwards.com (reset/502), hmg.com (WAF), magrabi.com.eg (TLS failure),
hairegypt.net (502), themeforest.net and lapa.ninja (403), unsplash.com pages (401), pexels.com pages (403),
godly.website (502). Parked: roayah.com, nilebadrawi.com. Wrong owner: sghegypt.com.

Count: 53 rows, 41 sites verified and captured, **28 studied in depth (★)**.

---

## 2. What the best ones do (recurring patterns)

Ranked by how often they appear among the strongest sites (Capital, NeoDerma, RICCI, Wafaa Awad, Perla, Dental 360,
Cosmo, CCAD, Nicolas & Asp, Tend, Ever/Body, Parsley).

1. **One idea per screen, said big.** H1s are 3–8 words, set at 56–122 px desktop (Capital 56, Cosmo 72, NeoDerma 66,
   Wafaa 96, ZAT 122, Perla 96, Tend 63), often split over 2–3 lines with *one* word or line in the accent colour
   («على طبيعتك.» in gold, «بتحكي عنك» in blue, *Real Results* in italic). No eyebrow-badge + title + lead +
   two-buttons + stat-card stack all at once.
2. **Real photography, art-directed.** The doctor, the team, the reception, a treatment in progress — graded to the
   palette (warm and desaturated for derma/editorial, monochrome + gold for luxury dental, cool for hospitals). Photos
   are *framed* (arch masks, generous radius, thin borders, polaroid-like card) or *full-bleed* with a directional
   gradient so text sits on a quiet side. No illustrations except on platforms (Vezeeta).
3. **A typographic voice.** The premium sites pair a **display face with character** (serif or light grotesk) with a
   neutral body: Sentient + Hanken (NeoDerma), Fraunces + Poppins (RICCI), Cormorant + Jost (Wafaa), Nantes + Founders
   (Tend), Montreal (Capital), Teodor + Euclid (Parsley). In Arabic the good ones use one weight family consistently
   (Tajawal at Cosmo, Noto Kufi at Dental 360); the weak ones use Cairo 400 for everything.
4. **Neutral surfaces, one accent.** Ivory / bone / off-white or near-black backgrounds; the brand colour used for the
   CTA, one word in the H1, and thin rules — not for section fills. Gold/champagne dominates premium Egyptian aesthetics
   (Capital, RICCI, Perla, Wafaa, Guarantee, ZAT-teal is the exception).
5. **Hairlines over boxes.** Numbers rows divided by 1 px rules (NeoDerma, Wafaa, Capital), service lists as rows with
   rules (NeoDerma), credentials as ruled lists. Cards exist, but with photos inside — never icon-in-tinted-circle +
   title + 2 lines repeated nine times.
6. **Asymmetry and overlap.** Text block on the start side, image on the end side, a small card overlapping the
   image's edge (Cosmo's stat chips, RICCI's orbit chips, CCAD's task tiles overlapping the hero photo). Sections
   alternate width and alignment; centred text is reserved for one statement per page.
7. **Doctor-led trust, with names.** Doctor portrait + name + title + years + university/syndicate (Perla, Wafaa,
   Maha Samir, Jasmin, Smart Dental, Vezeeta). In Egypt the doctor *is* the brand: many ad pages are named
   «عيادة د. …».
8. **Proof as numbers + Google.** "4.9 from 1,300+ Google reviews" next to the CTA (RICCI, Cosmo, Tend, Nicolas & Asp
   per branch), years since founding, patients treated, branches. Accreditations / insurance logos in a calm grid
   (CCAD, Nicolas & Asp).
9. **WhatsApp is the primary CTA in Egypt.** RICCI's main button is «Chat on WhatsApp»; Capital, Cosmo, Dental 360,
   Perla, Jasmin, NeoDerma all keep WhatsApp one tap away (floating or in a sticky bar). Hotlines (5-digit short codes
   15723, 16329, 17647, 19993) sit next to it. Booking forms are rare and short; Vezeeta-style slot pickers exist only
   on platforms and the big hospitals.
10. **Phone first.** The best phone layouts: H1 within the first screen, two full-width buttons (call / WhatsApp), a
    **fixed bottom action bar** (Capital: اتصل · واتساب · اختار نوع كشفك; Cosmo: واتساب · اتصل الآن), stacked cards,
    horizontal snap carousels for doctors and treatments.
11. **Prices and installments are shown, not hidden** — on offer pages and on dental/derma home pages: price tables
    (Dent Pro), "from" prices (Watany in USD for tourists), payment methods (InstaPay, valU, banks), installment
    messages (First Dental "up to 5 years"; ads "الباقي تقسيط بدون فوايد").
12. **Branches and districts are a headline fact.** «في 3 فروع بالقاهرة والجيزة» (Capital's title), «Madinaty & El
    Rehab» (ZAT), branch cards with ratings and maps (Nicolas & Asp, Mediclinic map, Tend map + list).

## 3. What the weak ones do (anti-patterns)

- **Logo as hero** (Cleopatra) or **ad creative as hero** (Alameda, KCH) — the page says nothing.
- **Pop-up pile-up**: cookie sheet + chat bot + WhatsApp bubble + installments modal all over the first screen
  (First Dental, Dental 360, Asnan KB, Cleopatra). On a 390 px screen the content is invisible.
- **Stock 3D organs / glossy cut-outs / pregnant-woman cut-out** (Cleopatra, Sunrise, Dribbble concepts).
- **Script fonts and decorative brushes** (Flawless, Guarantee's *Dancing Script*, ZAT's *Allura*) — read as wedding
  invitations.
- **One font weight for everything** (Cleopatra: *cairo-regular* only, headings at 300).
- **Counters that never count** ("0+", Alameda) and **JS reveal that leaves blank screens** (Cosmo below the fold).
- **Article as landing page** (Professors' offer, Ashraf Sabry's ICSI page): the offer is buried in prose.
- **Weight**: Perla 81 MB, Maha Samir 15.5 MB, ZAT 13.8 MB, Capital 10.8 MB — luxury done with uncompressed video.
- **English-only for an Arabic audience** (NeoDerma, ZAT, Wafaa Awad, RICCI) — premium, but Arabic is an afterthought;
  this is an *opening* for us: nobody in Cairo does premium **Arabic-first** well yet.
- **Broken pages from big brands** (Andalusia "homepage error!", parked domains of known hospitals).

## 4. Diagnosis: why our output reads as basic / AI-made

Looking at `builder-v2/v2-dental-desktop.png`, `v2-general-*`, `v2-landing_offer-*` and the 50-design contact sheet
(`builder-v2-lib/library-contact-sheet.png`) side by side with the references:

| # | Visual cause in our output | Where it comes from (code) | What the best sites do instead |
| --- | --- | --- | --- |
| 1 | **Saturated brand gradient hero** (blue→cyan 135°) with white text and a translucent "glass" stats box — the single most "template" signal. | `GRAD("primary","accent",140)` in `library/index.ts` heroes, `.glass`, `.glow` classes, `st-classic` hero gradient in `css.ts`. | Neutral surface or a real photo; the brand colour appears on one word and the button. |
| 2 | **Everything centred**: eyebrow pill → centred H2 → centred grid, section after section. | `head()` helper in `library/dsl.ts` centres; most designs use `align:"center"`. | Start-aligned headings, split headers (title start, intro end), one centred statement per page. |
| 3 | **Icon-in-tinted-circle cards in 3- and 4-column grids** (services, "why us", steps) — 9 identical boxes with a tooth glyph and a price. | `card()` helper, `services_cards`, `features_icons`, v1 `.svc` / `.card` styles. | Ruled lists with numbers, bento with one feature tile, photo cards, prices typeset as numbers. |
| 4 | **Cartoon placeholders** (smiling tooth, bear, doctor avatar line-art, dental chair drawing). They make every design look like a children's app and nobody replaces them. | `samples.ts` (`smile`, `kids`, `doctor`, `physio`, `skin`, `before/after` illustrations). | Real photos; when none exist, typographic or abstract art plates (see art-direction § 6). |
| 5 | **Doctor = circle with an initial** on a coloured disc, centred, in a box. | v1 doctor card (`.doc`, `st-bold .doc`). | 4:5 portrait, name in the display face, credentials line, rating chip, next available slot. |
| 6 | **System fonts or one Arabic weight**; headings at 700 in the same face as body; no display face, no Latin pairing, no numerals style. | `FONTS` = system stacks; `WEB_FONTS` only 400/700 of Cairo, Tajawal, Plex, Almarai. | A display face for headings (Naskh, Readex, Alexandria…) + a text face, tabular numerals, Latin pairing. |
| 7 | **Same rhythm everywhere**: every section `pt/pb` ≈ 64–96 px, same max width, same card radius and shadow; nothing breaks the grid. | `.sc` padding clamp, single `--r2`, SHADOW scale used uniformly. | Rhythm changes: dense trust strip (32 px) → airy statement (160 px) → full-bleed photo; overlap and bleed. |
| 8 | **Pastel tint fills** behind alternate sections (`--soft`) and inside every card; low contrast; looks washed. | `st-classic main>.sec:nth-child(even)` soft background; `bs-soft` buttons. | White/ivory with hairlines; one dark section for contrast (footer or a statement band). |
| 9 | **Generic copy blocks**: «تجربة مريحة من أول مكالمة», «من التنظيف للزراعة والتقويم» — fine words, but no numbers, no names, no districts, no prices next to the CTA. | AI prompt and library placeholder texts. | Specific claims: "4.9 من 1,240 تقييم", "12 شهر تقسيط", "التجمع الخامس والشيخ زايد", the doctor's name. |
| 10 | **Map placeholder = grey box with a pin**, hours as a table repeated per branch. | `contact_map_hours`, branches widget. | Branch cards (district, rating, "open now", directions) + one map; hours collapsed. |
| 11 | **Phone**: stacked centred blocks; the fixed dock is there but styled as a plain card strip of three equal buttons; nothing is composed for the phone (no snap carousels, H1 pushed down by eyebrow + stats). | `.dock` in `css.ts` (on by default via `render2.ts`), designs authored desktop-first with generic phone overrides. | Fixed bar with call · WhatsApp · book; H1 + CTA in the first 844 px; snap carousels. |
| 12 | **Decoration without meaning**: dot/grid patterns, glows, blurred blobs, wave dividers. | `dots`, `grid`, `glow`, `split` classes. | Grain, hairlines, arches, numbers — decoration that is typographic or photographic. |

In one line: **our pages are assembled from the components every AI template uses, in the order every AI template
uses, with nothing specific to the clinic in the first screen.** The fix is not "more effects"; it is fewer, better
decisions: a typographic voice, real or honest imagery, neutral surfaces, asymmetric composition, and Egyptian
conversion devices (WhatsApp, prices, installments, branches, the doctor's name) designed as first-class components.

## 5. What Egyptian clinics specifically need

1. **Arabic-first typography that looks premium.** Cairo/Tajawal at 400/700 read as "default Egyptian site". Premium
   Arabic needs a display face (Naskh for editorial, Readex/Alexandria/Noto Kufi for modern, El Messiri/Reem Kufi for
   ornament) + a text face with 300–600 weights (IBM Plex Sans Arabic). Line-height 1.25–1.35 for Arabic display,
   1.7–1.8 for body. Egyptian colloquial copy («احجز كشف», «كلّمنا واتساب») is the norm and reads warmer.
2. **WhatsApp-first conversion.** Primary or co-primary CTA; prefilled message per page/service
   (`wa.me/20…?text=عايز أحجز تبييض`); visible on phone at all times; "ابعت صورة ابتسامتك" for cosmetic dentistry.
   Ads mostly go straight to WhatsApp/Messenger — the site must look as good as the chat is fast.
3. **Doctor-led trust.** Doctor name and face in the first screen for single-doctor clinics; credentials (university,
   fellowship, syndicate membership), years, rating per doctor; video of the doctor talking (YouTube/Reels).
4. **Offers with prices and installments.** "From" prices, crossed-out old price, % badge, sessions count, validity
   date, payment partners (valU, Contact, banks, InstaPay), "تقسيط بدون فوائد". Must be designed tastefully (see the
   offer component) — today Egyptian offers are Instagram flyers pasted as images.
5. **Branches, districts and maps.** District names in the hero copy; branch cards with "open now", phone per branch,
   Google rating per branch, directions; hotline short codes.
6. **Insurance and companies.** Insurance and corporate contracts (AXA, Allianz, MetLife, GlobeMed, MedNet… — names are
   examples, logos must be the clinic's own permission) as a calm logo grid; "بنتعامل مع X شركة".
7. **Before/after** for dental and derma — with consent, side-by-side or slider, labelled قبل / بعد, never stretched.
8. **Speed on mid-range Android over 4G**: < 1.5 MB first load, fonts subset, images AVIF/WebP with sizes; the luxury
   look must not cost 10–80 MB like Capital/Perla/ZAT.
9. **Bilingual where needed** (expat and medical-tourism patients): EN toggle, Latin pairing per theme.
10. **Honesty rules**: no stock person presented as "our doctor"; before/after only from the clinic; prices "starting
    from"; claims like «رقم ١ في مصر» are common but risky — the builder should not generate them.

## Sources

Search result pages and directories used to find sites: [misrconnect — best dental clinic Cairo](https://misrconnect.com/tags/11464),
[WhatClinic dentists Cairo](https://www.whatclinic.com/dentists/egypt/cairo), [WhatClinic LASIK Cairo](https://www.whatclinic.com/laser-eye/egypt/cairo/lasik),
[WhatClinic fertility Cairo](https://www.whatclinic.com/fertility/egypt/cairo), [WhatClinic hair transplant Cairo](https://www.whatclinic.com/hair-loss/egypt/cairo/hair-transplant),
[WhatClinic physiotherapy Cairo](https://www.whatclinic.com/physiotherapy/egypt/cairo), [Vaidam — hospitals in Cairo](https://www.vaidam.com/hospitals/egypt/cairo),
[Yellow Pages Egypt — skin clinic](https://yellowpages.com.eg/ar/keyword/Skin-Clinic), [Vezeeta offers — whitening](https://www.vezeeta.com/ar/offers/%D8%B5%D8%AD%D8%A9-%D8%A7%D9%84%D8%A7%D8%B3%D9%86%D8%A7%D9%86/%D8%AA%D8%A8%D9%8A%D9%8A%D8%B6),
[Waffarha laser offer](https://waffarha.com/en/Up-to-38-off-o-9410), [sehasky — 20 ICSI centres Cairo](https://www.sehasky.com/),
[ISHRS — Dr. Shady El-Maghraby](https://ishrs.org/doctor/51178/), [Meta Ad Library](https://www.facebook.com/ads/library/) (via the Ads Library API).
Clinic URLs are in the tables above.
