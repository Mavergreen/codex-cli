# Codex CLI for Mavericks

OpenAI `codex` for Mac OS X 10.9 Mavericks.

Well, actually, it's just a script named `codex` that fetches and installs our latest 10.9 build.

## How to use

```sh
curl -fsSL https://github.com/Mavergreen/codex-cli/releases/latest/download/install.sh | sh
```

## Computer use

Codex comes with the [computer-use-macosx](https://github.com/Mavergreen/computer-use-macosx) MCP server, so it can see and drive your Mac. To turn it off, add this to `~/.codex/config.toml`:

```toml
[mcp_servers.computer-use-macosx]
enabled = false
```
