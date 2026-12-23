# Codex CLI for Mavericks

OpenAI `codex` for Mac OS X 10.9 Mavericks.

Well, actually, it's just a script named `codex` that fetches and installs our latest 10.9 build.

## How to use

```sh
curl -fsSL https://github.com/Mavergreen/codex-cli/releases/latest/download/install.sh | sh
```

That installs the standalone archive in your home directory, as you, with no `sudo`: it unpacks under `~/.local/share/codex-cli` (`$XDG_DATA_HOME/codex-cli` when `XDG_DATA_HOME` is set to an absolute path) and links `~/.local/bin/codex`. Run it again to update. With the pkg installed too, it still installs the archive, and says so.

Run `~/.local/bin/codex` directly, or use the command the installer prints if that path is taken. If `codex` is missing or runs something else, put the new launcher first for this Terminal session with

```sh
export PATH="$HOME/.local/bin:$PATH"
```

To keep that change, add the same line to your shell's startup file.

If you prefer a shared command, the installer also prints a block you can copy to create `/usr/local/bin/codex` with `sudo`. It refuses to overwrite an existing command. The shared launcher checks the current account for a standalone install each time it runs, then falls back to the system package. If neither is installed, it prints the one-line install command for that account.

To install the `.pkg` products instead, system-wide with `sudo` and kept current by their updaters:

```sh
curl -fsSL https://github.com/Mavergreen/codex-cli/releases/latest/download/install.sh | sh -s -- --pkg
```

## Shell commands

The commands Codex runs for you find [Agent Command Shims](https://github.com/Mavergreen/agent-command-shims) first on `PATH`, so the GNU-style `head`, `sed`, `date`, `timeout` and others it writes work on Mac OS X 10.9, whatever your shell's startup files put first.

## Computer use

Codex comes with the [computer-use-macosx](https://github.com/Mavergreen/computer-use-macosx) MCP server, so it can see and drive your Mac. To turn it off, add this to `~/.codex/config.toml`:

```toml
[mcp_servers.computer-use-macosx]
enabled = false
```
