# Support

Snoozy is maintained on a best-effort basis, without a response-time or
compatibility commitment.

## Before opening an issue

Confirm that:

- you are running the newest published release;
- the affected session is local, not remote, cloud-hosted, or over SSH;
- you checked the agent's connection state in **Settings → Agents**;
- Snoozy is not paused and no battery or thermal safety gate is active; and
- you restarted a session that was already open when its hooks changed.

## Troubleshooting

**A Working session is not showing up.** Check the agent's connection state in
**Settings → Agents**. Confirm the session is local and restart it if it was
already open when the hooks changed.

**An agent says Action needed or Couldn't connect.** In **Settings → Agents**,
follow the message shown under that agent, then choose **Refresh Connections**.
If the message reports an invalid configuration, review the agent's user-scoped
path in [Privacy and local data](docs/PRIVACY.md) and fix only the reported
issue.

**Codex asks me to run `/hooks`.** Codex requires explicit trust for the hooks
Snoozy installs. Run `/hooks` inside Codex, trust the Snoozy entries,
then return to **Settings → Agents**. The connection refreshes automatically;
choose **Refresh Connections** if it does not.

**My Mac sleeps while an agent appears to be running.** Confirm the session is
listed as **Working**. Snoozy lets the Mac sleep when a session becomes Idle,
the app is paused, or a battery, thermal, or power-status safety gate requires
the Mac to sleep.

**A session stays Working after the agent stops.** Choose **Stop Watching** for
that session to release it immediately. Snoozy relies on lifecycle hooks,
so a missing terminal event can leave a record Working until the 12-hour stale
record backstop removes it.

**Closed-lid support is unavailable.** Confirm Snoozy is running directly
from `/Applications/Snoozy.app`. Then check **System Settings → General →
Login Items & Extensions → App Background Activity** for the closed-lid service
approval.

**Can Snoozy follow remote, cloud, or SSH sessions?** No. It observes only
supported local sessions running on the same Mac.

## Installation, updates, and removal

**I use Let It Brew. How do I switch?** Let It Brew is now Snoozy. Uninstall
Let It Brew from Settings → About, then download Snoozy. Snoozy is a new app:
it does not update Let It Brew or carry over its settings, so connect your
agents and set up the closed-lid service again in the Welcome flow. If you
don't switch, Let It Brew 1.0.x keeps working.

**Why must the app be in `/Applications`?** The privileged closed-lid service is
tied to the exact signed app at `/Applications/Snoozy.app`. Running from a
subfolder, mounted DMG, or Downloads disables closed-lid management.

**Do settings survive an update?** Yes. Updating replaces the app bundle while
leaving preferences, agent connections, and session data in place. About 30
seconds after launch, Snoozy checks GitHub for release metadata if it has
not attempted an automatic check in the previous 24 hours. To check now, use
**Settings → General → Check for Updates…**. Downloads always require
confirmation.

**Updating an old Let It Brew (history).** This applies only to Let It Brew,
not Snoozy. To update Let It Brew v0.6.5 or earlier to 1.0.1, replace the app
manually. The old updater rejects the layout of the DMG. The withdrawn v0.7.0
also needs manual replacement. Do not uninstall first. Your preferences, agent
connections, and session data stay in place.

1. Quit Let It Brew.
2. Download the Let It Brew 1.0.1 DMG from its GitHub release.
3. Open the DMG.
4. Drag Let It Brew.app to Applications.
5. When Finder asks, choose **Replace**.
6. Launch Let It Brew.

**Is Snoozy available through Homebrew or the App Store?** Homebrew, yes:
`brew install --cask ruban-24/tap/snoozy` installs the same signed, notarized
DMG from [GitHub Releases](https://github.com/ruban-24/snoozy/releases/latest).
It is not on the App Store. The old `letitbrew` cask is deprecated and points
to `snoozy`.

**What if the app will not launch when I need to uninstall it?** Follow the
[manual uninstall procedure](docs/UNINSTALL.md). The order matters because the
background service must be unregistered while its owning app is still present.

## Safety and privacy

Ordinary use does not need admin rights. Closed-lid support installs a
privileged background service, the closed-lid service, after you approve it in
System Settings. Declining
that approval leaves ordinary open-lid holding available.

Snoozy has no account, cloud service, or telemetry. It never uploads agent
sessions or project files. Phone alerts, once you set them up, send their text
through ntfy. The text can name the agent, the project folder, or the program
you held, never its arguments.
Automatic and manual update checks contact GitHub for
release metadata and, after confirmation, download the DMG and checksum. See
[Privacy and local data](docs/PRIVACY.md) and the
[architecture document](docs/ARCHITECTURE.md) for details.

If Snoozy crashes while keeping the lid-open Mac awake, macOS releases the
app's power assertion with the process. For closed-lid support, the closed-lid
service
restores the recorded `SleepDisabled` value after a crash or reboot.

## Reporting a problem

Use [GitHub Issues](https://github.com/ruban-24/snoozy/issues) for
reproducible bugs and scoped feature requests. Include:

- the Snoozy version and build;
- the macOS version and Mac model;
- clear reproduction steps; and
- the visible state or error message.

Do not include private project contents, prompts, agent responses, unrelated
agent configuration, credentials, or logs containing any of them.

Report security or power-safety vulnerabilities through the private reporting
link in [SECURITY.md](SECURITY.md), not a public issue.
