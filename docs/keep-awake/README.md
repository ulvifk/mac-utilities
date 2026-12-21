# keep-awake

Feature of `MacUtilities.app` that keeps the Mac awake from the menu bar, the port of
a `caffeinate -d` plus `pmset -a disablesleep 1` shell script. The menu bar popover
gets a Keep Awake tile while the feature is enabled; its round toggle fills orange
while active, and the menu bar icon turns into a coffee cup.

While active the app holds a power assertion of its own (no `caffeinate` process) and,
with "Keep awake with the lid closed" on, also runs `sudo -n /usr/bin/pmset -a
disablesleep 1`, so closing the lid does not sleep the machine. The assertion is
`PreventUserIdleDisplaySleep` in that mode, like `caffeinate -d`; with the lid switch
off it is `PreventUserIdleSystemSleep` and no `pmset` call is made, so only idle
sleep is held off and the display may still sleep.

## The tile

- The round toggle turns Keep Awake on for the "Turn off after" time, or off again.
  Its subtitle reads "Off", "Turning on…", "Restoring sleep…", "On, never turns
  off", or counts down the time left second by second, "1:29:05 left".
  With the power option on, a session paused on battery reads "Waiting for power".
- Under it, the chips 30 min, 1 hr, 2 hr and ∞ (Never) turn Keep Awake on for that
  long from now; the one in use is filled orange. A chip clicked while it is on starts
  it over for the new time, re-reading both settings. The chip clicked also becomes
  "Turn off after" in the settings pane, so the round toggle and the `toggleKeepAwake`
  hotkey use that time from then on.
- Below the chips, "Only while connected to power" changes the same saved option
  as the settings pane. It is always enabled, including while Keep Awake is off.
  Changes apply immediately to an enabled session; while off, they set the
  preference for the next session.

A set time ends on a one-shot timer at the deactivation date, at most about a second
late, on the wall clock, so a Mac that slept past it turns Keep Awake off on waking.

If restoring sleep fails, the tile stays on and shows a warning. The app retries
every five seconds; clicking the round toggle retries immediately. A duration chip
waits until the previous session restores sleep, then applies the latest requested
duration. Further clicks update the pending request; power commands run one at a
time. The commands complete asynchronously, so the keyboard tap and menu remain
responsive while a command is pending.

## Settings pane

- Turn off after: 30 min, 1 hr, 2 hr or Never, side by side in one segmented
  control; the chips set it too.
- Keep awake with the lid closed: on by default. The line under it says it runs
  `pmset` as root and what is held off without it.
- Only while connected to power: off by default and saved across launches. With it
  on, disconnecting external power releases the assertion and restores lid-closed
  sleep. The session waits on battery; the tile toggle, duration chips and hotkey
  can enable it, but cannot hold off sleep until external power returns. Reconnecting
  resumes the enabled session with its original deadline. Turning it off manually,
  disabling the feature or reaching the deadline clears that session, so reconnecting
  cannot turn it back on.

The duration and lid options apply the next time Keep Awake is turned on. The power
option applies immediately, including to an active session. Turning it off allows
an enabled session to resume on battery.

## What is restored, and when

`pmset -a disablesleep 1` outlives the process that set it, so it is put back to `0`:

- when Keep Awake is toggled off, its time is up, the feature is switched off in its
  settings pane or the app quits. SIGTERM, which `install.sh` and `uninstall.sh` send,
  quits like the Quit button. Quit stops enabled features, then waits for
  outstanding Keep Awake commands before allowing the app to exit, including
  cleanup still owned by a disabled feature. From the moment Quit stops it, Keep
  Awake ignores the toggle and the duration chips, so no session starts while the
  app is on its way out;
- when external power is disconnected with "Only while connected to power" on,
  including when an activation command is still in flight;
- when the app dies any other way: activating spawns a child watchdog shell that
  outlives the app and checks for exit every five seconds. After exit it runs
  `sudo -n /usr/bin/pmset -a disablesleep 0`, retrying every five seconds until
  successful. Deactivation stops the watchdog only after restoration succeeds;
- at the next launch, when neither happened, such as after a power loss or a kernel
  panic, which no process survives.

For the last one, the app records its pid in its preferences, under
`keepAwakeLidClosedSleepDisabler`, before it runs `disablesleep 1`, and clears it only
after `disablesleep 0` succeeds or `disablesleep 1` is refused. A record found at launch
therefore means sleep may still be disabled, and the app restores it, also while Keep
Awake is switched off in its settings pane:

- It ends the leftover like a session of its own: the tile reads "Restoring sleep…", a
  refused restoration shows the warning and is retried every five seconds, and Keep
  Awake turned on meanwhile begins only once sleep is restored. The record stays until
  then, so a restoration that never succeeds is tried again at the next launch.
- It first replaces the watchdog of the recorded process with one of its own. An app
  reopened right after a crash would otherwise have the old watchdog restore sleep
  under a session just started.
- If the recorded process is another running instance of the app, such as the installed
  app during a smoke test, sleep is left to that instance.

