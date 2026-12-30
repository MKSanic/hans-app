# `hans` --- UI Design Handoff

**Document purpose:** Capture the UI and interaction decisions made for
the `hans` iOS app.\
**Project name:** `hans` (always lowercase).\
**Status:** The Record and Overview screens are built and in use (version
0.7.0). Sections 8 and 9 say what to check and what is still open.

------------------------------------------------------------------------

## 1. Product and implementation context

`hans` is a native iOS app intended to grow gradually into a personal
operating system for selected parts of everyday life.

The original product handoff remains the source of truth for the broader
product vision, technical direction, finance rules, and future phases.
This document supplements it with the UI decisions made during the
design discussion.

Key constraints:

-   Native iOS app using SwiftUI.
-   The app owns its underlying data.
-   Local-first and useful offline.
-   Totals are in SGD. Only a trip uses another currency.
-   No Apple Calendar integration; `hans` will own its own calendar and
    event data.
-   Do not build the whole product at once.
-   Keep interactions fast and low-friction.
-   Avoid guilt-driven mechanics such as streaks, punishments, and
    intrusive spending comparisons.
-   The app launches into the expenditure recorder; the dashboard is one
    tap away.

## 2. Confirmed UI direction

### 2.1 Overall visual language

The chosen direction combines:

-   **Apple's design language:** clarity, restraint, native-feeling
    controls, strong hierarchy, and generous spacing.
-   **Duolingo's interaction personality:** approachable, friendly, and
    lightly playful interactions, without copying its colour palette or
    making the app feel childish.

The user likes Duolingo's style of interaction but not its colours, and
also likes Apple's visual approach.

### 2.2 Visual preferences

| Attribute       | Decision                                      |
|-----------------|-----------------------------------------------|
| Visual language | Minimal                                       |
| Theme           | Adaptive (light and dark)                     |
| Density         | Spacious                                      |
| Personality     | Moderate --- friendly, but not overly playful |
| Navigation      | Bottom navigation                             |
| Recorder flow   | Category-first                                |
| Dashboard       | Overview-style snapshot                       |

### 2.3 Colours and icon

The user asked for blue tones in place of the original sage green. The
colours are set in `hans/Design/Theme.swift`:

| Use        | Light     | Dark      |
|------------|-----------|-----------|
| Background | `#F4F5F7` | `#22252A` |
| Surface    | `#FFFFFF` | `#2E3238` |
| Border     | `#DFE2E7` | `#3E434B` |
| Accent     | `#4A6F94` | `#9DBEDC` |
| Total: green | `#2E7D4F` | `#7CCB95` |
| Total: yellow | `#A17A00` | `#F2D05C` |
| Total: orange | `#CF5A00` | `#FF9F45` |
| Total: bright red | `#E5201B` | `#FF5449` |
| Total: dark red | `#8A1414` | `#C94040` |

-   Text on the accent must stay readable in both appearances.
-   The five total colours are also used for what's left this week, the budget
    bars and a trip's total. Green and bright red also mark the last backup, and
    red the renewal label on its last day. Apart from these, avoid bright,
    saturated colours, and avoid copying Duolingo's palette.

The app icon is a lowercase sky-blue (`#87CEEB`) "h" on black. The user
likes these colours. The stem must stand well above the arch, because an
earlier version read as an "n". The user chose it "for now", so it may
change.

### 2.4 Typography and components

-   Use the system font / SF Pro.
-   Use clear, readable headings and prominent numeric amounts.
-   Use generous whitespace.
-   Prefer subtle dividers and restrained borders over heavy card
    decoration.
-   Use rounded corners, but avoid making every control a pill.
-   Prefer familiar SF Symbols or similarly simple line icons.
-   Use small, purposeful animations and haptics where they improve
    feedback.

Do not add decorative elements merely to make the interface look busy.

------------------------------------------------------------------------

## 3. Navigation structure

Use a persistent bottom navigation bar.

The two destinations are:

1.  **Record** --- the expenditure recorder and default launch
    destination.
2.  **Overview** --- the dashboard / personal snapshot.

The recorder should remain the initial screen when the app launches. The
user should be able to reach Overview with one tap.

Screens must not imply that a feature works before it does.

------------------------------------------------------------------------

## 4. Recorder screen

### 4.1 Purpose

The recorder is the primary screen and should make the act of recording
an expense quick and obvious.

The intended flow is:

1.  Open `hans`.
2.  See the expense categories immediately.
3.  Tap a category.
4.  Enter an amount in a bottom sheet.
5.  Confirm the entry.

This is built. The expense is saved when the entry is confirmed.

### 4.2 Confirmed expense categories

The user chose this order and layout, with Food as the big button:

| Left             | Right     |
|------------------|-----------|
| Snack            | Transport |
| Groceries        | Fun       |
| Gift             | One-off   |
| Food (full width) |          |

Keep these as seven distinct categories. Do not merge Food and Snack, or
Gift and One-off.

The categories should be displayed as large, obvious, tappable controls
with a simple icon and a clear text label.

The icons are SF Symbols, set in `ExpenseCategory.swift`.

### 4.3 Recorder content hierarchy

From top to bottom:

-   A compact `hans` header, with a small plane button at the right. With no
    trip on, that button is the only sign of trips. During one it shows the
    trip, such as "Japan · ¥". It opens the trip's form.
-   The prompt "What did you spend on?"
-   The seven category buttons.
-   **Today**, with its total and expenses, newest first.
-   The 7 days before today in the same form, newest first, titled "Yesterday"
    or with its date. "Show more" adds 7 more recorded days with each tap, until
    every day is shown.
-   A clear line where one week ends and another starts, labelled with the
    week's dates. Weeks start on Monday.
-   Persistent bottom navigation.

