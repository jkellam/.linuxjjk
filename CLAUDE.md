# CLAUDE.md — `~/.linuxjjk`

Jeff's portable Linux environment in one directory: shell config, git config and tools, a
VS Code Brief/SlickEdit parity setup, and a few personal utilities. You copy it to any box and
run `init` (installer and health check in one). There is no build. The only automated tests
are for the VS Code helper extension. Everything else is tested by hand, using the method
under "Testing" below.

**The long-form docs are the source of truth. Read the relevant one before changing anything
non-trivial:**

- `setting-up-linuxjjk.md`: every `init` check in detail (state tables), the design rules,
  the "Traps found the hard way" section, how things were tested, and open items. Read it
  before touching `init`.
- `vscode-setup/setting-up-vscode.md`: the editor parity work, the stale-extension-copy
  failure mode, and the column/line-marking mechanics. Read it before touching
  `vscode-setup/`.
- `README.md`: the user-facing summary.

## Hard rules (from Jeff; breaking one is a bug)

1. **Never depend on the directory being named `.linuxjjk`.** Derive every path at runtime:
   `SCRIPT_DIR=$(dirname "$(realpath "${BASH_SOURCE[0]}")")` (python: `os.path.realpath(__file__)`).
   Docs may *say* `~/.linuxjjk`, but code may not hardcode it.
2. **`init` never overwrites or deletes a file it didn't create.** If it finds something
   unexpected, it reports it and leaves it alone.
3. **`init` colors describe the state `init` leaves behind**, not what it found:
   - green: correct, including "was missing, `init` fixed it".
   - yellow: possibly off, possibly deliberate, and nothing `init` can safely do.
   - red: **still wrong after `init` ran**.
   Bright yellow is `\e[1;33m` (`\e[0;33m` is brown). Every line of a multi-line warning is
   yellow, continuation lines included (use `cont`).
4. **Tally at the check level.** `red`/`yellow`/`green`/`cont`/`info` only print.
   `complain <error|warn> <msg>` prints *and* counts. Each `check_*` decides the tally after
   any repair, so nothing is counted twice and a repaired problem doesn't count.
5. **If a check doesn't apply to this machine, print nothing** (group absent, no `code` CLI,
   not Plasma, …) and return 0.
6. **Never push** (see `~/.claude/CLAUDE.md`). Ask before every push, naming repo, branch
   and remote. Also ask before syncing to the USB sticks: Jeff reviews before anything
   propagates.
7. Keep answers short. Don't recap the state of his machine back to him. Use American
   spelling (color, not colour) in anything new.
8. Never run the real monitor toggle (`work`/`home`/`toggle_input`/`go_home_helper.sh`)
   from a tool: it takes his screen away. Read-only `ddcutil getvcp` is fine. Never
   run a test scan unless asked: each scan locks the scanner's eSCL port for about 5
   minutes.

## Layout

```
init                     installer + health checker (bash, set -u, ~1600 lines)
kdeinit                  Fedora-only: repos, KDE Plasma, apps/codecs, Plasma settings, then init
kde/                     data kdeinit copies (konsole/ profile+colorscheme, solaar/rules.yaml)
bashrc_jjk               bash config; sourced by every interactive shell via init's hook
.aliases                 shell *functions* (not aliases); ~/.aliases symlinks here
.gitconfig               portable git config; ~/.gitconfig symlinks here; [include]s ~/.gitid
bin/                     on PATH (prepended by bashrc_jjk); `git-*` become git subcommands
  jjk_gitlog.py          shared one-screen log renderer (imported, NOT executable)
  git-trunk/tree/fsl/sl  log views: thin wrappers calling jjk_gitlog.screen_log()
  git-tidy-branches      find/delete local branches already landed (squash-merge aware); dry-run default
  git-meld-wrapper.sh    difftool --dir-diff wrapper; labels panes, keeps copy-back working
  go_home_helper.sh      runs toggle_input from a desktop keybinding (name kept: shortcuts point at it)
  mouse-buttons          python, prints Solaar names for Logitech mouse buttons (diverts temporarily)
  scanpdf / scanflatbed  Canon MF743Cdw eSCL scans -> PDF in ~/Documents/Scanned Documents
  syncthing-health       python, checks the local Syncthing REST API, sends KDE notifications on problems
vscode-setup/            self-contained sub-installer (own install.sh / check-install.sh / docs)
  source/extension.js    the local "brief-slickedit-helpers" extension (0.0.4)
  source/test/           headless node tests + hand-written vscode stub (kept out of the .vsix)
  brief-slickedit-helpers-0.0.4.vsix   hand-zipped (no vsce/node needed); must match source/
  keybindings.json       paired with the .vsix: ship and install them together
```

