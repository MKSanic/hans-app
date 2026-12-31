# `hans` --- Project Handoff

**Document purpose:** Product and technical handoff for the `hans` iOS
app.\
**Project status:** Experimental, growing in small steps. Phase 1, the
weekly budget and trips are built (version 0.7.0). See section 5 for what comes next.\
**Working name:** `hans` (lowercase).

------------------------------------------------------------------------

## 1. Product vision

`hans` is a personal operating system for managing selected parts of
everyday life. It should eventually bring together:

-   Personal finance and budgeting
-   Daily quests and a reward wallet
-   Reminders
-   A personal calendar
-   Reviews and analytics
-   A wishlist
-   A compact dashboard

The app is intended to grow gradually as it becomes useful in daily
life. **Do not attempt to build the entire product at once.** The first
release should be a minimal, reliable skeleton with a clear architecture
that allows features to be added incrementally.

The app should favour fast, low-friction interactions over elaborate
interfaces. It should also avoid guilt-driven mechanics: no streaks,
punishments, or intrusive spending comparisons.

## 2. Confirmed product decisions

### 2.1 Platform and ownership

-   Build a native iOS app.
-   The app owns its underlying data and data model.
-   Do not integrate with Apple Calendar. `hans` will have its own
    calendar and event data.
-   Keep calculations and core business logic on-device wherever
    practical.
-   Back up to files in iCloud Drive through the Files app: automatically,
    the first time the app is opened each day, and by hand at any time.
    Multi-device sync is not needed while the app runs on one iPhone. The app must
    remain useful offline.
-   Avoid requiring a user-operated server or external backend for core
    functionality.
-   Google Sheets is the chosen destination for finance
    records/summaries.
-   Totals and the budget are in **SGD**. Another currency is used only for
    expenses on a trip. See Trips below.

### 2.2 Finance

Finance is the highest-priority eventual feature.

**Launch flow**

-   The app opens on the expenditure recorder, not the dashboard.
-   The dashboard is one tap away and may also be exposed through a
    widget.
-   The recorder uses large, obvious category buttons and fast amount
    entry.
-   The seven categories are Snack, Transport, Groceries, Fun, Gift,
    One-off and Food. See `handoff_ui.md` for their order.

**Daily ledger**

*Built so far: expenses grouped by day, with earlier days under today and
every one of them reachable. The lock, corrections and late entries are Phase 2, so for now an
expense from any day can still be edited or deleted.*

-   Transactions are grouped into a daily ledger by the date the expense
    happened.
-   Entries stay editable for **3 days** after the ledger date, then the
    ledger locks. Example: Monday's entries can be edited through
    Thursday and lock when Friday begins.
-   iOS cannot guarantee that app code runs at exactly midnight. Apply
    any due locks when the app next opens or resumes instead of relying
    on a midnight background task.
-   After locking, changes are recorded as new entries, never as silent
    rewrites:
    -   **Correction:** an adjustment linked to the original record.
    -   **Late entry:** a forgotten expense, with no original record to
        link to. Mark it as late and store both the expense date and the
        date it was entered.
-   Corrections and late entries count towards the week the expense
    happened, not the week they were entered.
-   Upload daily records and their categories to Google Sheets after the
    ledger locks. Later corrections and late entries are exported as
    additional rows.

**Budget**

*Built, except for the subscription share.*

-   The weekly budget comes from monthly income (this replaced a fixed
    amount on 30 Dec 2026):
    -   A month's spending money = its income x the spending share. The
        user chose **50%** "for now" and can change it in Overview.
    -   Each day gets an equal part of its month, in whole cents that add
        up exactly to the month. A week is the sum of its seven days, so a
        week spanning two months uses each day's own month.
    -   The user enters one total income per month. A month without one
        uses that month's **projected income**, and the budget says so.
    -   Each month has its own projection (since 0.7.0). A month without one
        uses the average income received in the three months before it,
        counting only those entered. If none are, it uses the last projection
        typed. An average is labelled as one, and can be replaced by a real
        figure at any time.
    -   Entering real income recalculates that month and always wins over a
        projection. Changing the share applies from the current month onwards.
    -   No budget is shown until there is an income to work from.
