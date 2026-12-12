# Architecture

Snoozy installs a privileged background service that changes a system-wide
sleep setting. That is a lot of trust to ask for, so this document explains what
runs, what each piece is allowed to do, and how the app proves it is talking to
the right service.

## The pieces

| Target | Kind | Responsibility |
|---|---|---|
| `LetItBrewApp` | Xcode-only | SwiftUI/AppKit menu bar, settings, live I/O. |
| `LetItBrewAppCore` | SwiftPM library | Pure app policy and state machines. No I/O. |
| `LetItBrewCore` | SwiftPM library | Hooks, session records, power primitives. |
| `LetItBrewDaemon` | Xcode-only | The privileged launchd daemon executable. |
| `LetItBrewDaemonCore` | SwiftPM library | XPC protocol, hold coordination, sleep control. |
| `snoozy` (`Sources/letitbrew`) | SwiftPM executable | The `snoozy` command: the CLI shim that agent hooks invoke, plus `hold` and `status`. |
| `LetItBrewAlerts` | Xcode-only framework | The app's only UserNotifications code. |

`LetItBrewApp` and `LetItBrewDaemon` are deliberately thin. Anything worth
testing lives in one of the three `*Core` libraries, which is why `swift test`
covers real behavior and not just plumbing. The tradeoff is explicit and it
matters: **`Sources/LetItBrewApp/` is not a SwiftPM target**, so `swift test`
never compiles or runs the live URLSession download, DMG operations, SwiftUI
confirmation flow, AppKit quit, or relaunch report. `xcodebuild` proves only
that those compile. See [ATTENDED-UAT.md](ATTENDED-UAT.md) for what covers them.

## How a session becomes an awake hold

```
agent lifecycle event
  ↓  agent runs the installed hook command
snoozy hook <agent> <event>       (Sources/letitbrew)
  ↓  HookPayload parses the event from stdin
HookReducer.reduce(...)           → .set(working|waiting|idle) or .end
  ↓
SessionStorage                    → one JSON record per session, on disk
  ↓  the app polls, roughly once a second
Decision.decide(sessions, settings, power)
  ↓
hold or release
```

`HookReducer` maps individual lifecycle events, while `HookSessionUpdater`
reconciles related Claude parent and child records. They reduce every supported
adapter to **Working**, **Waiting**, or **Idle** (or remove a terminal record).
Waiting means the agent is blocked on the person: a question, or an approval
prompt that a hook proves is shown to them. Its detail token says which. It is
stored as `awaiting_input`, because pre-0.5 records used `waiting` with other
semantics and remain unsupported.

The common lifecycle mapping is:

- `SessionStart` maps to **idle, not working**, except `source=compact`, which
  follows the compaction rule below. A session that has never been
  prompted emits no further events, so treating it as working would hold the Mac
  awake for as long as that process lives. Claude's `SessionStart` is Idle only
  for `startup`, `resume`, and `clear`; any other or missing source returns no
  effect, so a source fired inside a running turn cannot release its hold.