Machine-local, deliberately **not** in the repo: `~/.gitid` (git identity),
`~/.bashrc_local` (per-machine shell setup, may hold secrets, never copy it or quote from it),
`~/.config/linuxjjk/vscode.stamp` (payload hash), `~/.config/systemd/user/syncthing-health*`
(timer every 10 min, plus a login service with `KillMode=process`).

## How the pieces connect

- **Shell hook (`check_bashrc_hook`)**: if something actually globs `~/.bashrc.d/*`
  (Fedora), `init` symlinks `~/.bashrc.d/50-linuxjjk.sh` → `bashrc_jjk`. Otherwise it writes a
  `## >>> linuxjjk >>>` … `## <<< linuxjjk <<<` block into `~/.bashrc`. The block is compared
  whole, and written through the existing file (`cat > `) rather than `mv`. Then
  `verify_bashrc_hook` spawns a real interactive bash and reads `LINUXJJK_LOADED` /
  `LINUXJJK_DIR`. That variable is deliberately not exported.
- **`bashrc_jjk`** sets colors (`COLOR_*`), the prompt (uses `gitbranch` from `.aliases`,
  which rewrites `users/banshee/x` → `(~/x)`), menu-complete/history-search keys, an
  idempotent PATH (`~/.local/bin`, then `bin/` in front), `EDITOR=nano`,
  `CLAUDE_CODE_DISABLE_MOUSE_CLICKS=1`. It sources `~/.bashrc_local` last, or prints a
  yellow NOTE if that file is missing.
- **`.aliases`**: grep families (`cgrep hgrep cppgrep hppgrep pygrep agrep` plus `…i`
  variants), `ffind`, `detach`, `start` (dolphin/nemo/nautilus), `vs` (SlickEdit), and `code`.
  `code` opens a new window only if `is_on_current_desktop` finds no VS Code window on the
  current desktop: wmctrl on Cinnamon, `kdotool kwinscript` (≥0.3.0) on Plasma 6. Note the
  inverted convention: `is_on_current_desktop` returns **1 = yes, 0 = no**, and so does
  `isprog`. Also here: monitor control for the DELL U4025QW over `ddcutil` VCP 0x60, where
  `home`=0x0f (DisplayPort), `work`=0x19 (Thunderbolt), and `toggle_input` flips between them.
- **git**: `.gitconfig` includes `~/.gitid`. `merge.tool`=kdiff3, `diff.tool`=meld via the
  bare `git-meld-wrapper.sh`, which resolves through PATH. Aliases: `db dt dp changes mt lol
  low sb rbi rbc wc s top why graphviz`. **A git alias shadows a `git-<name>` script on
  PATH**, so never add an alias with the same name as a `bin/git-*` script.
- **Log views**: `jjk_gitlog.py` wraps to the terminal by display width (unicodedata), spends
  a budget of physical rows, and splits the graph prefix from the fields on a leading `%x1f`.
  `trunk_name()` asks `origin/HEAD` for main vs master rather than assuming. Scripts set
  `sys.dont_write_bytecode = True` so no `__pycache__` lands in `bin/` (gitignored anyway).
  Use `git <view> -h`; `--help` turns into a man lookup. `git-sl` hardcodes `USER = "jkellam"`.
- **Desktop shortcut (check 7)**: Ctrl+Alt+NumPad7, both the 7 and the Home form, runs
  `go_home_helper.sh`. On Cinnamon it goes into dconf custom slots, identified by command,
  with `custom-list` written last. On Plasma 6 it's
  `~/.local/share/applications/net.local.go_home_helper.sh.desktop`, plus kglobalaccel over
  gdbus: `doRegister` with an **empty** action name, then `unregister`, then
  `setForeignShortcutKeys`, then verify with `shortcutKeys` **and** `isActive`. Never write
  `kglobalshortcutsrc` directly.
