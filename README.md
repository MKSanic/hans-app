# hans

A native iOS app, built up in small steps. Requires iOS 17 or later.

- [handoff.md](handoff.md): product and technical decisions
- [handoff_ui.md](handoff_ui.md): UI decisions
- [CLAUDE.md](CLAUDE.md): how Claude should work on this project

**Current state:** Phase 1, the weekly budget and trips are built (0.7.0). Record saves
expenses on the iPhone, with optional details, and lists the past week by day,
with older days behind "Show more". Tap an expense to edit or delete it. Overview shows this week's budget,
worked out from monthly income, and holds backup: choose a folder once and hans saves a backup there the
first time it's opened each day. A restore only adds what is missing.
The plane button on Record starts a trip with its own currency and exchange
rate, and optionally a budget, kept apart from the weekly budget.
Overview also counts down to when the app must be renewed.

## Layout

- `project.yml`: Xcode project definition (XcodeGen generates `hans.xcodeproj`)
- `hans/App/`: app entry point and bottom navigation
- `hans/Features/`: one folder per screen
- `hans/Domain/`: rules and calculations, with no UI code
- `hans/Data/`: saved records and the code that writes them
- `hans/Design/`: shared colours and shapes
- `hans/Resources/`: app icon
- `hansTests/`: tests for the rules and for saving
- `hansUITests/`: walks through the screens and takes screenshots
- `.github/workflows/build.yml`: builds an unsigned `hans.ipa` on a cloud Mac
- `.github/workflows/screens.yml`: runs all the tests on a simulated iPhone 13

## Get a build

Pushing app changes to `main` starts a build. To download the latest one on
Windows, from this folder:

```powershell
gh run download --name hans-ipa --dir build
```

This saves `build\hans.ipa`. If the file already exists, delete it first.

On a Mac, run `xcodegen generate` and open `hans.xcodeproj` instead.

## Install with iloader

1. Install iTunes from the Microsoft Store (iloader needs its iPhone drivers),
   then [iloader](https://github.com/nab138/iloader/releases).
2. Connect the iPhone by USB, unlock it and trust the PC.
3. In iloader, sign in with your Apple ID and import `hans.ipa`. Use the same
   Apple ID every time.
4. First install only: on the iPhone, trust your Apple ID under **Settings >
   General > VPN & Device Management**, then turn on **Settings > Privacy &
   Security > Developer Mode**.

A free Apple ID signature lasts 7 days and nothing renews it automatically. To
renew or update, import `hans.ipa` again over the existing app. This keeps the
app's data. Do not delete the app first: deleting it also deletes its data.
