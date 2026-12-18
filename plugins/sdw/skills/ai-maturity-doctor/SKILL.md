---
name: ai-maturity-doctor
description: Check that a machine can run /sdw:ai-maturity-check (Claude Code CLI signed in, PowerShell installed, the insights script parses, internet reachable) and fix what is missing with the person's approval. Use when someone asks to "check my setup for the maturity check", "why does ai-maturity-check not run", or before running /sdw:ai-maturity-check for the first time on a machine.
---

# AI Maturity Doctor

Check the requirements of `/sdw:ai-maturity-check` on this machine, show the result as a
table, and fix what is missing — one item at a time, only with the person's approval.

This skill must work on a machine that has no PowerShell yet: run every check with
whatever shell tool is available (Bash, or PowerShell on Windows). Never depend on `pwsh`
to run the checks that detect whether `pwsh` exists.

## Checks

Run them all, then print one table with the columns
**Requirement | Status (OK / MISSING) | Detail | Proposed fix**.

1. **OS** — detect Windows, macOS or Linux (`uname -s`; on Windows without `uname`, `$env:OS`). Always OK; the detail is the OS name.
2. **claude on PATH** — `claude --version`. Detail: the version. Fix: install Claude Code from https://code.claude.com/docs/en/setup (point to the page; do not run an installer).
3. **Signed in** — `claude auth status` prints JSON; OK when it contains `"loggedIn": true`. Never print the email, organisation or other account fields in the table. Fix: `claude auth login`. It is interactive, so tell the person to type `! claude auth login` themselves.
4. **PowerShell** — macOS/Linux: `pwsh -v`. Windows: `powershell -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'` or `pwsh -v` (either is enough; Windows PowerShell 5.1 is built in). Fixes:
   - Windows: nothing to install; if both fail, ask the person to check PATH.
   - macOS: Microsoft's preferred method is the signed PKG package from https://learn.microsoft.com/en-us/powershell/scripting/install/install-powershell-on-macos (download, double-click). If Homebrew exists (`brew --version`), the community formula documented by Microsoft is `brew install powershell` (the old `--cask` form no longer exists). If Homebrew is missing, point to the Microsoft page above rather than installing Homebrew.
   - Linux: https://learn.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-linux (point to the page; commands depend on the distribution).
5. **Insights script parses** — a parse-only check, because running the script would run `/insights`, which is slow. Skip it (status MISSING, detail "needs PowerShell") when check 4 failed. Otherwise run, with `pwsh` (or `powershell` on Windows when `pwsh` is absent) and `-ExecutionPolicy Bypass` added on Windows:

   ```
   pwsh -NoProfile -Command '$t = $null; $e = $null; $null = [System.Management.Automation.Language.Parser]::ParseFile("${CLAUDE_PLUGIN_ROOT}/skills/ai-maturity-check/scripts/get-insights-report.ps1", [ref]$t, [ref]$e); if ($e) { $e | ForEach-Object { $_.Message }; exit 1 }'
   ```

   Exit 0 is OK. Fix: if the file is missing or has parse errors, the plugin install is damaged — tell the person to reinstall with `/plugin install sdw@ai-workshop`.
6. **Internet** — fetch the headers of `https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md` (`curl -sSI -o /dev/null -w '%{http_code}' <url>`, or on Windows without curl `(Invoke-WebRequest -UseBasicParsing -Method Head <url>).StatusCode`). OK on HTTP 200. Fix: none to run; ask the person to check network, VPN or proxy access to raw.githubusercontent.com.

## Fixing

For each MISSING item, show the exact fix command and ask the person for approval before
running it — one item at a time. Never run a fix without approval. Fixes that are interactive
(`claude auth login`) or are a download in a browser are handed to the person; give the
command as `! <command>` for them to type. Do not fix anything the person declined.

## Finish

After the fixes, re-run all checks and print the final table. End with exactly one of:

- `Ready: run /sdw:ai-maturity-check` when every row is OK.
- The list of what is still missing, each with its fix.
