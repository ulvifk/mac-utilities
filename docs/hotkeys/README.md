# hotkeys

Feature of `MacUtilities.app` that binds global key combos to actions: jump to the
terminal or launch it, hide it again, run a shell line, toggle keep-awake. The
bindings live in a JSON file you can edit by hand and version; the Hotkeys pane of
the settings window is the friendly front to the same file.

A bound combo is swallowed by the event tap, so the focused app never sees it. The
combo must match exactly: a binding on ⌘⌥T does not fire on ⌘⌥⇧T. Holding the key
down does not repeat the action. No binding fires while the shortcuts are paused,
Accessibility is not granted or an app has Secure Input on; the menu bar popover's
header says so.

## The file

`$XDG_CONFIG_HOME/mac-utilities/hotkeys.json`, that is
`~/.config/mac-utilities/hotkeys.json` unless `XDG_CONFIG_HOME` is set. A list of
bindings, each with a `key` and an `action`:

```json
[
  {
    "key": { "keyCode": 17, "modifiers": ["option", "command"] },
    "action": { "type": "activateApp", "target": "com.apple.Terminal" }
  },
  {
    "key": { "keyCode": 49, "modifiers": ["control"] },
    "action": { "type": "runCommand", "target": "open -a Finder ~/Downloads" }
  },
  {
    "action": { "type": "toggleKeepAwake", "target": "" }
  }
]
```

- `keyCode` is the virtual key code of the key (17 is T, 49 is Space on every
  layout; letters follow the current layout). The settings pane records it for you;
  for hand edits the common ones are: A 0, S 1, D 2, F 3, H 4, G 5, Z 6, X 7, C 8,
  V 9, B 11, Q 12, W 13, E 14, R 15, Y 16, T 17, 1 18, 2 19, 3 20, 4 21, 6 22, 5 23,
  9 25, 7 26, 8 28, 0 29, O 31, U 32, I 34, P 35, L 37, J 38, K 40, N 45, M 46,
  Return 36, Tab 48, Space 49, Escape 53, Left 123, Right 124, Down 125, Up 126,
  F1 122, F2 120, F3 99, F4 118, F5 96, F6 97, F7 98, F8 100, F9 101, F10 109,
  F11 103, F12 111.
- `modifiers` holds any of `control`, `option`, `shift`, `command`, in any order.
- A binding without a `key` is kept but never fires; that is what "Add Hotkey"
  writes until a shortcut is recorded.
- `type` is one of the actions below; `target` is what it acts on.

The file is written on every change made in the pane (pretty-printed, keys sorted)
and both the file and its directory are watched, so in-place edits and editor
saves that replace the file apply on the spot while the app runs.
The file may be a link, to a dotfiles repository for example. Its target's directory
is then watched too, so a `git pull` replacing the target applies as well, and a
change in the pane writes the target and leaves the link. Before writing, the pane
reads the file again and applies its change to what it finds, so it never overwrites
an edit that has not been noticed yet.
A file that does not parse is reported in the log, the bindings in use stay as they
were, and the pane shows the parse error in place of the rows and writes nothing
until it parses again, so hand edits are never overwritten.

## Actions

- `activateApp`: `target` is a bundle identifier. Brings the app's windows to the
  front, launching it first when it is not running.
- `toggleApp`: same target. Hides the app when it is frontmost, otherwise the same
  as `activateApp`.