-   All seven categories count towards the budget. Trip expenses don't.
-   A day's total is coloured by the week's spending up to and including
    that day (chosen by the user on 30 Dec 2026, replacing plain red):
    -   **Green:** within the budget for the days so far.
    -   **Yellow:** ahead of the days so far, but within the week's budget.
    -   **Orange:** over the week's budget.
    -   **Bright red:** over 1.5 times it.
    -   **Dark red:** over twice it.
    -   Exactly on a limit still counts as within it. The budget for the
        days so far counts each day whole, not by the hour. Without a budget
        there is no colour.
    -   Since 0.7.0 the same colours are used for what's left this week and
        the week's bar. The bar fills with spending and has a marker for how
        far through the week it is, counting today whole.
    -   Tapping a coloured amount shows what each colour means, with its
        limits in dollars.
-   The budget week begins on **Monday**.
-   No rollover: unused budget does not carry into the next week.
-   Prorated subscription costs are deducted from the weekly budget:
    -   Daily share = monthly price / number of days in that month.
    -   Weekly share = the sum of that week's seven daily shares. A week
        spanning two months uses each day's own month.
    -   Deduct the full weekly share on **Monday**, so the balance does
        not shrink daily.
    -   Allocate whole cents so that a month's daily shares add up
        exactly to the monthly price.
-   Remaining = weekly budget - weekly subscription share - other
    personal spending that week.
-   Show the amount spent and remaining, with the weekly balance easy to
    understand.
-   A projected end-of-week spend may be added later.
-   Historical comparisons should be optional or unobtrusive, not the
    default focus.

**Trips**

*Built in 0.6.0, with budgets added in 0.7.0. Agreed with the user on 30 Dec
2026.*

-   The user starts and ends a trip by hand. It has a name, one currency and
    an exchange rate typed by the user, written `S$1 = ¥115`. One trip can
    be on at a time. An ended trip can be resumed.
-   While a trip is on, new expenses go on it, in its currency. One tap
    records an expense in SGD instead, and another records it as usual
    spending, such as a phone bill paid while away.
-   Changing the rate applies **from now on**. Each expense keeps the rate it
    was recorded at, also when its amount is edited later.
-   Trip spending is **fully separate**: it is not in the day's total, its
    colour or the weekly budget. A trip has a running total.
-   A trip can have a budget, in SGD. Its total then gets the same five colours
    and a bar. Both the budget and a **planned last day** are optional.
    -   The planned last day spreads the budget evenly over the trip's days,
        which is what yellow and the bar's marker need. Without it a trip goes
        from green straight to orange.
    -   It does not end the trip. The user still does that by hand.
-   A trip's currency is fixed once an expense is recorded in it, and a trip
    can be deleted only while it has no expenses.
-   Left out: live rates, several currencies in one trip, and noticing a trip
    automatically.

**Income**

-   Support one-off, recurring fixed, and recurring variable income.
-   Expected income can be displayed separately for planning or
    forecasting.
-   Built so far: one received total and one optional projection per month, for the
    budget. The rest is Phase 4.
-   **Only count income as received after the user explicitly confirms
    it.**
-   Do not silently treat an expected payment as money received.

**Subscriptions and recurring payments**

-   Give subscriptions a dedicated management area.
-   Store provider/name, category, frequency, next due date, expected
    amount, fixed/variable status, payment method, active status, and
    relevant history.
-   Variable subscription charges should support estimates followed by
    confirmation of the actual amount.
-   Upcoming subscription payments are future commitments, not completed
    expenditure until confirmed.
-   Avoid counting a subscription both as a forecast and as an actual
    transaction.
-   The actual charge is recorded as cash flow when confirmed. It is
    **not** deducted from the weekly budget again, because the prorated
    share already covers it.

**Reimbursements and shared expenses**

*Deferred: not needed for now. The rules below are kept for if it is
added later.*

-   Track both money other people owe the user and money the user owes
    other people.
-   Support multiple people, unequal splits, partial repayments, multiple
    repayments, due dates, reminders, and write-offs/forgiveness.
-   A reimbursement payment should be linked to the original shared
    expense and should not be counted as ordinary income.
-   Keep cash flow and personal spending distinct. For example, if the
    user pays \$60 for a shared meal but their own share is \$20, cash
    outflow is \$60, personal spending is \$20, and \$40 is a receivable.