An expense's details, if any, show under its category. A trip expense stays
under its day with a small plane, its local amount, and the SGD value below. A day's total is
green, yellow, orange, bright red or dark red, by how the week compares with
its budget (see `handoff.md`, Budget). VoiceOver reads the same in words.
Tapping the total opens a small legend: the five colours, when each applies, and
its limits in dollars.

Tapping an expense opens it for editing. Until the 3-day lock is built
(Phase 2), this works for every day. There is no calendar button; the
calendar is a later phase.

------------------------------------------------------------------------

## 5. Amount-entry interaction

### 5.1 Confirmed interaction: bottom sheet

When the user taps a category, open a **bottom sheet** over the recorder
screen.

This is the selected interaction, rather than navigating to a
full-screen amount-entry page or expanding the recorder inline.

### 5.2 Sheet contents

-   The selected category name. When editing, it is a menu for changing the
    category.
-   "Enter an amount" and a large, prominent amount display.
-   During a trip, two small buttons replace "Enter an amount": one switches
    between the trip's currency and SGD, the other between the trip and usual
    spending. The SGD value and rate show under the amount.
-   An optional "Add details" line, such as "lunch with Sam". The keypad
    hides while it is being typed, to make room for the phone's keyboard.
-   A numeric keypad. Digits fill in from the cents, so 1, 2, 5, 0 gives
    `$12.50`. Currencies without cents fill in whole, so 1, 2, 0, 0 gives
    `¥1,200`.
-   A clear primary action to add or save the expense.
-   A way to cancel, and when editing, a way to delete that asks first.

### 5.3 Interaction principles

-   Keep the selected category visible so the user knows what they are
    recording.
-   Make the amount the visual focus.
-   Make the primary action obvious.
-   Avoid unnecessary fields or extra confirmation steps.
-   Use native-feeling sheet behaviour and sensible dismissal handling.
-   Ensure the sheet works in both light and dark appearance.
-   Do not claim an expense was saved unless the save operation actually
    exists and succeeds.

------------------------------------------------------------------------

## 6. Overview / dashboard screen

### 6.1 Purpose

Overview is a one-tap destination for a compact snapshot of relevant
information. It is not the launch screen.

The broader product handoff describes a future dashboard that may bring
together:

-   Weekly budget remaining.
-   Quest completion.
-   Reward-wallet balance.
-   Upcoming reminders.
-   Upcoming events.

Do not combine unrelated metrics into an arbitrary overall score.

### 6.2 Current contents

From top to bottom:

-   The title, with the renewal countdown at its right: small and grey, such as
    "Renew in 5 days", then a solid red label under 24 hours.
-   **This week**: what's left or how much over budget, a bar, spent, budget,
    and a note when projected income is used. The amount and the bar have the
    same five colours as the day totals, and tapping the amount opens the
    legend. A marker on the bar shows how far through the week it is.
-   **Income**: for a chosen month, received income and "Projected for the
    month", which says when it is an average, and the spending share in steps
    of 5%.
-   **Trips**, hidden until there is one: each trip's dates, total in SGD, and
    what was paid in each currency. With a budget it also has the colours, the
    bar and the legend. Tapping one opens its form, which holds the optional
    budget and planned last day.
-   **Backup**, described below.

Until the budget is set up, one "Weekly budget" card asks for the projected
income instead of the first two.

Backup shows the last backup time, green if it was today and red if it was
earlier or never, "Back up now", the
daily backup folder, and "Restore from a file". If the daily backup fails, a
message appears here and the Overview tab gets a badge.

### 6.3 Later sections

The design discussion used an overview-style screen with sections/cards
for:

-   Daily quest progress.
-   Upcoming reminders and events.
-   Reward-wallet balance.

Add each one only when the feature behind it is built.

Do not display invented balances, quest progress, reminders, or events
as if they were real user data.

------------------------------------------------------------------------

## 7. Implementation boundary

Phase 0 (the skeleton), Phase 1 (recording, editing, daily totals and
backup), the weekly budget and trips are built. Do not add these until their phase in `handoff.md`:

-   Finance analytics.
-   Ledger locking and corrections.
-   Quest logic or reward calculations.
-   Reminders or notification scheduling.
-   The full calendar.
-   Google Sheets export.
-   Widgets.

CloudKit sync and a custom backend are not planned.

------------------------------------------------------------------------

## 8. Design principles and review checklist

When refining or implementing the UI:

-   [ ] The recorder is the default launch destination.
-   [ ] Overview is reachable in one tap.
-   [ ] All seven categories are visible and distinct.
-   [ ] Category selection opens a bottom sheet.
-   [ ] The amount-entry sheet feels native to iOS and keeps the
    selected category clear.
-   [ ] The interface is minimal and spacious rather than dense.
-   [ ] Light and dark appearances both receive deliberate styling.
-   [ ] The personality is friendly but restrained.
-   [ ] Colour is used purposefully, not as decoration.
-   [ ] The interface does not pretend placeholder data is real.
-   [ ] No future subsystem is built just to fill out the dashboard.
-   [ ] The app remains easy to extend without overengineering.

------------------------------------------------------------------------

## 9. Decisions still open

Do not silently treat these as settled:

-   Whether Record should also show the weekly budget.
-   How a locked day, a correction and a late entry look.
-   A final app icon, if the "h" is ever replaced.
-   Fine details of type sizes, corner radii and animation.

Resolve these through visual iteration. Prefer testing a small number of
concrete alternatives over adding more features.

------------------------------------------------------------------------

## 10. Guiding direction

`hans` should feel like a calm, capable native iOS app with a little
personality. The recorder should be immediately usable and visually
obvious, while the rest of the product grows only when needed.

**Build the interface around the user's daily actions, not around the
list of features the app may eventually contain.**
