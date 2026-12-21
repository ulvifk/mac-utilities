# app-switcher

Feature of `MacUtilities.app` that replaces Cmd+Tab with its own switcher. With
"Filter to the whitelist" on the switcher only lists whitelisted apps; with it off it
lists every running app. While the feature is on, it takes the place of the native
Cmd+Tab switcher: if the filter is on but no whitelisted app is running, the switcher
lists every running app instead, so the shortcuts below stay reachable. The native one
only comes up while MacUtilities gets no key presses: while the shortcuts are paused,
while Accessibility is not granted, and while any app has Secure Input on, as a password
field or a terminal's Secure Keyboard Entry does. The menu bar popover's header says
which.

It also replaces Cmd+`, the native "next window of the same app", with the same panel
listing the frontmost app's windows as thumbnails; see [Windows](#windows). With the
feature off, Cmd+` behaves as macOS has it.

The App Switcher pane of the settings window toggles the filter, manages the whitelist,
switches the Dock badges on or off, picks the panel's glass (Clear or Frosted, and a
slider from light to dark for its black tint) in one row for the apps and one for the
windows, switches the cards around apps and windows on or off and picks each kind's own
look and darkness, sets up Batch Quit and runs it, and lists the in-switcher shortcuts
as keycaps, the switching ones apart from the ones acting on apps. Each section has a
line under it saying what its settings mean. The whitelist and the Batch Quit list are
each picked with a button counting their listed apps that are running; it opens a
checklist of the running regular apps with a bundle identifier, which the lists name
them by (for Batch Quit all but Finder), the ones listed at that moment on top above a
divider, which stays open while several are checked and keeps its rows in place
meanwhile. A listed app that is not running stays on its list but only shows in the
checklist while it runs. Batch Quit quits either the listed apps or the unlisted ones,
set with Quit: Listed apps / Unlisted apps, its list's row named "Apps to quit" or "Apps
to keep" by the mode. Changes made there and with the shortcuts below show up in each
other on the spot.

While the feature is on, the menu bar popover has a Batch Quit tile too, named Quit
Listed Apps or Quit Unlisted Apps by the mode. Clicking it runs Batch Quit; for 1.2
seconds its subtitle says Quitting and the number of apps asked to quit, or No Apps
to Quit, as ⇧⌘Q says it in the switcher, and its round button fills red while some
were.

Filter off, every running app listed:

![all apps](screenshots/all-apps.png)

Filter on, only the whitelist, the Whitelist capsule above the icons:

![filtered](screenshots/filtered.png)

## Switcher

- Cmd+Tab / Cmd+Shift+Tab cycle forward and backward; releasing Cmd activates the
  selection.
- Right / Left arrow do the same while the switcher is open.
- Up / Down arrow move the selection to the icon drawn nearest above or below it,
  wrapping between the top and bottom rows; of two equally near icons, the left one.
- Click an icon to switch to it.
- The panel comes 0.1 seconds after the list is loaded, itself a moment after the press.
  Releasing Cmd before that switches at once and the panel is never built, so a quick
  Cmd+Tab does not flash it.
- From the switching shortcut until the switcher closes, no key press reaches the app
  behind the panel: a key that is no switcher shortcut does nothing, and before the
  panel is up only the ones moving the selection and Esc count. Holding Tab, ` or an arrow
  keeps moving the selection; the shortcuts acting on apps act once per press. The
  repeats of a key still held when the switcher closes are swallowed too.
- The letters of the shortcuts go by the character the key types with Cmd held on the
  current keyboard layout, as in menus, so Cmd+Q is the Q of an AZERTY keyboard too.
  Tab, `, the arrows and Esc go by their place on the keyboard.