- `runCommand`: `target` is a command line, run through `/bin/zsh -lc` and not waited
  for; it outlives the app. See [Commands](#commands).
- `toggleKeepAwake`: `target` is empty. Toggles Keep Awake, the same as the round
  toggle on its tile in the menu bar popover, so it turns on for the "Turn off after"
  time. Does nothing while the keep-awake feature is switched off in its settings
  pane.

## Commands

A command runs in a login shell, so it finds the tools on the `PATH` your login files
set, such as Homebrew's. That shell reads `.zshenv`, `.zprofile` and `.zlogin`, and the
system's `/etc/zprofile`, but not `.zshrc`, which is for interactive shells: a `PATH`
entry, alias or function defined only there is missing. Put the `PATH` entry in
`.zprofile`, or use the absolute path in the command.

A command that ends with a status other than 0, or by a signal, has failed. Its row in
the settings pane then says so, with the last line of its error output, such as "Last
run failed with exit status 127: zsh:1: command not found: brw", until a run of the same
command succeeds, its text is changed or the app quits. A command still running has not
failed, however long it takes, and one put in the background with `&` is not followed.
The failure is also logged, the command and its error output as private.

Standard output is discarded. The error output goes to a temporary file without a name,
which takes up disk space until the command ends; add `2>/dev/null` to a command that
runs for days and writes a lot of it.

macOS asks once per app whether MacUtilities may control it when a command scripts that
app, such as `osascript -e 'tell application "Music" to playpause'`. The answer can be
changed in System Settings > Privacy & Security > Automation.

## Settings pane

One row per binding: the action, each with its own symbol; the app it acts on, for
the app actions; the shortcut as keycaps; and a button removing the binding. A
command gets the full width of a line under its row, followed by how its last run
failed, if it did, and a warning comes last when the key is taken. Add Hotkey under
the rows adds a binding; with none at all, the pane says "No Hotkeys" instead and
offers Add Hotkey there.

Click the shortcut, a dashed "Record Shortcut" capsule until one is recorded, and
press the combo; the capsule reads "Press keys…" meanwhile, and the combo then shows
as keycaps (⌥ ⌘ T). Esc, a click elsewhere, closing the window or switching to
another app stops recording. Only combos with at least one modifier are recorded; a
bare function key can still be set in the file. While recording, no binding fires,
so a combo that is already bound can be recorded again; the duplicate then shows
through the warning.

The target is an app picker for the app actions, a text field for the command,
nothing for keep-awake. Changing the action clears the target. The app picker shows
the chosen app with its icon ("Choose App" until one is chosen); clicking it opens a
search over every `.app` installed at that moment in `/Applications`,
`/System/Applications`, `~/Applications` and their `Utilities` folders, with the
cursor in its search field. Typing narrows the list to the apps whose name contains
the text, ignoring case and the spaces around it; text that is only spaces lists
every app. While the text narrows the list to at least one app, one result is
highlighted, the first one each time the text changes other than in the spaces
around it. Up and Down move the highlight, stopping at the first and last result and
scrolling it into view, and moving the pointer onto a row highlights it. Typing, Up
and Down put the highlight in the keyboard's hands until the pointer moves onto
another row: a row that slides under the still pointer, as the keys scroll the list
or the typed text changes it, does not take the highlight, and neither does the
pointer moving within the row it rests on. Scrolling with the wheel or trackpad
before the pointer has moved leaves the highlight with the keys, even when that row
scrolls out of view. Once the pointer moves onto another row it leads, and scrolling
then highlights each row that comes under it, until you type or press Up or Down.
The highlight stays where the keys or the pointer last put it. Click an app, or
press Return for the highlighted one, to choose it. With no text, nothing is
highlighted until Down, Up or the pointer highlights a row, so Return does nothing
until then.

The warning says another binding has the same key ("Same shortcut as another
hotkey", on both rows), or names the macOS use of a reserved combo: Cmd+Space
(Spotlight), Cmd+Tab and Cmd+Shift+Tab (app switching, claimed by macOS or the
app-switcher feature either way), Cmd+Option+Esc, Ctrl+Cmd+Q, Cmd+Shift+3/4/5 and
Ctrl+arrows. Every other combo of Cmd with Tab or grave, such as Cmd+grave or
Cmd+Option+Tab, warns that the App Switcher takes it while it is on: the switcher
opens on those keys whatever other modifiers are held, and sees them first. A warned
binding is still saved and still fires where the tap sees the key first.

Every change is written to the file at once; there is no save button. The pane's
footer names the file it edits, with a Reveal in Finder button selecting it once the
file exists.

## Code

`Sources/MacUtilities/Features/Hotkeys/`: `HotkeysFeature` matches tapped key
presses against the bindings and runs the action off the tap through
`PerformHotkeyAction`; `CommandRunner` runs the commands and keeps the last failure of
each, by the command's text; `HotkeyBindingsStore` reads and writes the file and watches
it, its directory and, while it is a link, the directory it leads to;
`HotkeyBinding`, `KeyCombo`, `ModifierKey`, `HotkeyAction` and `HotkeyActionType`
are the file's shape, a binding also carrying an id that is not in the file and ties
its row to it, with `KeyNames` turning key codes into labels; `HotkeysSettingsView`
holds the sections of the settings pane, listing a `HotkeyBindingRow` per binding,
built from `KeyRecorderField` (wrapping `KeyRecorderButton`, which draws a
`KeyRecorderLabel`: the capsule, or the combo in the shared `KeycapsView`),
`AppPicker` over `InstalledApps`, rendering `AppPickerState` (the search results and
the highlight), and the warnings from `HotkeyConflicts`.