-   Weekly budget calculations should normally use the user's personal
    share, while cash-flow reporting records the full amount that left
    the account.

**Finance reporting**

Keep these concepts separate:

1.  **Cash flow:** money that actually entered or left the user's
    accounts.
2.  **Personal spending:** the user's own share/consumption.
3.  **Future commitments:** expected upcoming subscription and recurring
    payments.

Potential metrics include income received, expenditure, net cash flow,
category breakdown, budget performance, subscriptions, and outstanding
debts/receivables.

### 2.3 Quests and reward wallet

-   Quests are daily.
-   Quest definitions and reward rules are hardcoded in the app's
    source/configuration initially; they are not edited through the app
    UI.
-   The user can update daily progress.
-   Each quest has a base target. Bonus tiers are further whole multiples
    of that target.
-   Rewards use a logarithmic curve with no hard ceiling, so each extra
    unit of reward takes exponentially more effort:

    `total reward = base * ln(1 + n) / ln 2`

    `n` is the number of whole times the target has been hit that day.

    | Target hit | Total reward |
    |------------|--------------|
    | 1x         | 1x base      |
    | 3x         | 2x base      |
    | 7x         | 3x base      |

-   The formula gives the day's **total** for that quest, not the reward
    for each completion. Recalculate the total when progress changes and
    credit only the difference.
-   Avoid designing rewards that encourage unsafe or excessive
    repetition. Quest definitions should use sensible targets and
    diminishing reward schedules.
-   No streaks and no punishments.
-   Track completion rates and reward earnings.
-   Reward credits accumulate in a wallet. Purchases in the **Fun**
    category require credits.
-   If there are not enough credits, still record the purchase and let
    the wallet balance go **negative**. The money really was spent, so
    recording it must never be blocked. Show the balance neutrally,
    without guilt-driven messaging.
-   Until quests and the wallet exist, Fun works like any other category.
-   A Fun purchase remains real expenditure in the finance system;
    redeeming quest credits is a separate reward-wallet event, not
    income and not a reduction in the recorded cash spent. It still counts
    towards the weekly budget.
-   Preserve a complete history of credits earned, redeemed, and
    corrected.

**Historical integrity**

-   Quest configuration changes must not rewrite past progress or
    rewards.
-   Store the applicable quest/config version or a daily snapshot with
    each day's progress.
-   This makes historical reporting stable even when quest rules evolve.

**Calendar reward-colour rule**

-   A day earns its ordinary completion colour based on completion of its
    base quests.
-   Bonus colours must **only appear after all base quests for that day
    are completed**. This is intentional: bonus progress should visually
    reward going beyond the baseline, not distract from finishing the
    basics.
-   Today's colour is provisional until the day is closed; do not mark
    unfinished quests as failed while the day is still in progress.

### 2.4 Reminders

Planned reminder capabilities:

-   Labels/categories
-   Priority or urgency levels
-   One-off and recurring reminders
-   Acknowledge, complete, and snooze actions
-   A reminders widget
-   Optional links to quests or calendar events in a later iteration

Important platform limitation: normal iOS notifications cannot be made
impossible to dismiss, nor can an app guarantee that a notification will
always appear at an exact time. Design for reliable local scheduling and
sensible rescheduling, but do not promise un-dismissable or perfectly
persistent alerts. Repeating notifications can be used where
appropriate, subject to iOS limits and user notification settings.

### 2.5 Calendar

-   `hans` owns its calendar data. No Apple Calendar integration is
    required.
-   Users can create and manage events in the app.
-   Each date's background colour is determined by quest progress only.
-   Bonus colours appear only once all base quests are complete.
-   Event indicators should be separate foreground marks/lines/dots, so
    they do not replace or interfere with the quest-based background
    colour.
-   Spending should not affect calendar colours. Spending is presented
    in analytics instead.
-   A day-detail view may eventually combine that date's quests,
    spending, income, events, reminders, and rewards.

### 2.6 Dashboard

-   The app opens to the expenditure recorder.
-   The dashboard is one tap away and can also be available as a widget.
-   It may combine budget remaining, quest completion, reward balance,
    upcoming reminders, and events.
