<div align="center">

<img src="Sources/LetItBrewApp/Assets.xcassets/AppIcon.appiconset/snoozy-256x256.png" width="112" height="112" alt="Snoozy app icon: a little robot in a striped nightcap, asleep under the stars">

# Snoozy

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)](https://www.apple.com/macos/)
[![CI](https://github.com/ruban-24/snoozy/actions/workflows/ci.yml/badge.svg)](https://github.com/ruban-24/snoozy/actions/workflows/ci.yml)
[![downloads](https://img.shields.io/github/downloads/ruban-24/snoozy/total?label=downloads)](https://github.com/ruban-24/snoozy/releases)

**Close your MacBook. Your agents keep working.**

It sleeps the moment they're done.

Why not Amphetamine or caffeinate? Both keep your Mac awake until a timer ends or
you stop them. Snoozy stops when the agent finishes or asks for approval.

Works with Claude Code, Codex, Cursor and 6 more.

<a href="https://github.com/ruban-24/snoozy/releases/latest/download/Snoozy.dmg">
  <img src=".github/assets/macos-download-badge.svg" alt="Download Snoozy for macOS" width="194">
</a>

<br>

[Release notes and SHA-256](https://github.com/ruban-24/snoozy/releases/latest)

</div>

> Let It Brew is now Snoozy. Uninstall Let It Brew from Settings → About, then download Snoozy.

## What it does

Snoozy is a little robot pet that lives in your menu bar. You give an agent a
task and walk away. The agent works without touching your keyboard or trackpad,
so macOS can treat you as idle and put the Mac to sleep. Snoozy follows signals
from the agent about its work and keeps the Mac awake while that work continues.

- **Shows its mood.** In the menu bar, Snoozy is asleep when no agent is working,
  awake (with an occasional blink) while it keeps the Mac awake, wide-eyed with
  a dot when an agent needs you, and crossed out when paused. It stays still
  under Reduce Motion and Low Power Mode.
- **Four looks.** Pick Nightcap, TV-head, Cat-bot or Bear-bot in Settings →
  General → Appearance.
- **Menu bar or notch.** On a MacBook with a notch, Snoozy can sit beside the
  notch instead of in the menu bar. It moves to the menu bar while the built-in
  screen is off or not the main display.
- **Follows real work.** Keeping awake starts and stops with supported local
  agent activity.
- **Lets the Mac sleep when work stops.** Supported questions and approval
  waits, completion, pause, battery limits, and heat limits let the Mac sleep.
  Codex and Cursor approval waits keep the Mac awake.
- **Works with the lid closed.** Active work can continue after you shut the
  MacBook. Closed-lid work runs in Low Power Mode, and your exact energy mode
  returns when the lid opens or work stops.
- **Shows when an agent needs you.** Sessions waiting for an answer or approval
  are marked in the menu. Click any session to bring its terminal, editor, or
  agent app forward.
- **Alerts you when it matters.** Turn on alerts in Settings → Alerts to hear
  when an agent has waited on you for 30 seconds, when long work finishes, or
  when keeping awake stops. Alerts can also reach your phone through ntfy.
- **Keeps the Mac awake on request.** Start a keep-awake session from the menu
  for 30 minutes to 4 hours, until a set time, or until you end it. Or run
  `snoozy hold -- <command>` to keep the Mac awake while that command runs.
- **Follows your power rules.** Choose connected-power-only operation, set a
  battery floor, use Low Power Mode, and decide whether displays can sleep.
- **Stays out of the way.** It has no Dock icon, and alerts stay off until you
  turn them on.
- **Keeps session data local.** There is no account, cloud service, or telemetry.
  Phone alerts, once you set them up, send only their alert text off the Mac.

## Snoozy vs Caffeine vs Amphetamine

| Feature | **Snoozy** | Caffeine | Amphetamine |
|---|---|---|---|
| **Best for** | Work from any of the nine supported local agents | A simple manual keep-awake switch | Timers, schedules, and triggers |
| **Understands active agent work** | Yes, for all nine supported agents | No | No |
| **Lets the Mac sleep when agent work stops** | Yes, automatically | No, manual switch or timer | No, ends with its session or trigger |
| **Closed lid — with charger** | Yes | No | Yes |
| **Closed lid — without charger** | Yes | No | No |
| **Agent-specific integration** | Claude Code, Codex, OpenCode, GitHub Copilot CLI, Pi, Cursor, Gemini CLI, Qwen Code, and Kimi Code | None | None |

See the [full comparison and guidance](https://letitbrew.app/compare/let-it-brew-vs-caffeine-vs-amphetamine).
If you want a general-purpose keep-awake utility, Caffeine and Amphetamine are
good at that. Snoozy follows coding-agent sessions.

## Supported agents

| Agent | Local surfaces | Connection |
|---|---|---|
| Claude Code | CLI and local desktop code sessions | Lifecycle hooks after workspace trust |
| Codex | CLI and local app sessions | Lifecycle hooks plus Codex trust approval |
| OpenCode | Stable 1.x local CLI/app runtime | Global OpenCode plugin |
| GitHub Copilot CLI | Local CLI | Copilot user hooks |
| Pi 0.87.1+ | Local CLI | Global Pi extension |
| Cursor | Editor agent and CLI | Cursor user hooks |
| Gemini CLI | Local CLI | Gemini user settings hooks |
| Qwen Code | Local CLI | Qwen user settings hooks |
| Kimi Code | Local CLI | Hooks in Kimi's configuration file |

Connect agents in the Welcome flow, or later with each agent's switch in
Settings → Agents. If you connect Pi, restart Pi or use `/reload` to load the
extension.

Hooks are signals that an agent sends about its work.
Snoozy uses these signals to follow local sessions.
Codex and Cursor do not distinguish manual approval waits from automatic approvals,
so their approval waits keep the Mac awake.
See the [release notes](RELEASE-NOTES.md) for other limits.

Snoozy follows local sessions only.
Remote, cloud, and SSH sessions are not tracked.
Signals outside the supported hook types are ignored.

Connections are optional. Snoozy changes no agent configuration until you
connect an agent. Disconnecting it removes only the entry, plugin or extension
that Snoozy owns. See the
[agent hook contracts](docs/AGENT-HOOK-CONTRACTS.md) for the exact integration
boundaries.

## Install

A DMG is a disk image that contains the app.
Its SHA-256 is a fingerprint of the downloaded file.

1. [Download the latest signed and notarized DMG](https://github.com/ruban-24/snoozy/releases/latest/download/Snoozy.dmg).
2. Make sure that its SHA-256 matches the value on the [latest release](https://github.com/ruban-24/snoozy/releases/latest).
3. Open the DMG and drag Snoozy to Applications.
4. Open Snoozy from Applications. The Welcome flow helps you pick a look and
   where Snoozy sits, connect your agents, and set up the closed-lid service
   and launch at login.

Or install it with [Homebrew](https://brew.sh):

```sh
brew install --cask ruban-24/tap/snoozy
```

The cask installs the same signed DMG to `/Applications` and puts the
`snoozy` command on your PATH.

Requires macOS 14 or later. The universal app supports Apple silicon and Intel.
Snoozy is not distributed through the App Store.

Launch at login is off until you turn it on, and Snoozy follows sessions only
while it is running.

Snoozy must run directly from `/Applications/Snoozy.app`. A copy in a
subfolder, on the mounted DMG, or in Downloads cannot manage the closed-lid
service.

Codex requires one manual trust step.
Run `/hooks` in Codex.
Trust the Snoozy entries.
Return to Settings → Agents. The connection refreshes automatically.
If it does not refresh, choose Refresh Connections.
If a session was open when its hooks changed, restart it.

## The `snoozy` command

`snoozy hold -- <command>` keeps the Mac awake while that command runs, under
the same power rules. `snoozy hold --pid <N>` keeps it awake until another
process exits, and a bare `snoozy hold` until you press Ctrl-C. If Snoozy is
paused or not running, the command still runs and `snoozy` prints a warning.

Homebrew puts `snoozy` on your PATH. For a DMG install, choose Install… next to
the `snoozy` command in Settings → General, or run it from
`/Applications/Snoozy.app/Contents/Helpers/snoozy`.

## Alerts

Alerts are off until you turn them on in Settings → Alerts. Snoozy can
alert you when:

- an agent has waited on you for 30 seconds;
- an agent, or a command run with `snoozy hold`, finishes after at least 3
  minutes;
- your Mac stops keeping awake because of the battery floor, connected power
  only, Low Power Mode, or heat; or
- Wi-Fi drops for a minute while the lid is closed and the Mac is kept awake.
  This one is off by default. It goes to the same places as the other alerts,
  but while the network is down its phone alert usually fails and is dropped.

Desktop alerts show as notifications on this Mac. Phone alerts go through
[ntfy](https://ntfy.sh).

An alert names the agent and the project folder, for example "Claude Code
needs you" and "snoozy · Waiting for your approval". An alert for a held
command names only the program, such as "npm finished" for `npm run build`,
never its arguments. Turn on Hide project names to leave out the folder and the
program. Alerts never include your prompts, questions, or tool details.
See [Privacy and local data](docs/PRIVACY.md#alerts) for exactly what a phone
alert sends.

### Phone alerts

1. In Settings → Alerts, choose Set Up under On your phone. It shows your
   topic: three easy words and four digits, such as `maple-otter-quiet-4821`.
2. Get the free ntfy app on your phone. In ntfy, tap + and type the topic
   exactly, leaving the server as ntfy.sh. On Android you can scan the QR
   code instead.
3. Press Send Test. Phone alerts start once the test reaches the server.
4. If you run your own ntfy server, set its URL and access token in Advanced,
   then press Send Test again. In the ntfy app, add the same server and login.

Phone alerts go out only when you are away: the lid is closed, the screen is
locked, or you have not used the keyboard or mouse for 5 minutes. A closed lid
with an external display does not count. Turn on Always send to phone to get
them every time.

## Safety and privacy

Snoozy lets the Mac sleep when no tracked session is Working.
Supported questions, approval waits, pause, battery limits, and serious or
critical heat also let it sleep.
Codex and Cursor approval waits keep the Mac awake.
Approving a Claude, Copilot, Gemini, or Qwen command sends no
signal of its own, so Snoozy keeps the Mac awake only while the approved
command runs. A prompt that you deny, ignore, or leave on screen lets the Mac
sleep. An approved MCP tool or web fetch starts no process, so with the lid
closed the Mac can sleep before it finishes.

Closed-lid support uses a background service with system permissions, the
closed-lid service. It changes the sleep setting and energy mode, then restores
each original value. Recovery also runs after a crash or restart.
If you decline approval for this service, open-lid operation still works.
See the [architecture document](docs/ARCHITECTURE.md) for the service and its safety rules.

Session content never leaves the Mac. Snoozy does not record prompts,
responses, reasoning, tool inputs, tool outputs, or final assistant text.
Phone alerts, once you set them up, send only the alert text, which can name the
agent, the project folder, or the program you held, never its arguments. See
[Privacy and local data](docs/PRIVACY.md) for the structural metadata and local
paths it uses.

## Updating and uninstalling

Snoozy checks GitHub for a newer release about 30 seconds after launch, no
more than once per day. It never downloads an update without confirmation. You
can also open **Settings → General → Check for Updates…** at any time. Settings,
agent connections, and session records stay in place.

A Homebrew install updates itself the same way. `brew upgrade` skips Snoozy
once the app has updated itself, so the two never fight.

To remove the app, open **Settings → About → Uninstall Snoozy…**. Snoozy stops
keeping the Mac awake, disconnects its agent integrations, unregisters the
closed-lid service, removes its local data, and moves itself to the Trash. If
the app will not launch, follow the [manual uninstall procedure](docs/UNINSTALL.md)
in the documented order.

If you installed with Homebrew, `brew uninstall --cask snoozy` quits the app,
unregisters the closed-lid service, and removes the app and the `snoozy` link.
It does not disconnect agent integrations, so use the in-app uninstaller first
if you want those removed.

## Documentation

- [Support and troubleshooting](SUPPORT.md)
- [Privacy and local data](docs/PRIVACY.md)
- [Architecture and safety model](docs/ARCHITECTURE.md)
- [Agent hook contracts](docs/AGENT-HOOK-CONTRACTS.md)
- [Release notes](RELEASE-NOTES.md)
- [Contributing](CONTRIBUTING.md)
- [Signing and release process](SIGNING.md)
- [Maintainer UAT](docs/ATTENDED-UAT.md)

## Support the project

Snoozy is free and open source. If it has been useful, you can support
maintenance, signed releases, new integrations, and more open-source apps
through [GitHub Sponsors](https://github.com/sponsors/ruban-24) or
[Buy Me a Coffee](https://buymeacoffee.com/rubanbhatia).

## Support and contributing

Report reproducible bugs through [GitHub Issues](https://github.com/ruban-24/snoozy/issues).
Include the Snoozy version and build, macOS version, Mac model, and clear
reproduction steps. Do not include private project contents, prompts, agent
responses, credentials, or unrelated agent configuration.

Bug fixes and documentation improvements are welcome. Open an issue before
starting feature or release-process work so the scope can be agreed first. See
[CONTRIBUTING.md](CONTRIBUTING.md) for build and test instructions.

## License

Snoozy, and Let It Brew v0.6.0 and later before it, is licensed under the
[Apache License 2.0](LICENSE) (`Apache-2.0`). Apache 2.0 permits commercial use and redistribution of the code.
It does not grant rights to present a fork or modified build as the official
Snoozy project. See
[TRADEMARKS.md](TRADEMARKS.md).

Snoozy is an independent project. It is not affiliated with or endorsed by
the owners of the supported agents or Apple. Claude, Claude Code, Codex,
OpenCode, GitHub Copilot CLI, Cursor, Gemini CLI, Qwen Code, Kimi Code, and macOS
are trademarks of their respective owners.