- **VS Code (check 5)**: `init` runs `check-install.sh` (exit 0 = intact) and compares a hash
  of the payload (keybindings.json, settings-fragment.json, *.vsix, fonts/*.ttf; names and
  contents) with the machine-local stamp. It only runs `install.sh` when one of those
  fails, and refuses while VS Code is running.

- **`kdeinit`**: refuses unless os-release `ID` is exactly `fedora` (`KDEINIT_OS_RELEASE`
  overrides the path, for tests). Uses the same printers and tally as `init`, plus `would()` for
  `--dry-run`. The Plasma checks run only inside a Plasma session. Owned things: the KWin Konsole
  rule id `46141a48-…` (banshee's own, position only; Konsole saves its height per resolution), the Bambu stamp in `~/.local/state/linuxjjk/`, and `pins-set` in
  `~/.config/linuxjjk/kdeinit.state`. Everything else it finds is left alone. Plasma scripts:
  build `\n` with `String.fromCharCode` (gdbus unescapes it). Details are in the doc's
  "`kdeinit`" section.

## Working conventions

- Bash style used throughout: `##---` banner comments explaining *why*, `local` everywhere,
  `[[ ]]`, `${var:-}` under `set -u`, `tildify` for display paths. Comments are long and
  record the reasoning and the evidence. Keep that style, and update the long-form doc in
  the same change when behavior changes. Commits are small and imperative ("Have init
  install kdotool on Plasma").
- `init` check order matters: the checks that may need sudo (kdotool, then groups) run last.
- New `bin/` scripts need a `#!` line. `check_bin` only re-chmods files that have one.
  vfat sticks drop the execute bit, and `chmod` on vfat "succeeds" without doing anything,
  so re-test with `-x`.
- Changing the helper extension means bumping the version in `source/package.json`,
  hand-building a new `.vsix` (zip with `extension.vsixmanifest`, `[Content_Types].xml`,
  `extension/package.json`, `extension/extension.js`), removing the old `.vsix` (the install
  scripts refuse to run if there are two), and updating `keybindings.json` to match.
  Don't call an editor behavior "fixed" until Jeff confirms it in real use.

## Testing (the established method; nothing is "done" on inspection)

- Run against a **sandbox `$HOME`**, from a copy of the directory under a **different name**.
  Never run a test copy's `init` against the real home: it repoints `~/.bashrc` at the copy.
- Shim external commands on a throwaway PATH to reach branches you otherwise can't (`id`,
  `getent`, `sudo`, `pgrep`, `code`, `cargo`, `dnf`, `kdotool`, stub `check-install.sh` /
  `install.sh`). Past harnesses used `FAKE_*` env vars. Use a stand-in `ddcutil` with
  `FAKE_INPUT` for the monitor functions.
- Anything that spawns an interactive shell must be tested **under a pty**
  (`timeout 30 script -qec '…' /dev/null`) as well as with `</dev/null`. That's how the
  `bash -ic` SIGTTOU hang was missed: the guards are `setsid -w`, `</dev/null` and
  `timeout -k 5 15`, and all three are needed.
- Test with `env -i` for TTY/ssh conditions (an unset `XDG_CURRENT_DESKTOP` under `set -u`).
- Check colors as bytes (`| cat -v`).
- Extension: `bash vscode-setup/source/test/run-tests.sh` (needs `node`; 21 column-marking
  tests). Installed state: `bash vscode-setup/check-install.sh`.
- Plasma kglobalaccel can't usefully be faked, so test against the real one and clean up
  afterwards.
- The Claude Code process lacks some session groups (e.g. dialout), so group warnings from a
  tool-run `init` may be artifacts.

## Machine context (as of 2026-12-06)

- This box is **`banshee`**: Fedora 45 KDE Plasma 6, Wayland, user `banshee`. The other
  box mentioned in the docs is `jeffklinux` (Linux Mint, Cinnamon). A Windows machine
  exists too (`install.ps1`, SlickEdit source materials).
- Here the hook is the `~/.bashrc.d/50-linuxjjk.sh` drop-in. `~/.gitconfig` and
  `~/.aliases` are symlinks into the repo. `kdotool` 0.3.0 is in `~/.local/bin`. The VS
  Code stamp matches the current payload.
- Remote `origin` = `github.com/jkellam/.linuxjjk`, which is **public**, so anything
  pushed is published. Everything was pushed on 2026-12-06 with Jeff's OK
  (`origin/master` = `2909d8c`). Don't commit or push without being asked, and ask again
  before every push.

## Known stale spots / warts (verified 2026-12-06; not yet fixed)

- The press-and-hold accent popup is back on banshee (plasma-keyboard's
  `diacriticsPopupEnabled`). `kdeinit` fixes it, but `kdeinit` is uncommitted and not yet run
  for real here.

- `kdiff3` is **not installed on banshee**, though `.gitconfig` makes it `merge.tool`,
  so `git mergetool` fails here.
- `.gitconfig` carries Windows leftovers: `mergetool.meld.cmd` points at `~/AppData/...`
  (broken on Linux; `merge.tool` is kdiff3 so it's normally unused), `credential.helper =
  manager`, `[winUpdater]`, and `git top` converts `/` to `\`.
- `.aliases` `gitbranch()` hardcodes `users/banshee/`. `git-sl` hardcodes `jkellam`.
- The README's Gotchas say startup files must not print to stdout, yet `bashrc_jjk` echoes a
  NOTE when `~/.bashrc_local` is missing. That's interactive-only, so `scp` isn't affected.
- `install.ps1` steps 0/5/6/7 have never been run on Windows. Column marking (Alt+C,
  helpers 0.0.4) is still awaiting Jeff's verdict from real use. `lastmac.e` (an unported
  SlickEdit macro) is an open question for him.
- The USB-stick copies (`/media/banshee/USB321FD/.linuxjjk/`,
  `/media/banshee/2EA2-1DF1/linux/.linuxjjk/`, vfat) are stale. Ask before syncing.