- Apps are listed most recently used first. What was used before the switcher was last
  switched on, at launch or in settings, it reads off the screen then: the frontmost app
  comes first, the others with a window in view follow by their frontmost window, front
  to back. Each app activated since moves to the front. Apps with neither, such as ones
  hidden or on another Space at that moment or launched in the background later, follow
  in the order macOS lists them; so does an app that quit and was opened again without
  being activated. Each running instance of an app is listed
  in its own place, so a quick Cmd+Tab goes to the app used before, even when the
  frontmost app has a second instance. It does so too when the frontmost app is not
  listed, having no window, being hidden by the filter or being a menu bar app: the app
  used before is then the first one listed, and Cmd+Tab starts there instead of at the
  second one. Cmd+Shift+Tab starts at the last one either way.
- Apps without open windows are left out, each instance by its own windows; Finder too,
  whose desktop is no window. Windows on every Space count, other displays' and
  full-screen ones included, so the list is the same on every Space, as with the native
  switcher. Switching to an app whose windows are all on another Space moves there, as
  macOS does.
- Every window Cmd+` would list counts as open, and so does a borderless one, but a fully
  transparent window, a palette or a floating widget does not keep its app listed. A
  window pinned above the others counts only from the Space it is on, as on another one
  macOS does not tell it from a palette, or while it is minimized or its app hidden.
- An app without a bundle identifier, such as one started by `cargo run` or `swift run`,
  is listed, switched to, hidden and quit like any other, but cannot be whitelisted:
  Cmd+W does nothing on it, and with only the whitelist listed it is left out.
- Hidden apps stay listed, whether they were hidden with Cmd+H here or anywhere else;
  releasing Cmd on one unhides and activates it. "Dim hidden apps" in settings defaults
  to on and gives hidden icons 40% opacity. Turn it off for normal opacity; the choice
  is saved across restarts.
- Cards frame the app icons, with an accent-colour ring around the selected card.
  Their Clear/Frosted look, darkness, and visibility are set separately from window
  cards. The highlight is a rounded square hugging the selected icon; the app's name
  sits under it, clamped to the panel edges and truncated rather than ever widening
  the panel.
- The panel is Liquid Glass tinted dark, its corners concentric with the highlight's.
  Clear glass shows what is behind it; Frosted blurs it away like glass in an inactive
  window. Both, and the tint's darkness, are set apart for the apps (Cmd+Tab) and the
  windows (Cmd+`) and apply from the next time the switcher opens. Check "Show preview"
  in the Glass section to keep a live preview on screen while the App Switcher
  settings pane has focus. Its Apps / Windows selector previews the full app list
  or all windows of the app used last, using the switcher's width, selection and hints.
  The preview includes its hints immediately so it is placed at its final size. It
  sits beside settings, moving with the window so its controls stay visible. If settings
  fills the screen, the preview sits in its bottom-left corner. Adjusting either mode's
  settings keeps the selected preview mode; its list, cells and thumbnails are reused
  while its appearance changes. Changing the selected mode or opening a new preview
  loads fresh candidates. Clicks pass through to the pane. Unchecking the box hides
  it and prevents appearance changes from showing it. Closing or minimizing settings,
  leaving the pane, or turning the feature off hides the preview and resets the
  checkbox. Normal switching temporarily hides it and restores the checked preview
  after switching or canceling while settings has focus. Losing focus hides the preview;
  returning to settings restores it while the checkbox is checked. The checkbox is
  not saved across launches.
- An app whose Dock icon has a badge shows the same text, as the Dock reports it ("3",
  "12", "•"), in a red capsule at its icon's top right: a circle for one character,
  wider for more, and cut off with an ellipsis past about four digits. Two running
  instances of an app have a Dock item each with the same bundle URL, so both show the
  badge of whichever item is read last. Apps not in the Dock, and windows, have none.
  The badges are read once each time the apps are listed (Cmd+Tab, Cmd+F, the preview),
  not followed while the switcher is open. The badge dims with a hidden app's icon but
  stays red when the icon turns gray, and stays while only the whitelist is listed.
  "Show Dock badges" in settings defaults to on; with it off neither the switcher nor
  the preview reads the Dock. Only the Dock's app items are asked for a badge. If the
  Dock cannot be read (not running or restarting, Accessibility not granted, a question
  left unanswered for 0.1 seconds, or the whole read taking longer than 0.2 seconds) the
  switcher opens without badges and logs the failure.
