# Human Entertainer

Nine small games for the Mac menu bar, to play while your coding agents work. The game pauses and hides when an agent stops, so you answer, and comes back when it starts again.

**→ [samuapps.dev/human-entertainer](https://samuapps.dev/human-entertainer/)**

## Download

**[Download for Mac](https://github.com/samuthekid/human-entertainer/releases/latest/download/HumanEntertainer.zip)**, or build it from source (below).

Open the zip and move the app to Applications. Requires macOS 14 or later. Free.

## Works with

- **Claude Code**: in the terminal, in T3 Code and in the Code tab of Claude Desktop. No setup.
- **Codex**: in the terminal and in the ChatGPT app (Codex mode). Choose **Connect to Codex** in the menu once, then approve the hooks in Codex.
- **OpenCode 2**: no setup. It does not see OpenCode 1, `opencode serve` or `--standalone`.

## Use

1. Open the app. A game controller appears in the menu bar.
2. Choose **Play**, or press ⌥⌘G in any app.
3. **Esc** pauses the game. **Esc** again hides it, and it stays saved.

The menu also has the style, size, language, sound, shortcut and automatic pause. The app opens at login; you can turn that off there too.

Games: Breaking Changes, Bug Hunt, Infinite Loop, Full Stack, Cloud Nine, Edge Case, 2048, Ping Me and Rocky Deploy.

## Privacy

No accounts, no analytics, and the app itself never connects to the internet. What it reads from each agent is in [AgentMonitor.swift](Sources/HumanEntertainer/AgentMonitor.swift), [OpenCode.swift](Sources/HumanEntertainer/OpenCode.swift) and [Codex.swift](Sources/HumanEntertainer/Codex.swift).

## Build

```sh
./build.sh    # creates "build/Human Entertainer.app"
swift test
```

The comments in the code, and the [technical notes](NOTES.md), are in Portuguese.

## License

The code is under the [MIT License](LICENSE). The Human Entertainer name and logo are not included. The fonts in `Fonts/` are under the SIL Open Font License.

Human Entertainer is an independent app, not made or endorsed by Anthropic, OpenAI or OpenCode.