- `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, and `SubagentStart` set
  **Working**.
- `PreCompact`, `PostCompact`, and `SessionStart(source=compact)` return no
  effect, preserving the prior state. Claude and Codex also compact at an idle
  prompt (`/compact`, and Claude's idle auto-compaction before the prompt cache
  expires) and emit `PreCompact` alone when a compact aborts; no `Stop` follows
  either. A compaction inside a turn stays Working until that turn's `Stop`.
  Claude's `PostCompact` with `trigger: manual` sets **Idle**: a manual compact
  runs only at the idle prompt, so it also clears a turn an interrupt left
  Working. A parent in the monitoring sub-state keeps it.
- Codex's `Interrupt` sets **Idle**. It is the only hook an Esc-cancelled Codex
  turn fires.
- `Stop` and an `idle_prompt` `Notification` set **Idle**. Idle sessions
  stop contributing to the hold on the next one-second app poll. A `Stop`
  that still reports work enters the **monitoring** sub-state of Working,
  shown as "Monitoring background tasks": agent-class work (a subagent,
  teammate, workflow, or unrecognized type) with detail `background-agent`,
  shell-only work (`shell`, `monitor`, `local_bash`, `background_shell`) with
  detail `background-shell`, and, with neither, a non-empty `session_crons`
  with detail `scheduled-tasks`. Monitoring ends at the work's own edge: a
  later Stop or `SubagentStop` inventory that lists nothing, a new prompt,
  `SessionEnd`, or the agent process exiting. `MonitoringLease` bounds it and
  every subagent's own record: `decide()` stops counting them once the
  session family, the parent and all its subagents, has sent no hook for
  `Settings.monitoringHoldLimit` (two hours), with the reason "monitoring
  hold expired". Any hook in the family renews the lease, a `SubagentStop`
  that leaves other agents running included. The row then reads "No update in
  2 h · Mac can sleep" until its next hook or eviction. A complete Stop
  inventory also deletes child records it no longer lists as working.
  Claude's `idle_prompt`, sent about a minute after every turn ends, and a
  manual `/compact` keep a monitoring record unchanged. A Stop or edge that
  only enters or renews monitoring does not bring back a session the person
  stopped watching. `StopFailure` is Idle.
- Question tools (`AskUserQuestion` for Claude, `request_user_input` for Codex,
  and Copilot's `ask_user` family) set **Waiting** at `PreToolUse`; the answer's
  `PostToolUse` sets Working again. OpenCode and Pi input requests and
  OpenCode permission requests also set Waiting. Copilot's `PermissionRequest`
  keeps the prior state unless it names the question tool, because it fires
  before allow rules decide; its `permission_prompt` and `elicitation_dialog`
  notifications set Waiting.
- Claude's `permission_prompt` `Notification` sets **Waiting**. Claude sends it
  only after its prompt has waited on screen for about six seconds, so a
  request another hook or auto mode settles never sends it. Claude and Copilot
  send the same notification for their question dialogs, so a session already
  Waiting on a question keeps that question: its answer is a hook, whereas an
  approval wait holds only while its approved command runs. `PermissionRequest`
  for Claude and Codex returns no effect: both run it before another hook, auto
  mode, or Codex's auto-reviewer decides, so it does not prove a person is
  being asked. Cursor sends no signal for a prompt on screen, so like Codex its
  approvals stay Working. Gemini's `ToolPermission` and Qwen's `permission_prompt`
  set Waiting, and hold while the approved command runs, as with Claude. Kimi's
  `PermissionRequest` sets Waiting and its `PermissionResult` reports the answer.
- `SubagentStop` and `SessionEnd` remove the addressed active record. For Claude
  and Codex, a parent `SessionEnd` also removes its children. Codex can omit a
  child's `SubagentStop`, so a Codex parent `Stop` or `Interrupt` also removes children that
  sent no hook since the turn's `UserPromptSubmit`; a child heard during the
  turn may still be running and waits for a later `Stop` or `SessionEnd`. The
  latest prompt starts the turn even when an earlier turn ended without a hook.
  The parent records that cutoff as `stale_child_cutoff`; session scans and
  later child hooks honor it, so an interrupted cleanup cannot leave those
  children Working. `SubagentStop` can make a
  parent still Working from `Stop` Idle when its explicit background-task
  snapshot, judged without the stopping child's own entry, reports no
  remaining work, and keeps it monitoring when shells, other agents, or
  session crons remain; each such edge renews the family's monitoring lease. Missing snapshots and parents with newer foreground activity
  retain their state.

Claude and Codex hook updates acquire a bounded family lock before any per-record lock.
This serializes terminal cleanup with child writes. The parent's existing
terminal marker rejects late child updates, including children not previously
seen, until a new session-start or prompt event reopens the parent. Other agents
keep their existing per-record update semantics. Session scans also honor the
parent terminal if child-file cleanup was interrupted. The optional numeric
`reopened_at` field preserves sub-second ordering after a proven terminal/reopen;
initial or legacy parent records have no such cutoff. Readers retain children
when a parent's state is missing or unreadable. Claude tracking remains hook-only;
no process polling, transcript inspection, or silence-based early release is
used to guess whether an interrupted Claude turn finished. A Waiting parent is
still inside its turn, so a Codex `Stop` or `Interrupt` from Waiting sweeps
silent children too. The sweep's turn start is the latest prompt whenever it is
known, because a wait and its answer move `stateChangedAt` inside the turn.

The hook CLI records the agent's process ID by walking its parents past shell
wrappers (`sh`, `bash`, `zsh`, `env`, and similar). The ID lets the menu
bring the agent's app forward, and it names the app whose input can answer an
approval that sends no hook. A Working or Waiting session whose agent has
exited neither shows nor holds: a wait can no longer be answered, and an agent
that quit without `SessionEnd` has no work left. The check asks the kernel
about that one recorded ID (`SessionStore.excludingExitedAgents`, shared by
the app, `snoozy watch`, and `snoozy status`); a process another user
owns counts as alive, and a record without an ID keeps the hook-only behavior.
A hook whose ancestry walk fails carries the record's previous ID only while
that process is still alive, because the hook itself proves an agent is
running: a resumed session must not inherit the dead ID of an earlier process.
The ID never affects eviction, and it affects the hold only through those
rules.

Each adapter's exact source-event vocabulary is frozen in
[AGENT-HOOK-CONTRACTS.md](AGENT-HOOK-CONTRACTS.md); unsupported source events do
not infer a state.

`Decision.decide()` is a pure function over sessions, manual keep-awake
demands, settings, power state, running approved commands, and whether
Snoozy owns the current Low Power Mode. It is
where the battery floor and thermal release live. `PowerState.trusted` exists
so a *failed* IOKit read is never mistaken for "this machine has no battery" —
an untrusted reading must not bypass the battery floor.

Manual keep-awake demands are a separate input from agent sessions: they have
no `AgentID`, never appear in hook install, uninstall, or doctor, and are not
bounded by `MonitoringLease`. There are two kinds. A `snoozy hold`: the
CLI runs the command in the same terminal and process group and writes one
record (PID, label, start time) to `~/Library/Application Support/Snoozy/holds/`,
removing it when the command exits. `hold --pid N` and bare `hold` write the
same record for the CLI's own PID and wait in a kqueue for N's exit or for
SIGINT, SIGTERM, or SIGHUP; N may belong to another user. Before reaping a
held command, `hold -- <command>` also writes its exit status to
`hold-results/` beside that folder, which the app reads once for the finished
alert. The app reads `holds/` on its poll and drops records whose process has
exited, so a killed CLI leaves nothing behind.
A manual session, started from the menu's Keep awake row, lasts until its
deadline or until it is ended. `LetItBrewPauseController` owns it beside Pause,
last action wins: starting a session clears Pause, and pausing ends it. It is
stored in `~/Library/Application Support/Snoozy/manual-session.json` with
the boot session UUID (`kern.bootsessionuuid`), so it resumes after a relaunch
or update on the same boot and is discarded after a reboot or once expired;
`snoozy status` reads the same file.
A live demand counts like a Working session and passes through the same power
rules; `Decision.wantedBy` records what wanted the hold and `Decision.releasedBy`
the power rule that released it, so the menu and alerts can explain a release.
The one delay to a release: when the poll that releases the system or lid
hold also sends phone alerts (a finished or stopped alert, say), the app keeps
the old hold until those sends are sent or dropped, for at most 15 seconds
(`PhoneAlertHoldGrace`), so a closed-lid Mac does not sleep mid-send.

A Waiting session releases the hold, with no grace period. Every question,
and every OpenCode and Pi wait, reports its answer with a hook. Approving a
Claude, Copilot, Gemini, or Qwen prompt fires no hook before the approved tool
finishes, so for those approvals `RunningApprovals` looks for the approved
command itself. Each of these agents runs a tool command as a direct child that
leads its own process group, so cancelling can stop the command's whole tree:
Claude's command shell, Copilot's and Qwen's `bash -c` (or the program it
becomes), and Gemini's detached or pseudo-terminal shell. The agent's own
helpers, such as `caffeinate`, MCP servers, and update checks, stay in the
agent's group. While a wait lasts, the app reads the children of that session's
agent process from the kernel's process table, with no command lines, and the
session holds, shown as Working, while one of them leads its own group, started
no earlier than the wait (less three seconds for Claude, whose notification
arrives about six seconds after its prompt, and one second for the others),
and has run for at least two seconds. Hooks also lead their own groups but
finish well within that; a hook that runs longer shows Working only while it
runs. Nothing is remembered between polls, so the hold ends when the command
does, and a command from an earlier approval that is still running does not
answer a newer wait. Clicks and key presses are never read: they cannot tell an
approval from a stray click, and a stray click must not keep a Mac awake. A
wait whose agent process is unknown, or whose process table cannot be read,
releases. An approved MCP tool or web fetch starts no process, so with the lid
closed the Mac can sleep before it finishes.

"Respect Low Power Mode" releases on Low Power Mode only when it is the
person's own. While Snoozy's closed-lid switch is confirmed, `decide()`
ignores Low Power Mode on the current power source unless that source was
already in Low Power Mode before the switch; the daemon reports those sources
in its reply. While a request is in flight, and for three seconds after any
request completes or a connection that may have switched is replaced, it is
ignored too, because ProcessInfo can lag the change. Every other safety gate
still applies.

The app-level presentations are deliberately separate from the agent session
states:

| State | Meaning |
|---|---|
| **Keeping your Mac awake** | At least one local agent is Working, subject to safety gates. |
| **Agents are waiting for you** | No agent is Working, and at least one is Waiting; the Mac may sleep. |
| **Your Mac can sleep** | No observed local agent is Working or Waiting; Idle sessions are hidden. |
| **Snoozy is paused** | Sessions are still observed, but Snoozy owns no hold. |

## Concurrent session storage and observation

`SessionStorage` writes one atomic JSON record per active session. Concurrent
read/modify/write updates for the same session use a bounded per-session lock;
different session IDs do not share one global mutation lock. Session IDs are
untrusted, so changed, empty, or truncated filename stems receive a deterministic
digest suffix. That keeps common sanitization collisions from merging separate
records and gives the record and lock the same bounded, allowlisted name.

Terminal updates commit an ordered tombstone at the active record path before
moving it under the secured `.locks` directory. The tombstone prevents an older
concurrent event from resurrecting a completed session, while keeping terminal
entries out of the app's one-second active-record scan. A newer legitimate event
for the same ID replaces the tombstone under the same lock.

The hook command deliberately returns success even when decoding, locking, or
updating fails. Agent hooks are in the user's critical path, so a Snoozy
storage problem must not block the agent. This fail-open CLI boundary means the
event may be missed; it does not bypass the app's battery, thermal, pause, power,
or daemon safety gates and is not evidence that the hold changed.

The deterministic automated pressure harness qualifies 1, 10, 15, 50, and 100
round-robin sessions across all supported agents. It covers independent record
identity, old-event/new-event ordering, selected-agent visibility, child-session
isolation, aggregate hold release only after the final Working session becomes
Idle, corrupt-record isolation, grouping, and presentation.

## Adaptive activity menu

Working and Waiting sessions become menu rows; Waiting rows show an orange
"Waiting for your answer" or "Needs your approval". A session keeps its row and
position as it moves between the two. Group badges count each, as in
"1 working · 2 waiting". Clicking a row whose agent process is known brings
forward the first regular app among the agent's ancestors (a terminal, editor,
or the Claude or Codex app). When none is, the process launchd started at
the root of the lineage is consulted: a detached terminal host such as Orca's
is matched by the app bundle that holds its executable, by location or bundle
identifier, and iTerm2's server, which runs from a copy outside its bundle, by
name. Tools below the root are never matched, because an agent may itself ship
inside another app's bundle.
Activation is app-level only: no Accessibility or Automation access is
requested, so a specific window or tab is not selected, and sessions under
tmux or screen have no reachable app. Snoozy opens the running app through
LaunchServices, as `open -a` does, so its windows come in front of another
app's overlapping window. Snoozy is not the active app when an alert is
clicked, so it has no activation to yield. If LaunchServices fails, or the app
has no bundle, Snoozy yields activation to the app and asks for all of its
windows, then asks directly.

Each full folder path is one row, with one button per session that shows the
agent's logo and active time. The full standardized path is the grouping
identity, so same-named folders at different paths stay separate rows. A session
that waits for an approval or an answer leaves its folder row and gets a row of
its own under **Needs You**; its siblings stay where they are. Idle sessions show
only beside Working ones, and a folder whose sessions are all idle or past their
monitoring limit sits below a divider. `MenuBoardLayoutPolicy` makes these
decisions for both the menu and the open notch.

`MenuBoardPlan` fixes the rows, button widths, and line breaks when the surface
opens. Until it closes, polls update times, states, and IDs in place. A session
that ends leaves its slot empty, and new sessions wait for the next opening, so
no target moves under the pointer. Surviving sessions and folders keep their
order across polls; recency decides the initial and newcomer order.

Clicking a button brings the session's app forward. Pointing at it or focusing
it opens a card with its state, its short ID, and **Stop tracking**. Short IDs
are the last four letters or digits of the agent's own session ID, with a
hash-based fallback for duplicates. They show only in the card, never on the
board, so two sessions with the same agent and time have identical buttons that
keep their order. VoiceOver speaks the short ID for every session. Short IDs are
labels only: actions always use the full record ID.

The board is capped at 320 points, and one outer vertical scroll owns overflow.
Snapshot freshness uses the time after records are loaded, while async result
ordering retains the read-start time.

## Two kinds of hold

**Open lid** uses an ordinary IOKit power assertion
(`LetItBrewCore/PowerAssertions.swift`), owned by the app process. If the app
crashes, macOS releases it automatically, exactly as it would for any other app.
There is nothing to clean up.

**Closed lid** cannot use an assertion at all — clamshell sleep ignores power
assertions entirely. The only thing that works is the system-wide
`SleepDisabled` setting, and only a privileged process may write it. That is the
entire reason the daemon exists.

Writing a global setting creates an obligation: it has to be put back, even if
the app crashes, the daemon is killed, or the Mac reboots mid-hold. So the daemon
records a **sleep debt** — the exact prior value plus a timestamp — under
`/Library/Application Support/Snoozy/` before it changes anything. On
`RunAtLoad`, the daemon reconciles that debt before serving any XPC request.
Once no client holds the setting, a failed restore is also retried every five
seconds, so it recovers even after the app quits or crashes.

The rule that follows from this, and that every code path must respect:

> Restore the exact recorded `SleepDisabled` baseline. An unreadable value is an
> error, never `0`. Your Mac may have intentionally started with another value.

`PMSetDaemonSleepControl` makes the daemon's **only** system mutations:
`disablesleep`, and the per-source energy mode described below. It shells out
to `/usr/bin/pmset` and does nothing else.

### Low Power Mode with the lid closed

While a confirmed lid-closed hold is active, the lid is shut, and no external
display is attached, the app asks the daemon to switch every power source to
Low Power Mode. This is on by default and can be turned off under
**Settings → Closed Lid**. The daemon accepts the request
only from a client that owns a lid-closed hold, so Low Power Mode is nested
inside it: releasing that hold, or disconnecting, releases it too.

Before writing anything, the daemon reads `pmset -g custom` and records each
source's exact energy mode — key (`powermode` on newer macOS, `lowpowermode`
on older) and value — in a second restore record beside the sleep debt. It
then writes `1` only to sources not already in Low Power Mode, and confirms the
result. A failed or partial switch is rolled back from that record. The last
release restores every recorded source exactly, then removes the record only
after every recorded source reads back with its recorded value; a source
missing from either reading keeps the record. Values, not names, are compared
and restored, and each write uses the name the live system reports, so a
record survives macOS renaming the setting. Launch reconciles a leftover
record, and every later release or handshake retries a failed restore, as does
the daemon's five-second timer once no client holds Low Power Mode. Upgrade
and uninstall preparation retry it up to three times, because no daemon follows
an uninstall, but never block on it: a record that can never be restored must
not strand the upgrade or uninstall, and a later daemon reconciles it.

Low Power Mode never gates `disablesleep`. A failure to switch or restore the
energy mode is reported in Settings, but cannot keep a Mac awake or block a
lid-closed hold. That is also why an unreadable energy-mode record is cleared
without guessing a value, where an unreadable sleep debt blocks.

## Why the app trusts the daemon (and vice versa)

An app that asks a root process to change your sleep settings has to prove, both
ways, that it is talking to the intended peer. Three gates do that.

**1. Location and team.** `BackgroundServiceEligibility` requires the app to be
running from exactly `/Applications/Snoozy.app` and to carry Apple Developer
Team `MV2UL94MDC`. A copy in Downloads, on the mounted DMG, or inside a subfolder
is refused before an `SMAppService` is even constructed. This is why the README
insists on that exact path.

**2. Signature, not path.** `RuntimeSigningIdentity` validates the live code
signature and reads the Team ID from signing metadata, falling back to the
validated leaf certificate's Organizational Unit for entitlement-free tools.
It reads the running code object, not the executable at a path — during an update
the path may already name a replacement bundle while launchd is still serving the
previous image.

**3. Handshake before every hold.** The app handshakes on protocol version,
marketing version, build, and exact Code Directory hash
(`LetItBrewDaemonBuildIdentity`) before requesting anything. `protocolVersion`
increments only for an incompatible wire change. A stale daemon is replaced only
after that same authenticated daemon proves it is reconciled and has quiesced.
The quiesce is a 10-minute lease: a daemon whose replacement never comes (a
failed or cancelled update) takes holds again when it lapses, and preparing
again inside the lease renews it.
One exception skips that proof: when the app cannot verify the running
daemon's code signature at all (its file was replaced or deleted while it
ran), a Repair or Set Up the user chooses unregisters and re-registers it
without preparing. Nothing else can talk to such a daemon, and its restore
record is written before it changes the setting, so the next daemon
restores it at launch.

There is deliberately **no `SMAppService.status` read anywhere in the app.**
Status reads are not passive — they have side effects on the Background Task
Management record. Daemon existence is always established by asking the
authenticated daemon itself. This is not a style preference; treating an
unreachable connection or a disabled preference as proof of absence has caused
real regressions, most notably a *stranded* daemon: registered and running while
the closed-lid preference reads off.

## Hook installation

The adapters are deliberately narrow and user-scoped: Claude Code uses
`~/.claude/settings.json`; Codex uses `~/.codex/hooks.json` or
`$CODEX_HOME/hooks.json`; OpenCode writes its one global plugin at
`~/.config/opencode/plugins/snoozy.js` or
`$OPENCODE_CONFIG_DIR/plugins/snoozy.js`; GitHub Copilot CLI uses
`~/.copilot/hooks/snoozy.json` or `$COPILOT_HOME/hooks/snoozy.json`;
Pi uses `~/.pi/agent/extensions/snoozy.ts` or
`$PI_CODING_AGENT_DIR/extensions/snoozy.ts`; Cursor uses
`~/.cursor/hooks.json`; Gemini CLI uses `~/.gemini/settings.json`; Qwen Code uses
`~/.qwen/settings.json`; and Kimi Code uses `~/.kimi-code/config.toml`.
The markers are adapter-specific and fixed for Snoozy: Claude uses
`__snoozy_hook`, and the others `__snoozy_<agent>_hook` (Codex, Copilot, Cursor,
Gemini, Qwen, and Kimi). Snoozy never reads or removes Let It Brew's
`__letitbrew_*` entries, so the two apps can be connected side by side. OpenCode and Pi own
only their named plugin/extension files. The versioned registry at
`~/Library/Application Support/Snoozy/agent-hook-targets.json` records the
exact selected target, so later environment changes cannot redirect an owned
connection.

Three constraints shape that code:

- **Absolute path, never a PATH lookup.** The installed command resolves the CLI
  inside the app bundle. A stale hook left behind after the app is deleted would
  otherwise let any `snoozy` on `PATH` run on every tool call.
- **Only the events `HookReducer` maps.** Nothing speculative.
- **Unparseable configuration is left alone.** An unreadable file, a non-object
  root, or a `hooks` value that isn't the expected shape is reported as **Action
  needed** rather than rewritten. Other tools' JSON structure and values are
  preserved, although JSON adapters may reserialize formatting.

Claude requires workspace trust before its hooks run. Codex additionally
requires an explicit `/hooks` trust step; Snoozy cannot approve it.
OpenCode is limited to its stable 1.x local runtime and preserves unrelated plugins.
Copilot's observational `ErrorOccurred` hook maps an explicit
`recoverable: false` payload to Idle. Recoverable or malformed error payloads
preserve the prior state because the same turn may continue. Snoozy does
install Copilot `PreToolUse` and `PermissionRequest` hooks, but only as
observational lifecycle signals: their output is discarded and their commands
exit zero, so they cannot allow, deny, or block a Copilot action.

## Updating

The one-click update is a staged, verified, same-volume atomic transaction. The
constraint that drives its shape:

> Never overwrite a running signed executable. Modifying an existing Mach-O
> inode invalidates its code signature, and later launches can be killed by the
> OS.

So the update stages the new app at a fresh path, verifies the signed DMG and
published SHA-256, safely transitions the background service, renames atomically,
and relaunches. If verification or the service transition cannot be proven safe,
nothing is replaced. A post-swap failure rolls back where possible and retains
recovery evidence rather than discarding it.

Desktop notifications live in the embedded `LetItBrewAlerts.framework`, not the
main executable, because the update check inherited from Let It Brew 1.0.x
refuses a candidate whose
main executable, daemon, or helper links UserNotifications. The framework loads
into the app process, so authorization and notification clicks still belong to
the app; `verify-artifact.sh` keeps the 1.0.x check and confines the linkage to
the framework.

## Uninstall ordering

Uninstall runs three hard gates — release holds, reconcile daemon, unregister
daemon — before **any** removal, and re-runs them immediately before acting. If
either the sleep-baseline restoration or the service teardown cannot be done
safely, uninstall stops and removes nothing.

Everything after those gates (agent hooks, Launch at Login, user data,
preferences, moving the app to the Trash) is best-effort: each step runs even if
an earlier one failed, and failures accumulate into a report rather than aborting
the run. Leaving a half-uninstalled app is better than leaving a Mac that cannot
sleep.

## Testing boundary

| Layer | Covered by |
|---|---|
| `*Core` libraries | `swift test` |
| Release/update shell scripts | `scripts/tests/*.sh`, isolated fixtures |
| `LetItBrewApp` live I/O | Attended UAT only — see [ATTENDED-UAT.md](ATTENDED-UAT.md) |
| Signing, notarization, Gatekeeper | Manual release gates — see [../SIGNING.md](../SIGNING.md) |

A green `swift test` does not prove the live uninstall or update paths ran, and
`BUILD SUCCEEDED` does not prove they work. Treat any claim otherwise as a bug in
the claim.
