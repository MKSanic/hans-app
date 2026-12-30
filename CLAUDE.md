# Working on `hans`

`hans` (always lowercase) is a personal iOS app for one user, on an iPhone 13
with iOS 17.6.1. It holds their real spending records.

## Before starting

- Read `handoff.md` (product and technical decisions) and `handoff_ui.md` (UI
  decisions). `README.md` has the code layout and the build and install steps.
- Section 5 of `handoff.md` says what is built, what still needs checking on the
  iPhone, and what comes next.

## How to work

- Build in small steps and only what was asked for. Don't start a later phase or
  add placeholder features early.
- For a new feature, say what you plan to build and wait for the user's okay.
  Once they've agreed, carry it through without asking again at each step.
- Follow the user's exact choices for order, wording, colours and layout. Ask
  when a product decision is missing, such as the budget amount. Don't invent it.
- Explain things in plain language. Lead with the result, then what the user
  needs to do.
- When a decision is made or changes, update the handoffs in the same piece of
  work, so the next session can start from the files alone.

## Protecting the user's data

- Never tell the user to delete the app: that deletes its data. Updates install
  over the existing app with the same Apple ID.
- Don't change the bundle ID (`com.mksanic.hans`) or the store name (`hans`) in
  `ExpenseStore.makeContainer()`. Either would make saved expenses disappear.
- If stored fields change, existing expenses and older backup files must still
  open. Test that, and have the user back up before installing.
- Don't say an expense or backup is saved unless the save succeeded.
- Every saved expense must be reachable in the app. 0.3.0 showed only today's,
  so older ones looked lost.
- The repository is public. Keep the user's real expenses, income, backup files,
  email address and other personal details out of files, commits, pull requests
  and screenshots. Commit with their GitHub noreply address.
- Never push the `old-*` branches or anything else from the private
  `MKSanic/hans` history to it.

## Code

- Swift and SwiftUI, iOS 17.0 or later, no third-party packages.
- Money is whole cents (`Int`). Days are `LocalDay` keys such as 20261230.
- Rules and calculations go in `hans/Domain`, saving in `hans/Data`. Views call
  them and hold no rules.
- Use `Date.current` instead of `Date.now`, so tests can move to a later day.
- Edit `project.yml`, not the Xcode project, which is generated.

## Checking and delivering

The app can't be compiled on this Windows PC, so GitHub Actions does it.

1. Work on a branch, not `main`. Pushing app changes to it runs **Check screens**:
   all the tests on a simulated iPhone 13, with light and dark screenshots.
2. Add tests for new rules, and for anything the user reported as broken.
3. Look at the screenshots themselves, in light and dark. Passing tests don't
   show that a screen looks right.
4. Raise both version numbers in `project.yml` for each version the user
   installs.
5. Build with `gh workflow run build.yml --ref <branch>` and put the result at
   `build/hans.ipa`. The user installs it with iloader.
6. Tell the user whats new, and what to check out, what to test
7. Merge into `main` when the user says so and the checks have passed.

Say what was tested on the simulator and what only the user's iPhone can show,
such as iCloud Drive, installing, and existing data.
