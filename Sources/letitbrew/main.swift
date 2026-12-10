import Foundation
import LetItBrewCore

let arguments = Array(CommandLine.arguments.dropFirst())

switch arguments.first {
case "hook":
    guard arguments.count == 3,
          let agent = AgentID(rawValue: arguments[1])
    else { exit(0) }
    exit(runHook(agent: agent, event: arguments[2]))
case "install":
    if arguments.count == 1 {
        exit(runInstall())
    }
    guard arguments.count == 2, let agent = AgentID(rawValue: arguments[1]) else {
        FileHandle.standardError.write(Data("Usage: snoozy install [claude|codex|opencode|copilot|pi|cursor|gemini|qwen|kimi]\n".utf8))
        exit(1)
    }
    exit(runInstall(agents: [agent]))
case "uninstall":
    if arguments.count == 1 {
        exit(runUninstall())
    }
    guard arguments.count == 2, let agent = AgentID(rawValue: arguments[1]) else {
        FileHandle.standardError.write(Data("Usage: snoozy uninstall [claude|codex|opencode|copilot|pi|cursor|gemini|qwen|kimi]\n".utf8))
        exit(1)
    }
    exit(runUninstall(agents: [agent]))
case "doctor":
    exit(runDoctor())
case "prepare-exact":
    guard arguments.count == 2, let agent = AgentID(rawValue: arguments[1]) else { exit(1) }
    exit(runPrepareExact(agent: agent, input: FileHandle.standardInput.readDataToEndOfFile()))
case "watch":
    exit(runWatch(lidClosed: arguments.contains("--lid-closed")))
case "status":
    exit(runStatus(json: arguments.contains("--json")))
case "repair":
    exit(runRepair())
case "hold":
    exit(runHold(arguments: Array(arguments.dropFirst())))
case "--version":
    print("snoozy 1.0.1")
    exit(0)
default:
    print("""
    snoozy - keep your Mac awake while AI agents work

    Usage:
      snoozy install [claude|codex|opencode|copilot|pi|cursor|gemini|qwen|kimi]
                              install hooks for all agents, or one agent
      snoozy uninstall [claude|codex|opencode|copilot|pi|cursor|gemini|qwen|kimi]
                              remove hooks for all agents, or one agent
      snoozy doctor           report install health per event
      snoozy watch            hold the Mac awake while agents work
      snoozy watch --lid-closed
                              also keep it awake with the lid shut (asks for
                              your password once, at startup)
      snoozy status [--json]  one-shot board
      snoozy hold -- <command> [args...]
                              keep the Mac awake while the command runs
      snoozy hold --pid <pid>
                              keep the Mac awake until that process exits
                              (exits 128 + signal if you stop it first)
      snoozy hold             keep the Mac awake until Ctrl-C (exits 0)
      snoozy repair           clear a sleep-watchdog lease left by a dead
                              watchdog loop (see `snoozy doctor`)
      snoozy hook <agent> <event>
                              internal: called by agent lifecycle hooks
      snoozy --version

    Testing only:
      LETITBREW_TEST_HOME      redirect agent config paths beneath this
                              directory instead of the real home directory.
                              Takes precedence over agent home overrides. Must be an
                              absolute path.
    """)
    exit(1)
}