- While only the whitelist is listed, a green "Whitelist" capsule sits above the top
  row. When the filter is on but no whitelisted app is running, every app is listed
  and the panel looks as with the filter off.
- With the filter off, a small green dot above an icon means the app is whitelisted.
  With only the whitelist listed there are no dots; an app taken off the whitelist
  with Cmd+W turns gray instead.
- Cmd+F while the switcher is open toggles the filter itself and re-filters the list
  on the spot, keeping the selected app selected when it survives.
- Cmd+W while the switcher is open toggles the whitelist membership of the selected
  app: its dot comes or goes, or with only the whitelist listed it turns gray or back.
  The visible list is not re-filtered until the switcher closes.
- Cmd+Q while the switcher is open quits the selected app; it leaves the list once it
  has actually quit, so an app asking for confirmation stays listed. Its icon fades and
  shrinks out while the others slide together and the panel shrinks around them; the
  highlight stays on the same app, or moves to a neighbour when that was the one quit.
  On Finder it does nothing: quitting it closes every Finder window and the desktop
  icons.
- Cmd+Shift+Q while the switcher is open runs Batch Quit, the same as the settings
  button and the popover tile: it quits the running apps on the Batch Quit list, or with
  Quit set to Unlisted apps every running regular app not on it. Shift held to cycle
  backward makes a Q press a Batch Quit too, not a Cmd+Q. The list is saved apart from
  the whitelist, which plays no part: an app can be on both or neither. An empty list
  quits nothing, or everything in the second mode. Finder is never offered for the list
  nor quit, and neither is an app without a bundle identifier, in either mode: the list
  cannot name it, so there would be no way to keep it. Each app gets a normal quit, so
  one with unsaved changes shows its dialog and stays listed until it has quit; the
  others leave the list as they quit. An app that submitted launchd jobs of its own,
  like an updater, would stay in the Dock as running in the background after it quits.
  So once it has quit, Batch Quit removes those jobs, the ones the Dock's Stop Running
  in Background removes, but only after each has finished on its own: stopped, with exit
  status 0. A job that failed may be about to be relaunched to retry, as an updater does
  mid-install, so it is left alone. That way an update installed right after the quit
  still finishes. It checks once a second and gives up after two minutes, so an app kept
  open at its unsaved-changes dialog, or a job that keeps running or failing, stays as
  it is.
- Cmd+H while the switcher is open hides the selected app; it stays listed, and
  a second press does nothing.
- Esc closes the switcher without activating anything, including when pressed before
  the panel appears. Pending filter changes and shortcut feedback end with that
  opening; quit requests already accepted still run. Turning the feature off closes
  both panels and cancels their pending work. Taking Accessibility away closes an open
  switcher too, without activating anything, as no key would reach it any more.
