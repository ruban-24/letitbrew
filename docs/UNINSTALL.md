# Uninstalling by hand

The supported way to uninstall is **Settings → About → Uninstall Snoozy…**.
It needs no admin password and handles everything below in the right order.

Neither the in-app uninstaller nor the steps below remove the command-line
tool. If you installed it from **Settings → General → Command-line tool**,
remove it afterwards with `sudo rm /usr/local/bin/snoozy`.

Use this document only if the app will not launch.

If you are removing Let It Brew rather than Snoozy, use its own
**Settings → About → Uninstall Let It Brew…** instead. Let It Brew's names
differ from Snoozy's throughout.

## Order matters

The closed-lid service must be unregistered **while the app that owns it is
still present**. Deleting the app first strands a registered service with
no owner, and your Mac may keep a modified sleep setting.

1. In **Settings → Agents**, turn off each watched-agent switch. Do this for
   Claude Code, Codex, OpenCode, GitHub Copilot CLI, Pi, Cursor, Gemini CLI,
   Qwen Code, and Kimi Code when watched.
   Turning a switch off removes only the entries, plugin, or extension that
   Snoozy owns. It preserves all other agent configuration.
2. Turn off Launch at Login.
3. Turn off closed-lid operation.
4. Turn the popup master switch off.
5. Quit Snoozy.
6. Unregister the closed-lid service, and wait for it to confirm:

   ```sh
   '/Applications/Snoozy.app/Contents/MacOS/Snoozy' --unregister-daemon
   ```

7. Move `/Applications/Snoozy.app` to the Trash.
8. Optionally remove `~/Library/Application Support/Snoozy/`.
9. If you set an access token for your own ntfy server, delete the
   "Snoozy ntfy access token" item in Keychain Access. The in-app
   uninstaller deletes it for you.

## Do not force the sleep setting

**Do not run `sudo pmset -a disablesleep 0`.**

Snoozy restores the exact `SleepDisabled` value that existed before its
hold. Forcing `0` assumes your Mac started with sleep enabled, which may not be
true — another tool or your own configuration may have set it deliberately.

To check the current value:

```sh
pmset -g | grep SleepDisabled
```

If that value is not what you expect after uninstalling, please
[open an issue](https://github.com/ruban-24/snoozy/issues/new/choose) with the reading
rather than overwriting it. A wrong baseline is a bug worth fixing.

The same applies to Low Power Mode. While agents work with the lid closed, the
closed-lid service may switch each power source to Low Power Mode, and it
restores the exact recorded energy mode for each source when the work stops,
and again before the service is unregistered. Do not force a value with
`pmset`. If a source was not restored, choose its energy mode again in
**System Settings → Battery**. To check it:

```sh
pmset -g custom | grep -E 'Power:|powermode'
```

## Verifying the removal

```sh
sudo launchctl print system/com.ruban24.snoozy.daemon
```

Should report no such service.

```sh
defaults read com.ruban24.snoozy
```

Should report that the domain does not exist.

`/Library/Application Support/Snoozy/` is deliberately left behind by the
manual path — it holds the closed-lid service's recovery state for the sleep
setting and the energy mode, and is harmless. Remove it only after confirming
the service is unregistered.