-   Do not force unrelated metrics into one arbitrary overall score.

### 2.7 Reviews and analytics

Planned review periods: weekly, monthly and yearly.

Analytics should be generated locally from the app's own records.
Finance views should distinguish cash flow, personal spending, and
future commitments. Historical spending comparisons should be available
but not pushed in the user's face.

### 2.8 Wishlist

A wishlist is in scope for a later stage. A wishlist item may contain:

-   Name, price, category and priority
-   Purchase link
-   Date added and an optional target date
-   Status (e.g. considering, planned, purchased)
-   Optional price history

It may eventually show whether an item is affordable using the reward
wallet, without confusing reward credits with actual money.

------------------------------------------------------------------------

## 3. Product principles

These principles should guide decisions when details are not yet
specified:

1.  **Build incrementally.** A small working app is better than a broad
    but unfinished feature set.
2.  **Fast capture first.** Especially for finance, entering a record
    should take very little effort.
3.  **Local-first operation.** Core calculations and app behaviour
    should work on-device and offline.
4.  **Cloud backup, not cloud dependence.** Cloud services should provide
    backup, not be required for every interaction.
5.  **Preserve history.** Locked financial ledgers and historical quest
    results should not be silently rewritten.
6.  **Separate concepts cleanly.** Cash flow is not the same as personal
    spending; expected income is not received income; reward credits are
    not cash.
7.  **Avoid guilt mechanics.** No streaks, punishments, or unavoidable
    historical comparisons.
8.  **Respect platform limits.** Do not claim background execution or
    notification behaviour that iOS does not guarantee.
9.  **Keep future options open without overengineering.** Use clear
    boundaries between UI, business logic, persistence, and
    integrations, but do not build speculative infrastructure before it
    is needed.

## 4. Technical direction

Finance recording and backup below are built. The other integrations are a
proposed direction, not a requirement to build them immediately.

### Native stack

-   **Language:** Swift
-   **UI:** SwiftUI
-   **Persistence:** SwiftData. Every change goes through `ExpenseStore`,
    which either saves or undoes the change and reports the failure.
-   **Backup:** JSON files in iCloud Drive through the Files app. This does
    not need CloudKit. See "How backup works" below.
-   **Sync:** None for now. Reconsider CloudKit only if `hans` needs to
    run on more than one device.
-   **Widgets:** WidgetKit
-   **Notifications:** UserNotifications
-   **Charts:** Swift Charts
-   **Google Sheets:** Google Sheets API, added when finance records are
    ready to export.

The user wants cloud-stored data but no external server processing. The
app stores data and performs calculations locally, file export to iCloud
Drive provides the backup, and Google Sheets receives finance exports.
Avoid Firebase, Supabase, or a custom server unless a concrete
requirement later justifies one.

### How backup works

-   The user chooses a folder once, in Overview. `hans` can't pick an
    iCloud folder by itself: that needs the paid Apple Developer Program.
-   The first time the app is opened or returned to each local day, it
    saves a new dated file in that folder. iOS can't promise to run an app
    at a set time, so a day when `hans` isn't opened has no backup. Nothing
    new could have been recorded that day either.
-   Old backup files are never changed or deleted by the app.
-   A day counts as backed up only if the file was written. After a failure,
    Overview shows a message and a badge, and the next opening tries again.
-   "Written" means iOS accepted the file. iCloud uploads it in its own
    time, and the app doesn't check that.
-   A backup holds every expense from every day, the income and budget
    settings, and trips. Restoring only adds what is missing. It never changes or removes existing ones,
    and it rejects the whole file if any part of it is invalid.
-   If a trip is on, a trip that was on in the backup is restored as ended.
-   The format is `hans-backup`, version 4. Version 3 (0.6.0) had no trip
    budgets and one running projection, version 2 (0.5) had no trips, and version 1 (up to 0.4.0) had expenses without details or budget. If stored fields change, raise the version and keep older files restorable.

### Building and installing

-   Development happens on a Windows PC, with occasional access to a
    borrowed Mac. The app can't be compiled on Windows.
-   GitHub Actions builds the unsigned `hans.ipa` and runs all the tests on
    a simulated iPhone 13. `README.md` has the steps.
