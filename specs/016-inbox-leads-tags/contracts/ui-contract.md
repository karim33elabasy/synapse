# UI Contract: 016

Binding rules for every screen here (`docs/DESIGN_SYSTEM.md`):
- built only from `App*` components and tokens; a missing component is added to `lib/core/widgets` and to the
  gallery first (the list is at the end);
- light and dark, Arabic (Egyptian, Egyptian male, Gulf) and English, RTL and LTR;
- checked at 1366, 1024 and 800 wide; touch targets of 48 on a tablet;
- the five data states; keyboard only; a local action answers within 100 ms with no spinner;
- nothing that assumes dentistry: specialties and services come from the clinic's own lists;
- every setting has an `AppDescription` and an `AppInfoTip` (the help rule).

**Before any screen is coded, an HTML mock-up of the Inbox (light, dark, Arabic, English) is shown to the owner for
approval.** What "premium" means here: calm surfaces, one accent, generous spacing on the 4-point grid, tabular
numbers, motion only when something changes, and no decoration.

## Rail

| Tab | Who sees it | Badge | Opens |
|---|---|---|---|
| **Inbox** (الرسائل), after Queue | `inbox.view` | conversations waiting for a reply | `/inbox` |

Tags and thresholds live under Settings; ready lists live in Patients.

## /inbox

Three panes at 1600 and up (list 340 · thread · person 340). From 1280 to 1599, including the 1366 reception PC, two
panes: the person pane opens as an overlay from **Details** in the thread header, so the thread keeps about 700 of
width. One pane at a time below 900 (list → thread, with Back). (Changed after the mock-up: at 1366 three panes left
the thread too narrow.)

```text
┌────────────── 360 ──────────────┬──────────── flexible ────────────┬───── 360 ─────┐
│ Search            [filters ▾]   │ Sara Ibrahim · 🔴 Hot · ✔ WhatsApp│ Person        │
│ ─ Waiting (4) ─ All ─ Mine ─    │ From ad: "Implants offer"         │ temperature   │
│ ● Sara Ibrahim        12:41  2  │ ⏱ Reply free for 5 h 12 m         │ tags          │
│   "السعر كام؟"  🔴 ⏱ 5 h        │ ─────────────────────────────────  │ journeys      │
│ ○ +20 100 123 4567    11:02     │            [their bubble]         │ last visits   │
│   "Hello"  ❔  waiting 38 m      │ [our bubble ✓✓ read]              │ quick actions │
│ …                               │ ─────────────────────────────────  │               │
│                                 │ Type a reply…            [Send ⏎] │               │
└─────────────────────────────────┴───────────────────────────────────┴───────────────┘
```

### Conversation list (`AppConversationTile`, 72 high; 80 on touch)

- **Line 1:** avatar (initials, tinted from the name), name or the number when unknown (`AppPhoneText`, always
  left-to-right), time of the last message (`AppDateText`: time today, day name this week, date before), unread
  count pill.
- **Line 2:** last message, one line, muted; a direction mark for our own; media as a word with an icon ("Photo",
  "Voice note"); then the temperature chip and one window chip.
- **States:** default, hover (`surfaceSunken`), selected (`primarySoft` with a 3 px `primary` bar on the start
  side), unread (name in `bodyStrong`).
- **Tabs (`AppTabs`):** Waiting (count) · All · Mine (ones I answered last).
- **Order:** Waiting by longest wait first; All by latest message. A row that changes place moves over 200 ms; a
  new row fades in and never shifts the row under the pointer.
- **Search:** name, number, text of the last message. **Filters (`AppSideSheet` 480):** temperature, tags (the
  picker below), source (ad, direct), WhatsApp state, has no person yet.