- Cmd+` while apps are listed does nothing, rather than cycling the windows of the app
  behind the panel.
- Once the switcher has been open for 0.9 seconds, the panel grows a band along its
  bottom edge, its top edge and the icons staying in place, and a dark tray fades in
  there with the shortcuts, each key in a keycap and worded for the selection: ⌘W Add to
  Whitelist or Remove from Whitelist (left out for an app without a bundle identifier),
  ⌘F Turn Filter On or Turn Filter Off by the filter switch, ⌘H Hide (left out for a
  hidden app), ⌘Q Quit (left out for Finder), ⇧⌘Q Batch Quit and esc Cancel. The tray is
  centered and stays inside the panel: a hint that does not fit is left out, the ones
  earlier in that list kept longest, so a panel one icon wide still offers the shortest,
  ⌘Q Quit.
- Each shortcut says what it did for 1.2 seconds in the hints' place, on a tray of its
  own: Added to Whitelist or Removed from Whitelist; Showing Whitelist or Showing All
  Apps, or No Whitelisted Apps Open when the filter was turned on with none of them to
  list; Hidden, unless the app was hidden already; Quitting and the app's name; and
  for Batch Quit, Quitting and the number of apps asked to quit, or No Apps to Quit.
  Added to Whitelist and Showing Whitelist are green like the Whitelist capsule, the
  others dark like the hints. A shortcut pressed before the hints came in grows the
  band for its feedback, and the hints follow.
- With VoiceOver on, the switcher speaks the selected item when the panel comes and each
  time the selection moves: the app's name, with its Dock badge if it has one ("Mail,
  badge 3"), or the window's title. It also speaks what a shortcut did, in the words of
  its feedback. It stops when the switcher closes, and a quick switch says nothing. The
  speech is the switcher's own, asking for VoiceOver's voice settings, because VoiceOver
  is reported to ignore the announcements of an app that is not in front, which this one
  rarely is. So it does not reach a braille display, and the first one after launch
  starts up to a second late.
- With Reduce Motion on in System Settings, nothing slides: the highlight, the panel
  growing its band and a quit app's icon leaving are at their end at once. The fades of
  the panel, the hints and the feedback stay.
- Dragging the panel's left or right edge with the mouse changes its width by whole
  icons, the rows re-wrapping live; the panel stays centered. The horizontal resize
  cursor shows over the edge. The width is clamped between one icon and the visible
  screen width and remembered across launches; until the edge has been dragged once,
  the panel is about 70% of the screen wide. It is wider than that when its rows and
  the hint band would otherwise run past the screen's height.

## Windows

- Cmd+` / Cmd+Shift+` open the panel on the windows of the app that is frontmost at
  that moment, frontmost window first, and cycle forward and backward; releasing Cmd
  brings only the selected window to the front, unminimizing it if needed. A quick
  Cmd+` switches to the window behind the current one without showing the panel, as a
  quick Cmd+Tab does.
- The whitelist and the filter play no part: every standard window and dialog of the
  app on the current Space is listed, minimized ones included, and a standard window
  pinned above the others too, such as a video player's. Palettes, floating widgets and
  fully transparent windows are left out.
