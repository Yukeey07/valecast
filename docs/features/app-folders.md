# App Folders

A folder is an **alias that lists apps**. Type the alias in the launcher and the results are exactly
the apps the folder holds, in the order the folder holds them — no ranking, no other matches.

## Settings → App Folders

The pane is the Applications pane's shape: one line per folder, carrying the same controls an app row
carries, in the same order.

- **New Folder** adds a folder, already named `New Folder` (then `New Folder 2`, …). It answers to
  nothing until it is given an alias.
- Each line holds the folder's **icon**, its **name**, the **alias box** (the same box an app's alias
  uses — ↵ or focus landing elsewhere commits it, `⌘A`/clear empties it), the **shortcut recorder**
  (the same recorder as any other launcher row; the shortcut brings the palette up on the folder's
  page), the **"Show in search" checkbox** (an unchecked folder answers to nothing in the launcher and
  its alias box greys out), and the **trash** that deletes it.
- A folder with no alias says so in place of its line's subtitle.
- The folder's **contents are folded away** under its line: unfold for the **Name** field (the alias's
  own input line, one row below it), the apps picked for it (↑/↓ to reorder, − to remove), the file
  folders it reads (magnifier to reveal, − to remove), and two buttons sitting together on the right —
  **Add App** (the app picker) and **Add Folder** (a directory picker). Folders open folded, so the
  pane reads as one line each.
- Name is a label only, and it is edited by unfolding — the line shows the name, the alias is what the
  launcher answers to. Deleting a folder never touches the apps or the folders on disk it pointed at.

## Locked folders

A folder can be locked — the padlock on its line in the pane. Opening a locked folder asks **every
time**: nothing is remembered for the launcher, so the next time the alias is typed the question comes
back. The challenge stays inside Valecast — a page in the palette, or a row in the Settings pane — and
never becomes a dialog of its own.

- **The page**: the folder's name over **four empty dots** that fill as digits are typed — the fourth
  digit submits the code — and a round **Touch ID** button in the bottom right, drawn from the app's
  own control surface with the `touchid` symbol. Esc goes back and drops the request. The page always
  comes first: the system's own prompt appears only when the Touch ID button is pressed, never on the
  way in.
- **Touch ID** is `deviceOwnerAuthentication`, so the Mac's own password answers when the fingerprint
  cannot. Without a PIN set the page is the button alone, saying so; with a PIN it offers both ways in.
- **The PIN is four digits, one for the whole app**, set in the pane's *Unlock PIN* section. It is
  stored as a salted SHA-256 hash (100 000 rounds) in the login keychain under the scope
  `folder-lock-pin`, never as digits, and changing or removing it asks for the current one. It is a
  convenience code, not a second strong credential: a four-digit code is guessable by anyone who can
  brute-force that record, so Touch ID or the Mac's password is what actually protects the folder.
- In **Settings** a locked folder's contents are a single locked row carrying the same dots and Touch
  ID button; opening it there reveals the contents for the rest of the run, and locking the folder
  again hides them at once. Removing the lock for good asks for Touch ID or the password; adding one
  never asks.

## File folders

A file folder is stored as its path and read **when the folder is opened**, not when it is added, so
an app that appears inside it later shows up on the next query. What it offers:

- the `.app` bundles directly inside it, sorted by name;
- the apps its **Finder aliases and symlinks** point at (one level — a folder of aliases lists the
  aliases' apps, not a tree);
- nothing else: hidden files are skipped, and a plain document or a plain subfolder contributes
  nothing.

An app found this way that the index has never scanned — one outside the launcher's search scopes —
is still listed, built from its own bundle, so it opens like any other row. A row the index already
knows is used as it is, so a folder never duplicates an app that is also picked directly, and an app
hidden in **Settings → Applications** stays hidden inside a folder too.

## In the launcher

The query must be the **whole alias**, case- and whitespace-insensitively (`dev`, ` DEV `). A prefix
(`de`) is an ordinary search — folders never hijack a partial query. The alias answers with **the
folder itself**: one row, `folder.fill` icon, the folder's name and its app count. Nothing else in the
results is offered, and the name is never a query.

Folders are separate from the per-entry **aliases** (Settings → Applications): an entry alias renames
one app for search, a folder gathers many apps under an alias of its own. Both can be used at once.

## The folder page

↵ on the folder row — or clicking it — pushes the folder's **own page inside the palette**
(`PaletteMode.folder`); nothing opens outside Valecast:

- the page is headed with the folder's name and its app count, and lists the apps in the folder's own
  order, drawn with the launcher's row shape;
- **↑ ↓** move, **↵** opens the highlighted app, a double-click opens the row under the pointer;
- typing **filters the page** (name or bundle ID) — the search field keeps its place, the placeholder
  becomes `Search this folder's apps…`;
- **Esc** clears the filter first and then goes back to the launcher with the alias and the selection
  still typed in, so the way in is the way out;
- the rows are read **when the page is built**, so a file folder's contents are as they are now rather
  than as they were when it was added.

The page is a launcher surface, not a Finder replacement: it lists apps and opens them. An empty
folder says so.

## Storage, sync and backup

Folders live in `UserDefaults` under `appFolders`, as JSON — the same place aliases, favorites and
hidden items live. The launcher and the Settings window are **separate processes**, so `FolderStore`
takes part in the shared-state mirror: `reloadDefaultsStores()` re-reads it when the other role writes
(without that, a folder made in Settings answers nothing until the launcher is restarted). The store's
`revision` is part of `AppIndex`'s result key, so an edit re-answers the very next query.

`SettingsBackup` carries folders, so **Settings → Backup** exports and restores them with the rest of
the launcher's configuration.

## Verification

`AppFolderTests` covers the alias rule (whole alias, trimmed, case-insensitive; the name is not a
query), folders dropped for having no alias or a repeated one, ordering, duplicate adds, the move
bounds, the cross-process re-read, the store round trip, the row-id round trip, the folder-shortcut
round trip, and what a file folder offers (apps only, by name, symlinks resolved, hidden files and
plain files skipped).

`FolderLockTests` covers the lock itself: a PIN kept as a salted hash that matches only itself (and
never twice the same record), setting/verifying/changing/removing it, a second store reading the same
storage, the Settings-only editing unlock (granted, revoked, and never granted to an unlocked folder),
and a folder stored before locks existed reading as unlocked.

`AppInstallationTests` runs the real index over scratch `.app` fixtures:
`aFolderAliasAnswersWithTheFolderItself` (one folder row, its name and count, the row pointing back at
the folder, `items(in:)` in the folder's order, the name ignored, the alias change moving the query)
and `aFileFolderInsideAFolderContributesItsApps` (an indexed app, an app outside the search scopes, and
a link to an app that is already listed — one row each).

The page's own view is not unit-tested: everything it decides comes from `items(in:)` and `rows`, and
the palette's navigation around it is covered by `PaletteNavigationTests`.