macOS decides whether a closed lid sleeps the Mac only on lid, power-source and
display changes. When one of those ends a lid-closed session, such as unplugging
with "Only while connected to power" on, macOS decides while `disablesleep` is still
`1`, and restoring it does not make it decide again. So once restoring succeeds, and
no session that keeps the lid awake follows it, the app reads `AppleClamshellState`
and `AppleClamshellCausesSleep`, macOS's own verdict on whether a closed lid sleeps,
from `IOPMrootDomain`. If the lid is closed and that verdict is yes, it sleeps the Mac
with `IOPMSleepSystem`, as macOS would have without Keep Awake. The log shows both values
and the decision, and a failed call.
This covers toggling off, the auto-off timer, unplugging and switching the feature off.
The verdict is no while an external display is connected on AC power; macOS keeps
the Mac in closed-display mode and decides again on the next display or power change.
An external display on battery does not keep the lid awake, and neither does the
placeholder display WindowServer brings online when no real display is left. Quit never
sleeps the Mac, so a log out, restart or shut down cannot turn into a sleep.

The power assertion, watchdog, session and coffee-cup icon remain active when
restoration fails. The app keeps retrying even after the feature is switched off;
if restoring sleep still fails during Quit, the watchdog takes over after exit.
An activation already in flight finishes before an off request or Quit restores
sleep, so a late `disablesleep 1` command cannot undo cleanup. This also applies
when the auto-off timer expires.

The watchdog watches app exit rather than command completion, which leaves a
limitation: an abrupt kill during a slow activation can let the unfinished command
disable sleep after the watchdog has restored it. Sleep then stays disabled until the
next launch restores it. Graceful Quit waits for the command and avoids this race.

After a power loss or kernel panic during a session, `disablesleep` stays `1` until the
app launches again, at login when it is a login item, or `uninstall.sh` runs.

`uninstall.sh` runs `pmset -a disablesleep 0` once more after the app has quit, in case
restoring was refused or the app was killed while active, then ends a watchdog left
behind, which could never succeed once the sudoers line is removed, and only then
removes that line.

## The log

Keep Awake logs under the category `keep-awake`, so when it turned on and off, and why,
can be read without `pmset -g log`:

```sh
log show --last 1h --predicate 'subsystem == "com.ulvifk.mac-utilities" and process == "MacUtilities" and category == "keep-awake"'
```

It records each request with where it came from (the popover toggle, a duration chip
or a hotkey) and its auto-off, lid and power options; the session beginning or being
refused; the session ending with its cause (toggled off, deadline reached, not
connected to power, replaced by a new session, feature switched off, quit, left
disabled by an earlier process); entering and leaving "Waiting for power"; each
`pmset -a disablesleep` with sudo's exit status;
each refused restoration and retry; the power assertions and the watchdog's pid; power
source changes; and after a lid-closed session, `AppleClamshellState`,
`AppleClamshellCausesSleep` and whether the Mac was put to sleep.

When launch finds sleep recorded as disabled, it records which process left it so and
that it is being restored, and whether that process's watchdog was terminated or no
longer running; or that the sleep is left to another running instance, with its pid.

## The sudoers line

`pmset -a disablesleep` needs root. `install.sh` writes
`/etc/sudoers.d/mac-utilities-pmset` with

```
<user> ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1
```

for the installing user, after checking it with `visudo -c`; nothing else can be run
through it. `uninstall.sh` removes the file. Without it sudo refuses the `pmset`
call, Keep Awake stays off with nothing held, and the tile's subtitle turns orange,
"Couldn't keep a closed lid awake: run install.sh, or turn the lid option off in
Settings", until the next time it is turned on.

## Code

`Sources/MacUtilities/Features/KeepAwake/`: `KeepAwakeFeature` publishes the current
`KeepAwakeSession` to `KeepAwakeTile`, its tile in the menu bar popover, and ends it
on the one-shot timer. One transition task processes the latest requested session
without canceling external commands; the session holds the power assertion and,
with the lid switch on, the watchdog and the record of disabled sleep.
`KeepAwakePreferences` keeps the `KeepAwakeAutoOff` choice, lid switch and power option
in the UserDefaults it is given, for `KeepAwakeSettingsView`, the settings pane's
section, and the tile's chips, along with that record. `main.swift` calls
`restoreSleepLeftDisabled()` at launch, whether or not the feature is enabled.
The feature keeps the requested session while it waits on battery and runs its
deadline timer independently of sleep-restoration retries.

The feature and its sessions reach macOS only through what they are given:

- `PowerManagement`: power assertions, `pmset -a disablesleep` through sudo, the
  watchdog, whether a process is another instance of the app, the clamshell verdict, `IOPMSleepSystem`, and the external power source
  with its change notifications. `SystemPowerManagement` implements it with IOKit and
  the processes `LidClosedSleepCommands.swift` builds.
- `WallClock`: the current time and work scheduled at a date, for the auto-off
  deadline and the restoration retry. `SystemWallClock` schedules on a timer with a
  wall deadline and a second of leeway; `asyncAfter` ran up to a minute late.

`KeepAwakeFeatureFactory` builds the feature on the real implementations and the
app's standard UserDefaults. The tests in `Tests/MacUtilitiesTests/KeepAwake*.swift`
drive the feature in-process on `FakePowerManagement` and `FakeWallClock`, with
preferences in a throwaway defaults domain; the watchdog test runs the real shell
script against a fake `sudo`.

App-owned Quit and reopening requests use `ApplicationTermination` to enter AppKit
through its run loop, so queued UI actions finish before deferred Quit waits for
cleanup. So does SIGTERM. A request made while the app is already quitting is ignored:
AppKit would otherwise end the app at once, before the cleanup is done. Native system termination requests use the same deferred cleanup.
