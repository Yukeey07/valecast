# App Folders

A folder is a **name that lists apps**. Type the name in the launcher and the results are exactly the
apps the folder holds, in the order the folder holds them — no ranking, no other matches.

## Settings → App Folders

- **New Folder** adds a folder, already named `New Folder` (then `New Folder 2`, …) so it works the
  moment it exists.
- **Name** is what the launcher answers to. It is committed as typed; the store trims it, and a name
  another folder already has is left to the folder that had it first — two folders never answer to
  one query.
- **Add App…** opens the same picker the other panes use. Apps are stored by **bundle ID**, so a
  folder survives the app being moved or renamed on disk.
- Each app row carries **↑ / ↓** to move it within the folder and **−** to remove it.
- The trash button beside the name deletes the folder. Deleting a folder never touches the apps.

## In the launcher

The query must be the **whole name**, case- and whitespace-insensitively (`dev`, ` DEV `). A prefix
(`de`) is an ordinary search — folders never hijack a partial query. An app the user has hidden in
**Settings → Applications** stays hidden inside a folder too, and a folder whose apps are all hidden
shows the ordinary no-results state.

Folders are separate from **aliases** (Settings → Applications): an alias renames one entry for
search, a folder gathers many entries under a name of its own. Both can be used at once.

## Storage and backup

Folders live in `UserDefaults` under `appFolders`, as JSON — the same place aliases, favorites and
hidden items live. `SettingsBackup` carries them, so **Settings → Backup** exports and restores them
with the rest of the launcher's configuration.

## Verification

`AppFolderTests` covers the exact-name rule, unnamed and repeated folders, ordering, duplicate adds,
the move bounds, and that one store reads back what another wrote.