- **Paging:** 50 rows, more on scroll.
- **Five states:** skeleton rows · empty first use ("Messages to the clinic's WhatsApp appear here", with "How to
  connect" for a member who may, and a plain sentence for others) · empty filter ("No conversations match") ·
  data · error with retry.

### Thread

- **Header:** name (opens the profile), temperature chip, WhatsApp state chip, the ad line when there is one
  ("From ad: <headline>", muted, with the info tip "Meta sent this with the first message"), and the window strip.
- **Window strip (`AppWindowChip`):**
  - reply window open: "You can reply freely for 5 h 12 m" (`info` soft);
  - under one hour: `warning` soft;
  - closed: "The free reply window has closed. Send by hand, or wait for the person to write" (neutral), and the
    composer is replaced by the **Send by hand** button;
  - free entry window: "Messages are free for 2 d 4 h" (`success` soft), shown beside the first.
  It counts down by the minute, without animation.
- **Bubbles (`AppMessageBubble`):**
  - theirs on the start side on `surface` with a border; ours on the end side on `primarySoft`; max width 560;
    radius `r12`; 8 between bubbles of one sender, 16 between senders;
  - text is selectable; Arabic and English each take their own direction;
  - under ours: time and state (`AppMessageState`): a clock for queued, one tick for sent, two ticks for delivered,
    two `primary` ticks with the word "Read" for read, a `danger` mark with a plain reason and **Send again** for
    failed. The word is always there for screen readers; colour is never the only signal;
  - a message sent by hand carries the label "Sent by hand" and no ticks;
  - media: a tile with the kind, size and **Open**. It loads on request; after 7 days "No longer available";
  - day separators as centred `caption`; a new message from sync fades in (200 ms) and the view follows only when
    it was already at the bottom, otherwise a "New messages ↓" pill appears.
- **Blocking questions**, pinned above the composer as an `AppBanner` that cannot be closed:
  - "Is 0100 123 4567 this person's number?" **Yes** / **No**;
  - "This number belongs to several people. Who is writing?" with the people as buttons and **Someone new**.
- **Composer:** multiline `AppTextField`, grows to 6 lines; **Enter** sends, **Shift+Enter** adds a line; a counter
  appears past 3,500 of 4,096. Offline: the field is disabled with "Sending needs the internet" and the sync dot's
  wording; typed text is kept as a draft per conversation.
- **Older messages:** "Load earlier messages" at the top (online only; offline it says so).

### Person pane

- **Unknown person:** number, "New lead", **Register as patient** (the existing sheet, prefilled) and **Link to an
  existing patient** (search).
- **Known:** `AppPersonTile`, temperature with its reason in one line ("Replied within 10 minutes"), tags
  (`AppTagChip`, clinic's first, "+" opens the picker), journeys (subject and stage; "+ New"), last visit and next
  appointment, **Book** (F3), **Open profile**, **Do not message** switch with a reason dialog.

### Keyboard

| Key | Does |
|---|---|
| `Ctrl+I` | Open the Inbox |
| `↑` `↓`, `Enter` | Move in the list, open |
| `Ctrl+↑` `Ctrl+↓` | Previous or next conversation while typing |
| `Enter` / `Shift+Enter` | Send / new line |
| `F3` | Book for this person |
| `Ctrl+T` | Add a tag |
| `Esc` | Close a sheet; from the thread on a narrow window, back to the list |

## Profile (existing screen, additions)

- **Header:** temperature chip beside the name; WhatsApp state chip beside the phone with a menu (Confirmed, Has
  no WhatsApp, Not sure).
- **Section "Messages":** the last three messages and **Open conversation**; **Send by hand**.
- **Section "Tags":** the chips replace the old flags (same place, same look).
- **Section "Journeys":** list with stage; **+ New**.
- **Section "Came from":** the first ad (headline, date) or "Direct message" / "Walk-in".
- **Switch "Do not message"** with `AppDescription`: "No system message is sent to this person or to anyone
  sharing their number."

## Patients list (existing screen, additions)

- A temperature column and filter; the tag filter with "has all / has any / has none".
- **Ready lists** as saved views: Hot today · Reads but does not answer · Cannot be reached.
- Sort "Hottest first".

## Register patient sheet (existing, additions)

- Same phone as a lead: an `AppBanner` (info): "This person wrote to the clinic on WhatsApp on 12 Nov. They will be
  linked." No action needed.
- No phone match, similar names: "Is this the same person?" with up to three `AppPersonTile` rows (name, number,
  when they wrote) and **Yes, link** / **No**.

## Desk "Do now" (existing list, new kinds)

| Kind | Line | Buttons |
|---|---|---|
| Reply | "Sara Ibrahim has waited 38 minutes for a reply" | **Open** |
| Hot lead | "Hot lead: call Sara within the hour" | **Call done…** (outcomes) · **Open** |
| Confirm number | "Is 0100… Omar's number?" | **Yes** · **No** |
| Window closing | "Free messages to Sara end in 5 hours" | **Open** |
| Update number | "Messages do not reach Mona. Update her number" | **Open profile** · **Has no WhatsApp** |
| Send by hand | "Send this message to Ali" (text preview) | **Open in WhatsApp** → then **Sent** · **Has no WhatsApp** |

Outcomes sheet (`AppDialog`, chips): Booked · Reached · No answer · Not interested · Wrong number, plus a note.
Order in the list: Reply and Hot lead rank just below money and arrivals; one line per reason; a line leaves by
itself when its reason ends.

## Settings › Messages (new)

- **Connection** (everyone with `settings.clinic` sees; only the Synapse team edits): state chip, number, quality,
  daily limit, free service messages used this month, token expiry, **Send a test**, **Refresh**. Not connected:
  an empty state that says the Synapse team connects it, with the contact line.
- **Reply limit** (minutes before a waiting message becomes a task) and **Manual messages a day**.
- **Notices:** my own switch "Tell me about new messages" (bell, Windows notice).

## Settings › Tags (new; `tags.manage`)

- `AppTable`: colour dot, name (English and Arabic), specialty, kind chip, people count, archived.
- **Add / edit** (`AppSideSheet` 480): English name, Arabic name (optional), description in both, colour (the
  eight tokens), specialty (the clinic's departments) and sub-specialty, kind (Normal, Temporary with days, While
  a lead). System and computed tags are listed read-only with "What adds it".
- **Archive** asks for confirmation and names the tag.
- **Tag picker (`AppTagPicker`):** type to search in both languages, grouped by specialty, clinic's tags first,
  recently used on top, Enter adds; "temporary" asks for the days.

## Settings › Temperature (new; `tags.manage`)

The five thresholds as number fields with an `AppDescription` each and a live count: "With these numbers: 14 hot,
61 warm, 230 cold". **Back to defaults**.

## Sign-in screen (addition)

A quiet link "Synapse team" → e-mail, passcode, then the clinic to enter. Wrong passcode: plain message; locked:
"Try again in 15 minutes". Nothing is added to the quick sign-in list.

## Remote switch and lowest version

- A switched-off feature: its rail tab and screens are replaced by an `AppEmptyState`: "This part is paused for
  maintenance" with the message from the dashboard.
- Too old a version: a blocking screen online ("Update Synapse to continue", with the Store button); offline the
  daily work continues and an `AppBanner` says an update is waiting.

## Notices

- Bell: "New message from Sara Ibrahim" with the first words; opens the conversation.
- Windows notice: the same; clicking it opens the app on that conversation.
- Several at once collapse into "5 new messages".

## New shared components (gallery first)

| Component | Notes |
|---|---|
| `AppConversationTile` | the list row above |
| `AppMessageBubble`, `AppMessageState` | bubble; state ticks with a word |
| `AppWindowChip` | countdown strip and chip; tones `info`, `warning`, `success`, neutral |
| `AppTemperatureChip` | word + icon + tone: Hot (`danger` soft, flame) · Warm (`warning` soft) · Cold (`info` soft) · Not interested (neutral, struck icon) · Cannot be reached (neutral) · Not yet (neutral, clock) |
| `AppTagChip`, `AppTagPicker` | chip in the eight department hues; the picker above |
| `AppThreePane` | the 360 · flexible · 360 layout that folds by window class |

Golden pictures: each new component in light and dark, Arabic and English (the existing rule for core
components). No screen goldens beyond the Inbox at 1366.
