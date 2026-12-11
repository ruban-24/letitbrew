# Release notes

Snoozy keeps a Mac awake while selected local coding agents work.
It lets the Mac sleep when no tracked session is Working.
Releases before 2.0.0 were named Let It Brew, and their notes below keep that name.

v0.6.0 and later are open source under the [Apache License 2.0](LICENSE).
Releases are distributed as a
signed DMG, with Apple notarization attached, from
[GitHub Releases](https://github.com/ruban-24/snoozy/releases). Make sure that the DMG matches the SHA-256 published with the release.

---

## 2.0.0

Let It Brew is now Snoozy. Uninstall Let It Brew from Settings → About, then download Snoozy.

Snoozy is a little robot pet that keeps your Mac awake while your coding agents
work and naps when they're done. It does everything Let It Brew 1.0.1 did, plus
the additions below.

Let It Brew users:

- Snoozy is a new app with its own name and identity. It does not update Let It
  Brew, and it does not carry over Let It Brew's settings, agent connections,
  closed-lid service approval, or phone alert setup. Set them up again in the
  Welcome flow and Settings.
- Uninstall Let It Brew from its Settings → About first, so it removes its agent
  hooks and its closed-lid service. If you don't switch, Let It Brew 1.0.x keeps
  working, but it gets no more updates.
- The old `LetItBrew.dmg` download link now downloads Snoozy.
- The command is now `snoozy`. There is no `letitbrew` alias.
- Homebrew: `brew install --cask ruban-24/tap/snoozy`. The `letitbrew` cask is
  deprecated and points to `snoozy`.

Added:

- Snoozy shows its mood in the menu bar: asleep when no agent is working,
  awake (a slow bob and blink) while it keeps the Mac awake, an orange dot when
  an agent needs you, and its screen off with a slash when paused. It stays
  still under Reduce Motion and Low Power Mode.
- Four looks: Nightcap, TV-head, Cat-bot and Bear-bot. Choose one in
  Settings → General → Appearance; it changes right away.
- On a MacBook with a notch, Snoozy can sit beside the notch instead of in the
  menu bar ("Show Snoozy in: Menu bar / Notch"). Clicking it opens the same
  menu below the notch. It moves to the menu bar while the built-in screen is
  off, closed or not the main display, and stays beside the notch in
  full-screen apps.
- The Welcome flow. Opening Snoozy from Applications for the first time walks
  you through picking a look and placement, connecting your agents, and
  setting up the closed-lid service and launch at login. You can skip the
  closed-lid step, and if you quit halfway it picks up where you left off.
  Opened from anywhere but Applications, Snoozy asks you to move it there
  first.
- A Night sky app icon and an install window that says "Drag Snoozy to
  Applications".
- Keep-awake sessions from the menu: 30m, 1h, 2h, 4h, until a time you pick,
  or indefinitely, with +1h and End. `snoozy status` shows the running session.
- `snoozy hold -- <command>` keeps the Mac awake while a command runs.
  `snoozy hold --pid <N>` waits for another process, and a bare `snoozy hold`
  keeps it awake until Ctrl-C. Each one shows in the menu and follows the same power
  rules. If Snoozy is paused or not running, the command still runs and
  `snoozy` warns you.
- Install the `snoozy` command from Settings → General. It adds a link in
  `/usr/local/bin` and asks for your password.
- Desktop alerts, off until you turn them on in Settings → Alerts: an agent has
  waited on you for 30 seconds; an agent or a held command finished after at
  least 3 minutes; keeping awake stopped for the battery floor, connected
  power only, Low Power Mode or heat; and, off by default, Wi-Fi dropped while
  the lid was closed. Click an alert to bring the agent's app forward. Turn on
  Hide project names to leave out the folder and the program.
- Phone alerts through the free ntfy app. Setup takes three steps: get ntfy,
  type your topic (three easy words and four digits, such as
  `maple-otter-quiet-4821`), and Send Test. Android can scan a QR code
  instead. Phone alerts go out only when you are away from the Mac, unless you
  turn on Always send to phone. They send only the alert text, never prompts,
  questions or command arguments.
- Homebrew: `brew install --cask ruban-24/tap/snoozy` installs the same signed
  DMG and puts `snoozy` on your PATH. The app still updates itself.

Fixed:

- The menu header's second line wraps onto a second line instead of being cut
  off.
- Sessions running a day or more show days only, such as "22d", not
  "22d 16h".
- "Finish closed-lid setup" no longer flashes for a few seconds after launch.

Known limits:

- Codex needs one manual step: in Codex, type `/hooks` and approve Snoozy.
- While Wi-Fi is down, the Wi-Fi phone alert usually fails and is dropped. It
  still shows on the Mac.
- The QR code is for Android only. On iPhone, type the topic into ntfy.

---

## 1.0.1 (build 46)

Fixed:

- Opening Let It Brew's menu while a Claude, Copilot, Gemini CLI, or Qwen Code
  approval was waiting counted as approving it. The row switched to Working and
  kept the Mac awake, even with the lid closed, until you answered.
- A click or key press in the agent's terminal could do the same without
  answering the prompt.

Changed:

- Clicks and key presses no longer count as an answer. An approval now keeps the
  Mac awake only while the command you approved runs. Let It Brew sees the agent
  start it. A prompt that you deny, ignore, or leave on screen lets the Mac sleep.
- Approvals given from another device, such as through a remote session, now
  keep the Mac awake too.
- Let It Brew no longer reads when you last pressed a key or clicked. While an
  approval waits, it reads which processes that agent started, without their
  command lines.
- An approved MCP tool or web fetch starts no process. With the lid closed, the
  Mac can sleep before it finishes.

---

## 1.0.0 (build 45)

Let It Brew 1.0.0 supports nine local coding agents on macOS 14 or later.
The same app runs on Apple silicon and Intel Macs.
An awake hold prevents the Mac from sleeping while an agent works.
Hooks are signals that an agent sends about its work.

Added:

- Cursor, Gemini CLI, Qwen Code, and Kimi Code join Claude Code, Codex,
  OpenCode, GitHub Copilot CLI, and Pi. Turn on each agent in Settings → Agents.
- Closed-lid work uses Low Power Mode when no external display is connected.
  Let It Brew restores your exact energy mode when the lid opens or work stops.
  This includes High Power mode. Recovery also runs after a crash, restart, or
  uninstall. To turn this feature off, use Settings → Closed Lid.
- Supported questions and approval waits appear as "Waiting for your answer"
  or "Needs your approval". These waits let the Mac sleep.
  Codex and Cursor approval waits still keep the Mac awake.
- Click a session to bring its terminal, editor, or agent app forward.
  This opens the app, not a specific window or tab.
  It needs no Accessibility or Automation permission.
- Claude background shells, Monitor tasks, subagents, and scheduled work such as
  `/loop` can keep the Mac awake after a turn ends.
  The row reads "Monitoring background tasks", including with the lid closed.
  Monitoring ends when the work finishes, a new prompt starts, or the session
  or agent exits. If the session and its subagents send no signals for two hours,
  the Mac can sleep. The row then reads "No update in 2 h · Mac can sleep".

Changed:

- The compact menu puts waiting sessions first under Needs You.
  Expanded folders share a shaded block with their sessions.
  The header shows the battery and counts waiting, working, and monitoring
  sessions separately.
- Point at a session to show Stop Watching in place of its active time.
  Right-click the session for the same actions.
- Settings uses the General, Agents, Power, Closed Lid, and About tabs.
  Closed Lid contains the background helper controls.
  Check for Updates… is now in General.
- Agent switches stay available during connection changes.
  Quick changes no longer make the switches, status text, or footer flash.
  If you flip several switches, each agent keeps your last choice.
- Cursor, Gemini CLI, Qwen Code, and Kimi Code have their own icons.
  The OpenCode and Copilot icons stay visible in dark mode.
- Claude approval prompts let the Mac sleep once a notification proves that the
  prompt is on screen. Automatic approvals still keep the Mac awake.
- Claude, Copilot, Gemini, and Qwen send no signal when you approve a command.
  A key press or click in that session's app resumes the awake hold until the
  next signal. Pointer movement, scrolling, and input in Let It Brew do not count.
  Input in other apps does not count unless the session runs under tmux or screen.
- Cursor can also run Claude Code hooks. If only Claude Code is connected,
  Cursor work appears as Claude Code. If Cursor is connected, it appears once,
  as Cursor.

Fixed:

- Interrupting GitHub Copilot CLI ends its turn instead of leaving the Mac awake
  for up to 12 hours.
- The background service retries a failed sleep or energy-mode restore every
  five seconds, even after the app quits.
- The background service no longer crashes when its restore timer runs.
- Respect Low Power Mode no longer releases a hold because Let It Brew enabled
  Low Power Mode itself.
- Copilot keeps the Mac awake while an automatically approved tool runs.
  A failed or canceled tool returns the session to Working.
- An unanswered Claude or Copilot question stays "Waiting for your answer".
  A later permission notification no longer changes it to "Needs your approval".
- A Pi dialog at the idle prompt no longer appears as Waiting.
  Nested dialogs count as one wait. A new run clears an old wait.
- Claude conversation compaction, which shortens the saved context, no longer
  leaves an idle or canceled conversation Working.
  Manual `/compact` clears a turn left Working after Esc.
  Background monitoring continues.
- Codex compaction preserves the session state. Esc ends the turn in Codex 0.150
  or later through the new `Interrupt` hook.
- Codex subagents stop holding when their session ends, or when they send no
  signals during the next parent turn. Active subagents remain tracked.
- Let It Brew finds the Codex CLI inside newer ChatGPT and Codex desktop apps.
  This lets it read hook approval without a separate CLI installation.
  Thanks to @deepblueeeee.
- Claude background work follows the two-hour monitoring limit instead of
  holding for 12 hours without an update.
  The idle notification after a turn no longer releases ongoing background work.
- Claude subagents stop holding when the next parent turn no longer lists them.
  A completed subagent no longer counts itself as ongoing work.
- A session whose agent process exits disappears and stops holding the Mac awake.

Limits:

- Codex and Cursor do not provide a separate signal for a manual approval wait.
  These waits keep the Mac awake.
- Approval from another device sends no local key press or click.
  With the lid open, the Mac can sleep before the approved command finishes.
- Sessions under tmux or screen have no app to bring forward.
  Input in any app can count as approval for Claude, Copilot, Gemini, or Qwen.
- Claude sends no hook when Esc interrupts a turn. Gemini can also leave a turn
  Working after Esc during a tool.
  These sessions can hold until the next prompt ends, the session ends, a manual
  stop, or the 12-hour limit. Claude `/compact` and Gemini `/clear` also clear them.
- A Codex subagent that stops reporting during the final turn can hold until the
  session ends or the 12-hour limit.
- Remote, cloud, and SSH sessions are not tracked.

To update:

1. If you use v0.7.1 or later, choose Check for Updates… in Settings.
   In older versions, it is under About. In 1.0.0, it is under General.
2. If you use v0.7.0 or earlier, quit the app and replace it with the new DMG.
   Do not uninstall first. Your preferences, agent connections, and session data stay in place.
3. Restart open Copilot and Pi sessions to load the updated hooks and extension.
4. In Codex, run `/hooks` and approve the new Let It Brew `Interrupt` hook.
5. Restart Codex sessions that were open during the update.

## 0.8.3 (build 34)

Fixed:

- Claude parents waiting on background work become Idle when a subagent
  completion explicitly reports no remaining background tasks.
- Ending a Claude session clears its child sessions. Late hooks, concurrent
  updates, and interrupted cleanup no longer leave those children Working.
- Resuming an ended session keeps old child records from reappearing while
  preserving new work, active siblings, and other sessions.

Limitations:

- Claude interruptions without a subsequent completion event, permission
  waits, and background monitors still reported as running retain their
  existing behavior. Silence alone does not release an active hold.

Updating:

- v0.7.1 and later can install v0.8.3 from **Settings → About → Check for
  Updates…**. Users on v0.7.0 or earlier should quit the app and replace it
  manually using the DMG without uninstalling first.

## 0.8.2 (build 33)

Fixed:

- Toggling **Launch Let It Brew at login** no longer moves the surrounding
  settings while macOS processes the change. Progress stays beside the switch.
- Login-item errors appear in a popover with an **Open Login Items…** recovery
  action, keeping the settings layout stable during failures and retries.

Updating:

- v0.7.1 and later can install v0.8.2 from **Settings → About → Check for
  Updates…**. Users on v0.7.0 or earlier should quit the app and replace it
  manually using the DMG without uninstalling first.

## 0.8.1 (build 32)

Fixed:

- Working sessions and project folders keep their positions while concurrent
  agents report tool activity. Polling updates no longer animate the list and
  scroll area; newly working entries appear after the existing entries.
- An expanded project stays expanded when only one working session remains,
  avoiding a sudden switch to a flat row and a collapsed group on resumption.
- Hooks written during a session snapshot read no longer briefly disappear
  because their timestamps are newer than the start of that read.

Updating:

- v0.7.1 and later can install v0.8.1 from **Settings → About → Check for
  Updates…**. Users on v0.7.0 or earlier should quit the app and replace it
  manually using the DMG without uninstalling first.

## 0.8.0 (build 31)

Added:

- Pi coding-agent support for local CLI sessions on Pi 0.87.1 or later.
  Connect Pi in Settings → Agents, then restart Pi or run `/reload`.
- Pi tracks active work, input waits, retries, compaction, and completion.
  Concurrent sessions are tracked independently. Disconnecting removes only
  Let It Brew’s owned extension.

Fixed:

- Claude Stop events no longer keep the Mac awake solely because their
  background-task list contains completed, failed, cancelled, killed, or idle
  entries. Running and unknown statuses still preserve the awake hold.

Updating:

- v0.7.1–v0.7.3 users can install v0.8.0 from **Settings → About → Check for
  Updates…**. Users on v0.7.0 or earlier should quit the app and replace it
  manually using the DMG without uninstalling first.
- The signed, notarized, and stapled DMG and its SHA-256 checksum are available
  in the [v0.8.0 release](https://github.com/ruban-24/letitbrew/releases/tag/v0.8.0).

## 0.7.3 (build 30)

Changed:

- The available-update row now uses the same divider and hover highlight as the
  Settings and Quit actions in the menu popover.

Fixed:

- Choosing an available update from the menu popover now presents exactly one
  install confirmation. It no longer also opens Settings and presents a second
  confirmation there.

Updating:

- v0.7.2 can discover and install v0.7.3 directly from the menu popover or from
  **Settings -> About -> Check for Updates...**.

## 0.7.2 (build 29)

Changed:

- Shortened the menu popover's battery, power, Low Power Mode, thermal, and
  unavailable-power status titles so their meaning stays visible beside the
  enable switch. The battery safety state now reads **Battery limit reached**
  above **Your Mac can sleep normally** instead of truncating a full sentence.
- The popover header now uses the Let It Brew app icon as a consistent brand
  mark. The menu-bar flask remains state-aware, filling only while Let It Brew
  is keeping the Mac awake.

Updating:

- v0.7.1 can discover and install v0.7.2 from **Settings → About → Check for
  Updates…** using the corrected guided-DMG updater path.

## 0.7.1 (build 28)

Fixed:

- The one-click updater now accepts both the original two-entry DMG and the
  exact guided DMG layout introduced in v0.7.0. It still rejects unexpected
  files, altered presentation assets, unsafe symlinks, and an app bundle that
  is not an ordinary directory.
- v0.7.0 was withdrawn from the stable update channel after its guided DMG was
  found to be incompatible with the payload check inside earlier app versions.
  The check stopped the update before the installed app was changed.

Updating from v0.6.5 or earlier:

- The updater inside v0.6.5 and earlier cannot install the guided v0.7.1 DMG.
  Quit Let It Brew, download v0.7.1 from GitHub Releases, open the DMG, drag
  **Let It Brew.app** to **Applications**, choose **Replace**, and relaunch it.
  Do not uninstall first; settings and agent connections are preserved. This is
  a one-time manual replacement: future in-app updates use the corrected
  payload check. Anyone who installed the withdrawn v0.7.0 should follow the
  same steps.

## 0.7.0 (build 27)

New:

- Added Power & Display controls for connected-power-only operation, Low Power
  Mode, the battery floor, and whether displays may sleep while agents work.
- Added passive update discovery about 30 seconds after launch, throttled to one
  automatic attempt per day. Downloads still require confirmation.

Changed:

- Refreshed the menu and Settings around watched agents, active sessions, pause
  state, power constraints, and clearer helper recovery actions.
- Added a guided DMG layout for dragging Let It Brew into Applications.

Safety and reliability:

- System and display assertions are now managed separately, with explicit
  release-state confirmation and retry handling for the privileged helper.
- Update and uninstall failures now preserve the app and present recovery steps
  when cleanup needs another attempt.

Release gate:

- Automated source and distribution suites cover the release metadata and
  packaging contracts. The signed candidate still requires the full attended
  [release UAT](docs/ATTENDED-UAT.md) before publication.

## 0.6.5 (build 26)

Fixed:

- The one-click updater now receives the property-list output it requires when
  mounting a downloaded DMG. The mount command combined `hdiutil`'s `-quiet`
  and `-plist` options, so the mount succeeded but produced no property-list
  data. The updater then stopped at `mountDiskImage` with `The data couldn’t be
  read because it isn’t in the correct format.`

Updating:

- The broken mount command runs inside v0.6.4 and earlier, so those versions
  cannot install v0.6.5 automatically. Download and install v0.6.5 once from
  GitHub Releases. Settings and agent connections are preserved; subsequent
  in-app updates use the corrected mount command.

## 0.6.4 (build 25)

Fixed:

- The About pane now shows its full description. Extra top spacing added in
  v0.6.2 left too little room in the fixed-height Settings window, so SwiftUI
  compressed the description to one line and added an ellipsis. Removing that
  spacer restores the existing multiline layout without changing the window
  size.

Tested:

- The macOS app target builds after the layout change. The existing Swift and
  release-script suites continue to pass.

## 0.6.3 (build 24)

Fixed:

- The one-click updater now creates its private `Updates` workspace directory
  idempotently. The base directory lives at
  `~/Library/Caches/com.ruban24.letitbrew/Updates` and persists across updates,
  but it was created in a way that fails when it already exists. As a result the
  second and every later in-app update stopped at the `createWorkspace` stage
  with `The file “Updates” couldn’t be saved in the folder
  “com.ruban24.letitbrew” because a file with the same name already exists.` The
  first update on a machine succeeded; every one after it failed. Present since
  v0.5.0.

Updating:

- The broken step runs inside v0.6.2 and earlier, so once their update cache
  exists those versions cannot install v0.6.3 automatically. Fix it once, either
  way:
  - Remove the stale directory, then update from within the app:
    `rm -rf ~/Library/Caches/com.ruban24.letitbrew/Updates`, or
  - Download and install v0.6.3 once from GitHub Releases — the v0.6.3 build
    tolerates the existing directory.
  Settings and agent connections are preserved, and future in-app updates then
  work. Note: the app's Uninstall does not remove this cache directory, so
  uninstalling and reinstalling the same version does not clear it.

Tested:

- Regression coverage pins the idempotency contract: the old non-idempotent
  creation reproduces the exact `NSFileWriteFileExistsError` above on the second
  attempt, while the corrected creation accepts an already-existing base at
  owner-only `0700`. The existing update-transaction and direct-distribution
  suites continue to pass.

## 0.6.2 (build 23)

Changed:

- Unified the accent color to a single brewed purple. The Settings safety rows
  and the menu popover's flask mark now use the shared `BrewPurple` asset in
  place of the previous mix of orange and blue.
- The menu-bar status icon fills more of the flask when awake (0.62 of the
  glyph, up from 0.5) so the awake state reads as clearly filled against the
  empty idle outline at 18pt monochrome, where fill level is the only state
  signal.
- Minor Settings spacing above the app icon.

## 0.6.1 (build 22)

Fixed:

- The one-click updater now supplies Gatekeeper's required primary-signature
  context when assessing a downloaded DMG. This prevents the valid, notarized
  update from being rejected with `source=Insufficient Context` before mounting.

Updating:

- The affected updater is already inside v0.5.1 and v0.6.0, so those versions
  cannot install v0.6.1 automatically on affected macOS versions. Download and
  install v0.6.1 once from GitHub Releases; settings and agent connections are
  preserved. Future updates can then use the corrected updater.

Tested:

- The failure was reproduced against the byte-exact public v0.6.0 DMG. The
  contextless assessment failed with status 3, while the corrected command
  accepted the same DMG as a notarized Developer ID artifact.
- Regression coverage pins the primary-signature assessment contract, alongside
  the existing update transaction and direct-distribution suites.

## 0.6.0 (build 21)

New:

- Four optional, owned lifecycle-hook integrations: Claude Code, Codex,
  OpenCode stable 1.x, and GitHub Copilot CLI.
- Agent connections are explicit: choose **Connect** in Settings to install an
  owned hook integration, and **Disconnect** to remove it.
- OpenCode and GitHub Copilot CLI have native connection, lifecycle, menu,
  settings, and uninstall support alongside Claude Code and Codex.

Changed:

- Process, rollout, transcript, and ambient session observation have been
  removed. Only selected hook integrations can create managed activity.
- Public agent state remains only **Working** or **Idle**. Permission and input
  waits do not introduce extra public states.
- Grouped menu rows show the project folder instead of an internal session-ID
  fragment. Settings shows shared disconnected and restart guidance once, and
  the complete OpenCode logo is rendered without cropping or distortion.
- Hook installation, repair, disconnect, and uninstall are bound to exact
  recorded targets and preserve foreign agent configuration.
- Upgrades from a pre-v0.6 release carry forward only previously owned Claude
  Code and Codex connections. New OpenCode and GitHub Copilot CLI connections
  remain opt-in.

Tested:

- Attended OpenCode and GitHub Copilot CLI lifecycle UAT covered connection,
  Working/Idle transitions, questions and permissions, stop, disconnect, and
  owned-hook removal.
- Automated coverage includes the four-agent lifecycle contracts, concurrent
  session pressure, exact-target race resistance, uninstall preservation, and
  guarded update/distribution transactions.

Licensing:

- v0.6.0 and later use Apache License 2.0. The code remains open source, while
  [TRADEMARKS.md](TRADEMARKS.md) describes the distinct Let It Brew name, icon,
  and branding boundary for forks and redistributed builds.
- Signed app bundles contain exactly `LICENSE`, `NOTICE`, and `TRADEMARKS.md`
  under `Contents/Resources/Legal`, matching the repository files.

## 0.5.1

Fixed:

- Closed-lid setup now recognizes macOS’s current Background Activity approval
  response instead of showing a generic “Operation not permitted” error.
- When approval is needed, Let It Brew opens the correct System Settings pane,
  shows the exact steps (including the possible administrator password or Touch
  ID prompt), and checks again automatically when you return to the app.

Tested:

- Regression coverage includes the current `SMAppServiceErrorDomain` approval
  response and the existing legacy Service Management error mappings.

## 0.5.0

Stable release.

New:

- Adaptive concurrent-session rows: one Working session is flat, while two or
  more Working sessions in the same full folder path form an expandable group
  with collision-safe short IDs.
- Structural Codex lifecycle fallbacks discover active compacted continuations
  and subagents and observe completion or cancellation without decoding or
  retaining private content.

Changed:

- The public session model is now only **Working** and **Idle**. Idle sessions
  disappear on the next poll, while permission events preserve the prior state.
- The activity viewport uses one bounded outer scroll, one stable expanded
  repository at a time, and aligned flat and grouped rows.
- Session storage now uses bounded per-session locking, collision-safe filenames,
  and ordered terminal tombstones without putting hook failures in the agent's
  critical path.

Tested:

- The automated concurrent-session load qualifies 100 simultaneous sessions,
  including independent records, aggregate hold release, corruption isolation,
  grouping, and presentation.
- Signed attended validation covered mixed Claude Code and Codex sessions and
  accessibility at the default display scale.
- Manual release validation with macOS **Displays > Larger Text** scaling
  remains required.

## 0.4.1

New:

- A new Violet Signal identity across the macOS app icon, website artwork, and
  README hero. The potion now uses violet, indigo, and lilac instead of the old
  amber treatment.
- Concurrent Claude Code and Codex sessions in the same repository are tracked
  independently and presented reliably.
- Codex hook trust refreshes automatically after approval while preserving the
  explicit **Check Again** fallback.

Fixed:

- Uninstall confirmation, pause restoration, daemon reconciliation, and
  never-registered service handling are now stricter and more consistent.
- Launch-at-login and uninstall failures retain actionable diagnostics without
  treating ambiguous service errors as proof that the daemon is absent.

## 0.4.0

**Renamed from Brewkeeper to Let It Brew.** The bundle identifier, daemon label,
and application-support directory all changed with it. Preferences and session
records migrate on first launch.

New:

- **Settings → About → Check for Updates…** One confirmation downloads and
  verifies the signed DMG and checksum, safely preserves the actual registered or
  absent background-service state, installs through the guarded transaction, and
  relaunches without removing settings or session records.
- **Settings → About → Uninstall Let It Brew…** Releases holds, reconciles and
  unregisters any real background service even when the closed-lid preference is
  off, disconnects agents, removes local data and preferences, and moves the app
  to the Trash.
- New app icon, and a menu-bar glyph rendered as a template image so it follows
  the system appearance correctly.
- Polished menu bar and settings presentation.

Fixed:

- A registered background service is no longer treated as absent just because the
  closed-lid preference reads off. That *stranded* state previously caused
  uninstall to skip teardown.
- An unreachable daemon connection is no longer taken as proof the daemon never
  existed.
- Uninstall reports a Trash move that did not actually happen instead of claiming
  success.

## 0.3.0

Released as **Brewkeeper**. First publicly documented release.

- Observes local Claude Code, Claude Desktop Code, Codex CLI, and Codex app
  sessions.
- Holds only while at least one observed session is working. Ordinary questions,
  completion, stop, lost-session, pause, battery, and thermal states release the
  hold.
- Keeps native approval prompts protected until their tool finishes.
- Persistent **Pause** and explicit **Resume** actions.
- Connects supported agents automatically while preserving unrelated Claude and
  Codex configuration. Unsafe configuration is left untouched.
- Disconnecting an agent immediately hides its sessions and prevents them from
  keeping the Mac awake, without deleting the underlying session records.
- Closed-lid work through a signed background service with exact `SleepDisabled`
  baseline restoration and crash/reboot recovery.
- Authenticates the background service by protocol, version, build, signing
  identity, and exact Code Directory hash. A stale service is replaced only after
  that same authenticated service proves it is reconciled and quiesces.
- Staged, verified, same-volume atomic upgrade with rollback after any post-swap
  failure.
- No account, cloud service, telemetry, or user notifications.

Earlier internal builds were developed under the name **Sandman**.

---

Current installation and product details are in [README.md](README.md). See
[SUPPORT.md](SUPPORT.md) for troubleshooting, [docs/PRIVACY.md](docs/PRIVACY.md)
for local data, and [docs/ATTENDED-UAT.md](docs/ATTENDED-UAT.md) for release
validation.