- Each window shows a thumbnail of its content, covered windows included, with its
  title under it (the app's name for an untitled window). A window shows its app's
  icon until its thumbnail arrives a moment after the panel opens; opening it again on
  the same app shows the last thumbnails at once and refreshes them, until another
  app's windows are listed. A minimized window keeps the thumbnail it had, or the icon
  if it was never captured.
- Each window sits in a dark card, the selected one ringed in the accent colour as
  Mission Control rings a hovered window, so the selection stands out on bright glass
  too. The cards have their own look and darkness in the "Window cards" row of the
  settings pane: Clear lets what is behind the panel show through the card's black
  fill, Frosted blurs it away first; the fill starts at 30%. With "Cards around
  windows" off, the thumbnails and titles sit on the glass and only the highlight
  marks the selection.
- Thumbnails need Screen Recording permission (System Settings > Privacy & Security >
  Screen & System Audio Recording); macOS asks the first time one is captured, when
  Cmd+` opens the panel or "Show preview" is checked with Windows selected in settings.
  Without it every window shows its app's icon.
- Arrows, the highlight, clicking a window, Esc and dragging an edge work as with
  apps; the panel width is the same one, so the thumbnails wrap to it. Cmd+Tab and the
  app shortcuts (Cmd+W, Cmd+F, Cmd+Q, Cmd+Shift+Q, Cmd+H) do nothing while windows are
  listed.
- If the app quits while its windows are listed, the switcher closes, as it does when
  the last listed app quits; another app quitting leaves the list as it is.
- The hints come in as with apps but offer only ← → Select, with ↑ ↓ once there is a
  second row, and esc Cancel.

## Code

`Sources/MacUtilities/Features/AppSwitcher/`, built by `AppSwitcherFeatureFactory`:

- `AppSwitcherFeature` coordinates: it turns each tapped key into a `SwitcherShortcut`
  (`getSwitcherShortcut`, pure over key code, modifiers and the layout's characters,
  which `Core/KeyTranslation.swift` looks up) and acts on it by its `SwitcherPhase`:
  closed, a `SwitcherOpening` collecting the presses that arrive before the list is
  loaded, waiting to show with a `SwitcherList` whose selection already moves, or open on
  one. The wait, `showDelay`, goes through a function it is handed. In the tap callback
  it only redraws the panel already up for a move or for Cmd+W (which also saves the
  whitelist), hides it or the preview, and asks an app to activate, hide or quit. The
  slower work (loading the list, building or growing the panel, raising a window, Batch
  Quit and announcing) is queued on the main queue through `SwitcherSession`s, renewed
  when the feature stops, when an opening starts or the switcher closes, and when the
  preview hides, so queued work for a panel or state that is gone does nothing.
- `SwitcherList` is the listed `SwitcherItems` (apps, or one app's windows), the row
  width and the selection, a value whose changes (advancing, moving between rows,
  removing an app, keeping the selected app across Cmd+F) return a new list.
  `SwitcherListLoader` loads it the same way for the switcher and the preview: running
  apps by recency, the whitelist filter, the row width from `SwitcherCellMetrics`, and
  each listed app's Dock badge, matched by its bundle URL.
- `SwitcherPreview` is the live preview beside the settings pane: it follows the
  settings stores, the settings window's focus and the checkbox, and steps aside while
  the switcher is up. `WindowThumbnailCache` keeps the thumbnails both share.
- The system is reached through `SwitcherWorkspace` (running apps, the activation order,
  windows, Batch Quit, the Dock's badges, and quit/hide notifications), `SwitcherScreen`
  (the visible size and thumbnail capture), `SwitcherAnnouncer` (speaking the selection
  and the feedback) and `SwitcherPanel`, with `SwitcherApp` and
  `SwitcherWindow` as the switcher's own notion of an app and a window. The real ones
  are `SystemSwitcherWorkspace` (NSWorkspace, `RecentAppsTracker` following the
  activations from the order of the windows on screen, `RunningApps.swift`,
  `SpaceWindows.swift` asking the window server for the open windows on every Space,
  `AppWindows.swift` listing an app's windows as `AppWindow`s through the accessibility
  API, `SwitchableWindows.swift` with the rules saying which of those windows count for
  Cmd+Tab and which Cmd+` lists, and `DockBadges.swift` reading the `AXStatusLabel` and
  `AXURL` of each `AXApplicationDockItem` in the Dock's `AXList`),
  `SystemSwitcherScreen` (ScreenCaptureKit), `VoiceOverAnnouncer` (a speech synthesizer,
  silent while VoiceOver is off), `GlassSwitcherPanel` and `RunningApp`.
- `GlassSwitcherPanel` is the window: it orders itself in and out, places itself
  (`getPreviewFrame` beside settings) and grows for the hint band, placing each new
  frame by the one it is moving to, not by where an animation has it. What it draws is a
  `SwitcherPanelContent`, which builds and updates the views from a `SwitcherState`
  without needing a window, aligned to the pixels of the screen whose scale the panel
  hands it when it builds them: a `SwitcherContentView` laid out from the top down by
  `SwitcherLayout`, `IconCellView` (with a `DockBadgeView` for a badged app) or
  `WindowCellView` (both `SwitcherCellView`s with a `SwitcherCardView`),
  `WhitelistBadgeView`, the `ResizeHandleView` strips and `HintBandView`, which shows
  the `ShortcutHint`s and, for a moment after a shortcut, its `SwitcherFeedback`. Sizes
  and colours are in `SwitcherMetrics`; the ones that differ between icon and window
  cells in `SwitcherCellMetrics`. `BackgroundCursor.swift` lets the panel show the
  resize cursor while the app is inactive.
- `SwitcherSettings` groups the stores, all in UserDefaults except the preview's:
  `WhitelistStore` (filter switch and whitelist), `BatchQuitStore` (list and mode),
  `SwitcherAppearanceStore` (hidden-app dimming), `DockBadgeStore` (the Dock badges
  switch), one `GlassStore` each for the app and window panels and their cards, a
  `SwitcherCardStore` per list's cards switch, `PanelWidthStore` (dragged width) and
  `SwitcherPreviewStore` (the transient preview checkbox and mode).
  `AppSwitcherSettingsView` draws the settings pane from them, with `GlassSettingsRow`,
  an `AppListPicker` per app list, the running apps from `RunningRegularApps` and the
  shared `KeycapsView`. `BatchQuitTile` is the popover tile, its feedback held in a
  `BatchQuitTileState`; `BackgroundJobs.swift` removes the quit apps' own launchd jobs
  after a Batch Quit, finding them with `lsappinfo` and removing them with `launchctl`.

`Tests/MacUtilitiesTests/` test it in-process: `AppSwitcherFeatureTests`,
`AppSwitcherKeyRoutingTests` (which presses are swallowed in each phase),
`AppSwitcherShowDelayTests` (what arrives between the press and the panel),
`AppSwitcherOpenPanelTests`, `AppSwitcherAnnouncementTests` and `AppSwitcherPreviewTests`
drive the feature through `AppSwitcherTestHarness` on fakes of the boundaries, the
keyboard layout and the wait before the panel (`SwitcherFake*`).
`SwitcherAppearanceTests` run the real `GlassSwitcherPanel` as `SwitcherTestGlassPanel`,
whose ordering in and out only flips `isVisible`, so no window reaches the screen (the
panel class is not `final` for this), and draw the rest into a `SwitcherPanelContent`.
`SwitcherSystemWorkspaceTests` post the workspace notifications in-process to check
`SystemSwitcherWorkspace`'s subscriptions, and the pure units have their own tests.

## Dev

Open the panel once without a keyboard, print its geometry, the Dock badges and how long
one read of the Dock took, capture it to `/tmp/app-switcher-smoke.png` once the hints
have come in and exit:

```sh
APP_SWITCHER_SMOKE_TEST=1 APP_SWITCHER_SMOKE_INDEX=3 \
  ./MacUtilities.app/Contents/MacOS/MacUtilities -filterEnabled 1
```

`APP_SWITCHER_SMOKE_INDEX` picks the selected app (default 1), the argument
`-filterEnabled 1` or `0` sets the filter for this run only, without saving it (left
out, the saved one holds), `APP_SWITCHER_SMOKE_WINDOWS=1` lists the frontmost app's
windows instead of the apps (pick an index below their count) and
`APP_SWITCHER_SMOKE_DARK=1` swaps the gradient behind the panel for a dark one. The line
starting `smoke: dockBadges=` shows what the Dock reported (by bundle URL), `dockReadMs`
how long that read took, whether the switch is on, and the badges the listed apps got
(by name). The smoke test reads the Dock itself just before the list is loaded, whatever
the switch says, so with the switch on the Dock is read twice and `dockReadMs` times the
first read. The capture is a screen-region capture of our own windows, so it needs no
Screen Recording permission but only shows the desktop and this app; the window
thumbnails need Screen Recording for the terminal running it. A gradient window is put
behind the panel first, so the glass has something to blur. The smoke test,
`AppSwitcherSmokeTest`, runs from the feature's start, so the App Switcher toggle must
be on.