-   The code is in the public GitHub repository `MKSanic/hans-app`, because
    GitHub runs cloud Macs for free on public repositories. It started on
    30 Dec 2026 as a clean copy. Earlier history stays in the private
    `MKSanic/hans`.
-   Free Apple ID signing expires after 7 days. Install and renew over USB
    from the Windows PC with iloader. There is no automatic renewal.
-   Overview counts down to that moment. It reads the date from the installed
    app's own signing profile, so renewing resets it. A simulator has no
    profile, so the tests set the date themselves.
-   Tested on 29 Dec 2026 on an iPhone 13 with iOS 17.6.1: the app
    installs, and its saved data survives reinstalling over the existing
    copy with the same Apple ID. Renewing after the 7 days have actually
    run out is not yet tested.
-   AltStore Classic was the original plan, but AltServer sign-in failed
    with error -20970. SideStore could add automatic renewal later if its
    sign-in works.
-   The paid Apple Developer Program is the alternative if refreshing
    becomes unreliable.
-   Hardcoded quest changes need a rebuild and reinstall. This is
    accepted.

### Suggested app layers

Keep the project understandable and modular:

-   **App/UI layer:** SwiftUI screens, navigation, forms, widgets.
-   **Domain layer:** Finance calculations, budget rules, quest rewards,
    date-boundary rules, reporting logic.
-   **Data layer:** Models, repositories, persistence, migrations.
-   **Integration layer:** Backup export/restore, Google Sheets export,
    notification scheduling.

Do not let SwiftUI views become the place where financial or reward
calculations live. Put those rules in testable domain services.

### Data and correctness rules

-   Represent money as integer cents, not floating-point values.
-   Use stable unique IDs for records.
-   Store timestamps and the relevant local calendar date/time zone
    context where needed.
-   Treat the user's local day boundary consistently.
-   Use explicit transaction types and statuses.
-   If sync is added later, use soft deletion/tombstones where needed.
-   Preserve the origin of corrections and adjustments.
-   If sync is added later, do not silently overwrite conflicting
    financial records.
-   Make Google Sheets uploads idempotent: retries must not create
    duplicate rows.
-   Track export state, such as pending, synced, or failed.
-   Keep the full data set on the device; backups are copies of it.

### Initial data concepts (future scope)

These are candidate domain entities, not a mandate to implement all of
them in the skeleton:

-   `Transaction`
-   `Category`
-   `DailyLedger`
-   `Budget`
-   `BudgetSnapshot`
-   `IncomeSource`
-   `RecurringPayment`
-   `Reimbursement`
-   `ReimbursementPayment`
-   `QuestDefinition`
-   `QuestProgress`
-   `RewardTransaction`
-   `Reminder`
-   `CalendarEvent`
-   `DailySummary`
-   `WishlistItem`
-   `SyncRecord`

Start with only the models needed by the first usable feature. Avoid
creating empty abstractions for every future subsystem.

------------------------------------------------------------------------

## 5. Recommended phased implementation

The user explicitly wants a skeleton first and to add features gradually
while using the app. The phases below are a direction, not a deadline or
a commitment to implement them all now.

### Phase 0 --- Minimal skeleton (done)

The build and install route works, and the app has its navigation, visual
identity and project structure.

### Phase 1 --- First useful finance slice (built, in daily use)

-   Seven expense categories and fast amount entry.
-   Add, view, edit and delete expenses, saved on the iPhone.
-   A total and list for today, with every earlier day below it.
-   Automatic daily backup, manual backup, and restore.
-   App icon and blue theme.

Version 0.3.0 only displayed today's expenses, so earlier ones seemed to
disappear the next day. 0.4.0 displays every day. **Still to check on the
iPhone:** that the expenses recorded before 0.4.0 are visible again, and
that the daily backup works with an iCloud Drive folder.

Test it in actual daily use before expanding the system.

### Phase 2 --- Daily ledger and weekly budget (in progress)

