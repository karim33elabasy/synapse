# UI contract: Guided Steps Engine (013)

## "Next steps" on the desk

- It replaces the colleague panel and the Do now list, in the same place on the desk. On a narrow screen it is the
  panel at the end side.
- The header reads "Next steps". It shows a count, the branch chip (for members with more than one branch) and the
  Help switch.
- **Cards.**
  - A card's title gives the subject's name and context, for example "Ahmed Mahmoud · Dr Hany · No. 5".
  - The progress line reads "2 of 3".
  - Steps are listed in order. The next step is shown in full: its text, a second hint line when Help is on, one
    primary button, and "Skip" when the step is optional. Done steps collapse into a tick and a short text.
- **Single-line items** show an icon, the text and one button.
- **Order** is by urgency (FR-014), then by time. An urgent patient is first.
- **Cap.** The list shows 30 items, then "+{n} more" (which opens the full list). Long waits are grouped per doctor.
- **Closed cards** leave a muted one-line note for 10 minutes ("Card closed: the booking was cancelled").
- **Keyboard.**
  - F7 focuses the list.
  - ↑ and ↓ move between steps.
  - Enter presses the focused step's button.
  - Ctrl+Enter ticks a manual step.
  - Every button keeps its existing shortcut (F2, F3 and so on).
- **"Ask {role}" steps** are greyed. They have no button and show a hint: "Only a {role} can do this".
- **States.**
  - Empty: "Nothing to do now", with today's numbers (seen and waiting).
  - Loading: a skeleton.
  - Error: the standard error with Retry.

## Help

- The Help switch appears on the desk header and in My panel. Its label reads "Help: explain each step".
- When Help is on:
  - every `AppPageHeader` shows its `help` line under the title;
  - every `AppTextField` shows its `help` text under the field;
  - buttons show their `help` as a caption on hover or focus;
  - every step shows its hint line.
- The one-time note when Help turns off by itself reads: "Help is now off. You can turn it on any time from your
  panel." It has the actions "Keep it on" and "OK".
- The daily screens that must have full coverage (enforced by `check_ui_rules`) are:
  - `lib/features/desk/`;
  - `lib/features/patients/` (quick register, file header);
  - `lib/features/booking/`;
  - `lib/features/queue/`;
  - `lib/features/visits/`, `lib/features/room/` (hint keys only);
  - `lib/features/billing/presentation/` (collect, checkout);
  - `lib/features/cash/presentation/` (open, count, close);
  - `lib/features/guide/`.

## Save says what is missing

A disabled primary button on those screens shows `disabledReason` as a caption under it, for example "Add the phone
number to save".

## Settings › Guided steps

- It is in the Settings home under "Clinic" and in the settings search.
- It shows one card per flow. Each card has its plain description, an on/off switch (shown only when the flow can be
  turned off) and its steps with switches. Required steps show a lock and say "Always on: {reason}".
- **Numbers.** The page has four numbers, each with a description and the range shown:
  - long wait (minutes);
  - End of day warning (minutes before closing);
  - closing time (optional; empty means "from the doctors' hours");
  - offline warning (hours);
  - doctor late (minutes).
- **Preview.** The page shows what the patient arrived card will look like for this clinic, built with the engine and
  pretend values.
- **Online only.** Without the internet it says "Needs the internet. What you changed is kept." Members without
  `settings.clinic` see the page read-only.

## Room screen

The room screen keeps its own layout. Only its "Ready for next" hint uses the engine's hint key.
