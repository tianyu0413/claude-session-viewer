<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>
<h1 align="center">Claude Session Viewer</h1>
<p align="center">Apple Silicon · macOS 14+ · SwiftUI + AppKit · MIT</p>
<p align="center">
  <strong><a href="https://github.com/tianyu0413/claude-session-viewer/releases/download/v1.0.2/ClaudeSessionViewer-1.0.2-arm64.dmg">Download for Mac (DMG)</a></strong> ·
  <a href="https://github.com/tianyu0413/claude-session-viewer/releases/download/v1.0.2/ClaudeSessionViewer-1.0.2-arm64.dmg.sha256">SHA-256</a> ·
  <a href="https://github.com/tianyu0413/claude-session-viewer/releases/tag/v1.0.2">v1.0.2 release notes</a>
</p>

[简体中文](README.md) · **English**

Read Claude Code conversations offline on your Mac. Find a past decision by project, review Markdown tables and code, then pick up where you left off.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/dark.png">
  <img src="docs/images/light.png" alt="Claude Session Viewer showing a project sidebar, a table of photo grouping rules and a Swift code sample">
</picture>

[Light appearance](docs/images/light.png) · [Dark appearance](docs/images/dark.png) · All projects and conversations shown are fictional.

## Quick start

Requires **Apple silicon (M1 or later)** and macOS 14 or later. The DMG works without Xcode. **The interface is in Simplified Chinese.**

1. Download the DMG and SHA-256 file above into the same folder. Open Terminal in that folder, run `shasum -a 256 -c ClaudeSessionViewer-1.0.2-arm64.dmg.sha256` and check for `OK`.
2. Open the DMG, drag **Claude Session Viewer** into Applications, then eject the disk image.
3. Double-click **Claude Session Viewer** in Applications. Once it opens, expand a project in the sidebar and select a conversation. To read a backup, choose **选择备份目录…** from the source menu.

The viewer reads existing Claude Code records without launching Claude or signing in. It cannot send messages or resume tasks.

**If macOS blocks the first launch**

The app is ad hoc signed and has not been notarized by Apple. If macOS only says it cannot verify the developer or check the app for malware, dismiss the alert. **Continue only if you trust the source and are sure the file is intact.** The command above checks the download. Opening the app requires no additional Terminal commands.

1. Go to **System Settings → Privacy & Security** and scroll down to **Security**.
2. Find **Claude Session Viewer** and click **Open Anyway**. On some macOS versions, click **Open** first, then **Open Anyway**.
3. Authenticate if prompted and confirm that you want to open the app. You can usually double-click it on subsequent launches.

**Stop the installation** if macOS says the app is damaged, will harm your Mac, or contains malware. See [Apple’s security guidance](https://support.apple.com/en-us/102445).

<details>
<summary>Build from source</summary>

Use Xcode or Command Line Tools with Swift 5.10 or later. Run Terminal natively in arm64 mode with Rosetta disabled. The first build downloads Swift Markdown and cmark. From the root of your source checkout, run these commands.

```sh
scripts/build.sh
open "dist/Claude Session Viewer.app"
```

Optionally, run `scripts/install.sh` to rebuild and install it in `/Applications`.

</details>

## Choose a data source

Open the source menu below the sidebar search control.

| Source | Where to look |
| --- | --- |
| Default (官方目录) | Reads `~/.claude/projects/` or the `projects/` folder under `CLAUDE_CONFIG_DIR` if the app receives that variable. |
| Local backup (本地备份) | When launched from the checkout’s `dist/` folder, the app looks in `session/projects/` by default. After moving the app, choose **选择备份目录…** to locate your backup. |
| Custom (自定义目录) | Choose **选择自定义目录…** and select either `projects/` or its parent. |

For a file at `Backup/projects/Atlas/demo.jsonl`, select `Backup` or `projects`. Keep the project subfolders intact. The viewer reads backups you supply and does not create them.

<details>
<summary>Try the viewer with a fictional message</summary>

Run these commands in Terminal. Choose **选择自定义目录…**, press ⌘⇧G, paste the printed folder path and select it. Expand Atlas and open the conversation.

```sh
demo=$(mktemp -d)
mkdir -p "$demo/projects/Atlas"
echo '{"type":"user","uuid":"demo-1","message":{"content":"How should I group photos by date?"}}' > "$demo/projects/Atlas/demo.jsonl"
echo "$demo"
```

</details>

**Missing conversations?** Apps launched from Finder may not inherit your shell environment. Select the folder manually and press ⌘R. To include archived sessions, enable **显示已归档会话** in Settings. Hover over any warning icon at the bottom of the sidebar to inspect skipped items.

## Reading and search

- Open the menu beside the app name in the sidebar to refresh sessions, show archived sessions, or expand or collapse all projects.
- Expand a tool summary to inspect individual calls. Click the language label on a code block to open an unwrapped view in a separate window.
- Each source remembers its selected conversation and collapsed projects. The last 100 conversations retain their reading positions and expanded sections.
- Only the active branch is shown. Messages without UUIDs or with incompatible formats may be missing.

| Shortcut | Action |
| --- | --- |
| ⌘⇧F | Search titles, the first 200 characters of the first prompt, and working directories |
| ⌘F | Find text in the expanded content of the current conversation |
| ⌘R | Rescan the source |
| ⌥⌘S | Toggle the sidebar |
| ⌘= / ⌘- / ⌘0 | Increase, decrease or reset text size |
| ⌘, | Configure appearance, text size, archived sessions and system context |

## Privacy

Claude Session Viewer reads files without modifying them. It does not upload conversations or fetch remote images automatically. Web links open in your default browser. File links copy paths to the clipboard. Local preferences store directory and session paths and reading state, excluding message bodies and tool output. Check the sidebar, paths and code before sharing screenshots.

When available, the viewer also reads titles, archive flags and partial account identifiers from the Claude desktop index. The default source uses `~/Library/Application Support/Claude/claude-code-sessions/`. Other sources look for `claude-code-sessions/` next to `projects/`. Close the session information panel before sharing screenshots.

## Development

`SessionCore` scans, indexes and parses records. `SessionUI` provides an embeddable reader. Both are Swift Package libraries. `SessionViewerApp` manages windows, settings and shortcuts. See the [integration examples](docs/DEVELOPMENT.md).

Run `scripts/check.sh` for checks with synthetic data or `scripts/build_dmg.sh` to create an arm64 disk image and a SHA-256 checksum. Before releasing, run `scripts/prepare_release.sh` and complete the separate privacy review in the [release guide](docs/RELEASING.md).

To verify on macOS 15 and 26, run [macOS checks](.github/workflows/ci.yml) manually in GitHub Actions. Pushes and pull requests do not trigger CI.

The retired web viewer remains available under the `web-final` tag in a checkout with the full history.

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)

The native and legacy web versions use the MIT license. Third-party dependencies retain their own licenses.