Built in 0.5.0: the weekly budget from monthly income, spent and left on
Overview, and optional expense details.
Built in 0.5.1: day totals coloured by pace. The user confirmed on 30 Dec
2026 that it works on the iPhone, and plans a two-week test run of it.
On 30 Dec 2026, asked about the unchecked restore of a 0.4.0 backup, the user
said backups still work fine.
Built in 0.6.0, at the user's request: trips (see 2.2). The user confirmed on
30 Dec 2026 that it works on the iPhone.
Built in 0.7.0, at the user's request: the renewal countdown, colours and a
week marker on the budget, the colour legend, weeks and "Show more" on Record,
a projection for each month, trip budgets, and a green or red last backup.
**Still to check on the iPhone:** that the renewal countdown matches the date
iloader shows, and that existing expenses, income and trips are all there after
updating.

**Open, before updating the iPhone to iOS 26:** on the iOS 26.5 simulator,
"Restore from a file" lists the backup but tapping it does nothing, so hans
never gets the file. Tapping again and reopening hans first didn't help. The
cause is unknown, and may be the simulator. Restoring works on the iOS 18
simulator, and choosing a folder works on both. `testBackupBringsBackADeletedExpense`
fails on `macos-26` because of this.

Next, as a separate version:

-   3-day edit window, then locked historical ledgers.
-   Linked corrections and late entries.
    The user asked on 31 Dec 2026 how to add an expense for the previous day.
    A day button on the amount screen was suggested, and they chose to wait.
-   Basic weekly summary.

### Phase 3 --- Quests and reward wallet

Add:

-   Hardcoded daily quest definitions.
-   Progress entry.
-   Logarithmic rewards for base and bonus completions.
-   Reward wallet, credit-based Fun purchases, and redemption history.
-   Config-version snapshots for historical integrity.

### Phase 4 --- More complete finance

Add these separately, as each becomes useful:

-   Subscriptions and recurring payments, including the prorated weekly
    budget deduction.
-   Confirmed income and expected income as separate states.
-   Distinct cash-flow and personal-spending calculations.
-   Google Sheets export after daily ledgers lock.

Shared expenses and reimbursements are deferred, with no assigned phase.

### Phase 5 --- Calendar and reminders

Add:

-   `hans`-owned events and calendar views.
-   Quest-based daily background colours.
-   Bonus colours only after all base quests are complete.
-   Separate foreground event indicators.
-   Local reminders, recurring schedules, snooze/complete actions, and a
    widget.

### Phase 6 --- Analytics, wishlist, and dashboard polish

Add:

-   Weekly/monthly/yearly reports.
-   Wishlist.
-   Full dashboard and widget.
-   Sync, only if a second device needs it.
-   UI refinement based on actual usage.

The exact order can change as the user discovers what is useful. A
feature should be implemented when it solves a real problem encountered
while using the app.

------------------------------------------------------------------------

## 6. Not to be built yet

Do not build these before their phase, or at all if they have none, unless
the user asks:

-   Apple Calendar integration
-   Live exchange rates, or other currencies outside a trip
-   Habit tracking
-   Journaling
-   Streaks or punitive quest mechanics
-   A composite life/productivity score
-   Full finance analytics
-   Full quest system
-   Full reminder system
-   Google Sheets integration
-   Cloud sync
-   A custom backend/server

## 7. Open implementation details

These are intentionally left for implementation-time decisions rather
than blocking earlier work:

-   Exact quest list, targets, and base reward values.
-   How many credits one SGD of Fun spending costs, and how fractional
    credits are rounded.
-   Whether subscriptions in the Fun category also need credits.
-   When a day's quest progress locks. The 3-day window applies to finance
    ledgers only.
-   How to prorate subscriptions that are not monthly, that start or stop
    mid-month, or whose actual charge differs from the estimate.
-   Exact calendar colour palette.
-   Exact reminder repeat intervals and escalation behaviour within iOS
    capabilities.
-   Google Sheets column layout and authentication flow.
-   Whether old backup files should ever be cleaned up.

Do not invent these details prematurely. Prefer small decisions that can
be validated through use.

## 8. First milestone (met)

The first milestone was met on 29 Dec 2026:

-   The app builds and runs on the user's iPhone.
-   It has a clean, understandable project structure.
-   It launches into the expenditure recorder.
-   Navigation to the Overview screen works.
-   The app name is displayed as `hans`, all lowercase.
-   The codebase is ready for incremental development without pretending
    that unfinished features already exist.

**The guiding constraint is deliberate simplicity: establish a sound
foundation, then let real usage determine what gets built next.**
