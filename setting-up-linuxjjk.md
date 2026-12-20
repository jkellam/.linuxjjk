# The `~/.linuxjjk` portable setup

Continuation doc. If you're a fresh Claude session reading this, this is the
whole state of the work — read it and carry on. It is the companion to
`vscode-setup/setting-up-vscode.md`, which covers the VS Code/SlickEdit parity
work in its own detail; this file covers everything else and how the two fit
together.

Written 2026-08-25 on `jeffklinux` (Linux Mint). Updated 2026-10-23 for the
Plasma box (`banshee`, then Fedora 44, Plasma 6.7): checks 7 and 8, the
monitor-input toggle, and the traps they turned up. Brought up to date
2026-12-06: `~/.bashrc_local`, the newer `bin/` scripts, `banshee` state and
open items. `CLAUDE.md` is the short orientation; this file is the long form.

## The goal

One directory that can be dropped onto any Linux box Jeff uses — new or
existing — to get his core environment running quickly **without breaking
anything already there**. Copy `~/.linuxjjk`, run `~/.linuxjjk/init`, done.

"Without breaking anything" is a real constraint, not a slogan. `init` never
overwrites or deletes an existing file it did not create; where it finds
something unexpected it reports and leaves it alone.

## Hard rules

These came from Jeff directly. Violating them is a bug, not a style choice.

**1. Never depend on the directory being named `.linuxjjk`.** Every path is
derived at runtime:

```bash
SCRIPT_DIR=$(dirname "$(realpath "${BASH_SOURCE[0]}")")
```

He *refers* to it as `~/.linuxjjk` when giving instructions, but the code must
survive a rename or a move. This is tested by copying the whole directory to a
different name and running against a sandbox `$HOME`.

**2. `init` color semantics — judged by the state `init` leaves behind, not by
what it found.**

| color | meaning |
|---|---|
| green | checked, already correct |
| yellow | something is off, but it might be fine / might be deliberate |
| red | **still wrong after `init` ran** |

The critical consequence: something missing that `init` then successfully
creates ends **green**. "Missing" is not itself an error — only "still broken
when `init` exits" is. Otherwise a perfectly successful first run on a fresh
machine would look like a screen of failures and he'd stop trusting the output.

**3. Tally at the check level, never inside a helper.** `red`/`yellow`/`green`
only print. `complain <level> <msg>` prints *and* counts. Each `check_*`
function decides the tally after any repair has been attempted. This is what
stops one problem being counted twice, or a repaired problem still counting as
an error.

**4. If something isn't applicable to this machine, say nothing at all.** A
group that doesn't exist, no `code` CLI, no `vscode-setup` directory — all
return 0 silently. Nagging about things that are simply not part of a given box
is noise.

**5. Bright yellow is `\e[1;33m`.** `\e[0;33m` is brown. Matches the
`COLOR_YELLOW` / `COLOR_BROWN` definitions in `bashrc_jjk`. A multi-line
warning must be **entirely** yellow — continuation lines included.

**6. Jeff's global rules apply** (see `~/.claude/CLAUDE.md`): never push, open a
PR, post to a tracker, or publish anything without his explicit say-so in the
current conversation. Also: keep answers short, and don't recap the current
state of his machine back to him — he knows.

## What's in the directory

```
~/.linuxjjk/
├── init                      the installer/health-checker (bash)
├── kdeinit                   Fedora only: Plasma + banshee's settings and apps, then init
├── kde/                      data kdeinit copies into place
│   ├── konsole/              MyProfile.profile, WhiteOnBlack.colorscheme (from banshee)
│   └── solaar/rules.yaml     Haptic button -> KWin Overview (from banshee)
├── bashrc_jjk               his bash config, sourced by ~/.bashrc
├── .aliases                  shell functions, sourced by bashrc_jjk
├── .gitconfig                portable git config; ~/.gitconfig symlinks here
├── bin/                      scripts that land on PATH
│   ├── git-meld-wrapper.sh
│   ├── git-tidy-branches
│   ├── jjk_gitlog.py         shared engine, imported by the four below
│   ├── git-trunk             `git trunk`
│   ├── git-tree              `git tree`
│   ├── git-fsl               `git fsl`
│   ├── git-sl                `git sl`
│   ├── go_home_helper.sh     toggles the monitor's input; run by the check 7 shortcut
│   ├── mouse-buttons         prints Solaar's name for each Logitech mouse button pressed
│   ├── scanpdf               feeder (duplex) scan from the Canon MF743Cdw to PDF
│   ├── scanflatbed           flatbed scan from the same scanner to PDF
│   └── syncthing-health      desktop alert when Syncthing stops syncing
├── vscode-setup/             VS Code Brief/SlickEdit parity setup
│   └── setting-up-vscode.md  its own continuation doc — read separately
├── CLAUDE.md                 short orientation for Claude sessions
├── README.md                 user-facing summary
└── setting-up-linuxjjk.md    this file
```

Machine-local files that live in `$HOME` and are deliberately **not** in here:

- `~/.gitid` — this machine's git identity. Never copied between machines.
- `~/.bashrc_local` — per-machine shell setup, sourced at the end of
  `bashrc_jjk` (see below).
- `~/.gitconfig`, `~/.aliases` — symlinks into this directory, made by `init`.

## `init`, check by check

Runs in this order. Every check is idempotent; re-running changes nothing that
is already correct.

### 1. `check_gitid` — `~/.gitid`

Holds only `[user] name/email`. The portable `.gitconfig` pulls it in with
`[include] path = ~/.gitid`, so identity is the one thing that differs per
machine.

| state | result |
|---|---|
| valid | green `~/.gitid valid (Name <email>)` |
| missing → prompt accepted | yellow while prompting, then green |
| missing → declined or EOF | red + what the file needs |
| missing → blank name/email given | red, nothing written |
| bad ini syntax | red + `git config -f ~/.gitid --list` to see git's complaint |
| no `user.name` / `user.email` / email fails a sanity regex | red, naming the specific problem |

Validity is judged by **git itself** (`git config -f "$GITID" --get user.name`),
not by grepping. If git can read it, git will use it — that's the only
definition that matters.

`confirm()` returns non-zero on EOF, so running non-interactively declines
rather than hanging.

### 2 & 3. `check_portable_symlink` — `~/.gitconfig` and `~/.aliases`

`check_portable_symlink <link> <target> <error|warn>`.

| state | result |
|---|---|
| symlink → correct target | green |
| missing | creates it, green |
| symlink → elsewhere, or dangling | at the level passed in |
| regular file | **always** yellow, regardless of level |
| neither file nor symlink | at the level passed in |
| target missing in this directory | **always** red — the directory is incomplete |

`~/.gitconfig` is passed `error` (wrong git config means committing with the
wrong identity or tooling); `~/.aliases` is passed `warn` (a machine-local
aliases file is plausible). Jeff chose that asymmetry deliberately.

`-L` is tested **before** `-e`, because `-e` is false for a dangling symlink and
that case deserves its own message.

### 4. `check_bashrc_hook` — getting `bashrc_jjk` sourced

Two mechanisms, chosen by what the machine actually offers:

| condition | action |
|---|---|
| something really loops over `~/.bashrc.d` | symlink `~/.bashrc.d/50-linuxjjk.sh` → `bashrc_jjk`; `~/.bashrc` untouched |
| otherwise | marker-delimited block appended to `~/.bashrc` |

```bash
## >>> linuxjjk >>>
##  Managed by ~/.linuxjjk/init -- edits between these markers are lost.
[ -f "/home/banshee/.linuxjjk/bashrc_jjk" ] && . "/home/banshee/.linuxjjk/bashrc_jjk"
## <<< linuxjjk <<<
```

Design decisions and why:

- **Detect the mechanism, not the distro.** The test greps for an actual glob
  over the directory (`\.bashrc\.d[^/]?/\*`), not for the directory's
  existence. A `~/.bashrc.d` that nothing sources would make the drop-in
  silently dead — and that exact trap exists on Mint, which has the directory
  but no loop. A distro check would also be wrong: Fedora only added its loop
  around F32, so an older RHEL account lacks it while an Arch user may have
  built one by hand.
- **The markers** make re-runs idempotent (delete between them, rewrite) and
  mark which lines `init` owns. That ownership boundary is what lets the
  competing-hook check work: strip our block first, and anything left that
  sources a config by name is definitely Jeff's. The `>>> name >>>` spelling is
  the convention conda/rustup/nvm/pyenv all use.
- **Correctness is a whole-block comparison** against exactly what `init` would
  write — `extract_bashrc_block` vs `bashrc_block_body` — not a grep of the
  block for our path. A block with one of its two paths edited must count as
  wrong.
- **Writes through the existing file** (`cat "$tmp" > "$BASHRC"`) rather than
  `mv`, so a `~/.bashrc` that is itself a symlink stays one and keeps its mode.
  One backup is taken the first time, at `~/.bashrc.linuxjjk.bak`.
- **`~/.bash_aliases` was considered and rejected.** Debian/Mint's stock
  `~/.bashrc` sources it if present, so it would have needed zero `.bashrc`
  edits. Rejected because it's semantically "your aliases", it's a single slot
  (any machine with a real one forces a fallback, so behavior would differ per
  machine), and `~/.bashrc` is a `/etc/skel` copy that is Jeff's to edit anyway.

Then `warn_competing_hooks` — any other uncommented line sourcing a config *by
name* (a distro's own directory loop is excluded) gets a yellow warning, since
it runs alongside ours and can override it.

Then `verify_bashrc_hook`, which is the only thing that actually proves the
hook works: spawn a fresh interactive bash and ask what it loaded.

| probe result | meaning |
|---|---|
| `1` and dir matches | green |
| `0` | red — hook installed but not firing |
| dir mismatch | red — two copies of the setup are installed |
| `≥2` | yellow — more than one hook installed |

**This function is dangerous to get wrong — see "The `bash -ic` hang" below.**

### 5. `check_vscode_setup`

`vscode-setup/` ships its own health check and installer, so `init` reimplements
nothing:

- `check-install.sh` — reports only, changes nothing, **exit 0 == healthy**
- `install.sh` — does the work; refuses to run while VS Code is open

It asks two independent questions, because `check-install.sh` can only answer
the first:

1. **Is the install intact?** — `check-install.sh`.
2. **Was it made from the *current* contents of this folder?** — a payload hash
   compared against a machine-local stamp.

Question 2 exists because of a real gap. `check-install.sh` reports a differing
`keybindings.json` with `note` (a `[warn]`, which does **not** increment
`$fail`), so it **exits 0** — deliberately, because from its point of view the
difference is ambiguous: the folder might be newer, or the active file might
have been edited on purpose. Before stamping, that meant editing
`keybindings.json` on another machine and copying it back left `init` reporting
green and installing nothing. Verified by experiment, not assumed.

**The stamp.** After a successful install, `init` writes a hash of the payload
to `${XDG_CONFIG_HOME:-~/.config}/linuxjjk/vscode.stamp`. Shipped hash ≠ stamp
means the folder changed since this machine was set up from it.

**The stamp is machine-local on purpose.** Putting it inside the portable
directory would make it travel along with the very changes it exists to detect.

**Payload** = the files that actually get installed somewhere:
`keybindings.json`, `settings-fragment.json`, `brief-slickedit-helpers-*.vsix`,
`fonts/*.ttf`. Filenames are hashed alongside contents, so adding, removing or
renaming one also changes the hash. Deliberately **excluded**: `install.sh`,
`check-install.sh`, `source/`, and `setting-up-vscode.md` — those are tooling
and notes, nothing installs them, so editing a comment must not force a
reinstall. A genuinely broken install is still caught by `check-install.sh` on
its own terms.

Hasher is the first of `sha256sum`, `sha1sum`, `md5sum`, `cksum` that exists.

| state | result |
|---|---|
| no `code` CLI, or no `vscode-setup/` dir | silent, return 0 |
| intact **and** hash matches stamp | green `healthy and up to date` |
| intact, no stamp yet, active `keybindings.json` matches shipped | adopt: write the stamp, green |
| intact, no stamp yet, active `keybindings.json` differs | treated as changed → offer install |
| intact but hash ≠ stamp | yellow "has changed since this machine was set up from it" → offer install |
| not intact | yellow "needs installing or repairing" → offer install |
| offering install, VS Code running | red — quit it and re-run |
| prompt declined | red + `cd … && bash install.sh` |
| install ok, re-check clean | **re-stamps**, green + yellow "start VS Code, then re-run check-install.sh" |
| install.sh failed, or install ran but check still fails | red |
| no hashing tool at all | green for the install + yellow that changes can't be detected |

The **adopt** row handles a machine set up before stamping existed (`jeffklinux`).
It avoids a pointless reinstall, but only adopts if the one thing
`check-install.sh` downgrades to a warning — the active `keybindings.json` —
really does match what ships here. Otherwise it declines to adopt and offers
the install.

Timestamps were considered instead of a hash and rejected: `cp -p` and
`rsync -a` preserve mtimes, so a file edited long ago elsewhere and copied back
would look older than the local install.

The trailing yellow after an install matters and is not decoration: per
`setting-up-vscode.md`'s "Stale extension copies" section, the stale-copy
reclaim happens on the *next* VS Code startup, so a clean bill of health only
means something after that start.

`init` re-checks with `check-install.sh` rather than trusting `install.sh`'s
exit code, and re-hashes rather than reusing the earlier value — `install.sh`
can take a while, and stamping something no longer on disk would hide the next
real change.

### 6. `check_bin` — the execute bit on `bin/`

`bin/` is found through PATH, so its scripts have to be executable. A round trip
through a USB stick loses that: the sticks are vfat and cannot store the bit, so
anything copied back lands as `644` and `git trunk` becomes "command not found"
with no obvious cause. This check restores it.

Only files starting with `#!` are touched — `bin/` is for scripts, and a stray
README has no business coming out executable.

| state | result |
|---|---|
| all scripts already executable | green `all N script(s) in bin/ are executable` |
| bit missing → chmod worked | green, naming what it fixed |
| `bin/` is on vfat/exfat (running from a stick) | yellow + where the real copy is |
| chmod genuinely failed | red + the files, ownership and mount options to check |

Not-executable-then-fixed is **green**, not yellow: it is right by the time the
line is printed, and a re-run finds nothing to do. Same rule as a created
`~/.gitid`.

**The trap this check exists to survive:** `chmod +x` on vfat **succeeds** —
exit status 0 — and changes nothing. Verified on both sticks 2026-08-26. So
trusting the exit status would report a fix that did not happen. Every chmod is
re-tested with `-x` instead, which is also what lets the vfat case be reported
as the harmless thing it is rather than as a failure.

### 7. `check_desktop_keybindings` — the monitor-input shortcut

Binds <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>NumPad 7</kbd> to
`bin/go_home_helper.sh`, which toggles the monitor's input (see "Monitor input"
below). Keypad 7 arrives as 7 with NumLock on and as Home with it off, so both
go on the one shortcut.

A dispatcher picks the desktop — `cinnamon_is_available` (the gsettings
schemas) first, then `plasma_is_available` (`$XDG_CURRENT_DESKTOP` or a
`plasmashell` on PATH) — and runs the shared pre-checks before handing over:

| state | result |
|---|---|
| neither Cinnamon nor Plasma | yellow, helper still works by hand |
| helper script missing | red |
| this copy is outside `$HOME` | yellow — a shortcut records an absolute path |
| installed / already bound / missing key added | green |
| a key added by hand in the desktop's settings | kept — only missing keys are added |

**Cinnamon** keeps it in dconf: `org.cinnamon.desktop.keybindings` custom
slots. The command is the identity, not the slot name (the settings panel hands
slots out first-free), and `custom-list` is written last so a half-written
shortcut never goes live.

**Plasma 6** does it the way System Settings' "Add Command" does, so the result
shows up there and can be edited there:

1. `~/.local/share/applications/net.local.go_home_helper.sh.desktop` with
   `Type=Application`, `Name`, `Exec`, `NoDisplay=true`, `StartupNotify=false`,
   `X-KDE-GlobalAccel-CommandShortcut=true`; then `kbuildsycoca6`.
2. Load it into kglobalaccel (`gdbus`, `org.kde.kglobalaccel` `/kglobalaccel`):
   `doRegister ['<file>', '', name, '']` — **empty action name** — then
   `unregister <file> ''`. See the trap below for why not `_launch`.
3. `setForeignShortcutKeys ['<file>', '_launch', …] [([738197559,0,0,0],), ([754974736,0,0,0],)]`
   — Qt key codes with modifiers ORed in: Ctrl+Alt+Num+7 and Ctrl+Alt+Num+Home.
   kglobalaccel writes `[services][…] _launch=` in `kglobalshortcutsrc` itself.
4. Read back with `shortcutKeys` **and** check the component's `isActive`.
   Bound keys alone do not prove a key press will launch anything.

Extra Plasma states: kglobalaccel unreachable (TTY/ssh, no session bus) is
yellow; the desktop file name taken by a different `Exec` is red and the file
is left alone; a loaded-but-inactive component is red with "log out and back
in" (kglobalaccel runs inside KWin and only rebuilds components at startup).

Never write `kglobalshortcutsrc` directly: a running kglobalaccel overwrites it
on its next save.

### 8. `check_plasma_kdotool` — `kdotool` 0.3.0+ on Plasma

`is_on_current_desktop` in `.aliases` (behind `code`, which opens a new VS Code
window only when none is on the current desktop) asks KWin through
`kdotool kwinscript --inline`. 0.3.0 is the floor: it added `kwinscript` and
dropped Plasma 5. Silent on anything but Plasma.

| state | result |
|---|---|
| 0.3.0+ on PATH | green |
| missing or older | yellow, then install / upgrade |
| build deps missing, `dnf` + `sudo` present | `sudo dnf install cargo dbus-devel` (dnf keeps its own `[y/N]`) |
| build deps missing, no `dnf`/`sudo` | red |
| build | `cargo install --locked --force --root ~/.local kdotool`, output to a temp log; tail shown on failure |
| afterwards, PATH finds 0.3.0+ | green |
| not on PATH / older copy earlier on PATH / bad version | red, naming which |

Judged by what PATH finds, since that is what `.aliases` runs. Built from
crates.io, not the distro: Fedora packages 0.2.x. `~/.local/bin` is ahead of
`/usr/bin` on PATH, so it also shadows an old distro copy. On Fedora `cargo`
pulls in the C linker and `dbus-devel` pulls in `pkg-config`, so those two
packages are the lot.

### 9. `check_group` — `dialout` and `i2c`

`dialout` for serial/USB-serial devices; `i2c` for `/dev/i2c-*`, which
`ddcutil` needs for the monitor-input switching in `.aliases`.

Runs **last**, after check 8: those two are the only checks that can need a
password. (`banshee` has no `i2c` group, so that half is silent there; Fedora's
udev rules give the session user access to the monitor's `/dev/i2c-*`.)

| state | result |
|---|---|
| group absent on this machine | **silent**, return 0 |
| in group, session has it | green |
| in `/etc/group` but session predates it | yellow + log out and back in |
| not in group | yellow, then prompt `Add … now? (needs your sudo password)` |
| added | green + yellow "log out and back in" |
| declined / EOF | red + `sudo usermod -aG <g> <user>` |
| `usermod` failed | red |
| no `sudo` on PATH | red + the manual command |

Two different questions, and the distinction is load-bearing:

```bash
in_group_system() { id -nG "$2" | tr ' ' '\n' | grep -qx -- "$1"; }   # /etc/group — what init can change
in_group_now()    { id -nG      | tr ' ' '\n' | grep -qx -- "$1"; }   # this process's credentials
```

The array is `REQUIRED_GROUPS`, **not** `GROUPS` — that name is a bash builtin
array and assigning to it is an error.

## `bashrc_jjk`

**Renamed from `.bashrc_jjk` on 2026-08-26.** It lives in `~/.linuxjjk`, not in
`$HOME`, so there was nothing for the leading dot to hide it from. Only `init`
referenced the old name; re-running it repoints `~/.bashrc`'s managed block at
the new path and reports `block repointed`. A machine still carrying the old
block keeps working in the meantime — the block is `[ -f … ] &&` guarded, so it
silently sources nothing rather than erroring, until `init` runs there.

**Per-machine setup lives in `~/.bashrc_local`** (since 2026-10-21, commit
`b2cd4a7`). `bashrc_jjk` sources it last, if present, and otherwise prints a
yellow one-line NOTE suggesting one. `PATH` and the `COLOR_*` variables are
already set by then, so the local file can use them. It stays behind when the
directory travels; typical contents are a `umask` for an NFS mount, an SDK's
setup script, license-server variables, API keys.

This replaced an earlier block at the bottom of `bashrc_jjk` that picked
settings by `uname -n` (`banshee` got `umask 002`, `jeffklinux` nothing, and an
unknown host a yellow nag). Keeping every machine's settings in the portable
file did not scale and put machine-only details into the shared copy.

The NOTE goes to stdout, which the README's "startup files must not print"
gotcha warns about. It is harmless in practice: only interactive shells reach
`bashrc_jjk` (plus `go_home_helper.sh`, whose output goes nowhere), so `scp`
and friends never see it.

Other changes made in the first session:

**Idempotent PATH.** Was `export PATH="$SCRIPT_DIR/bin:$HOME/.local/bin:$PATH"`,
which duplicated entries on every re-source (PATH is exported, so nested shells
and double hooks both hit it). Now:

```bash
for _dir in "$HOME/.local/bin" "$SCRIPT_DIR/bin"; do
    case ":$PATH:" in
        *":$_dir:"*) ;;
        *) PATH="$_dir:$PATH" ;;
    esac
done
unset _dir
export PATH
```

Same precedence (`$SCRIPT_DIR/bin` first — listed lowest-priority first since
each is prepended). Sourced 3×: was 6 entries, now 2.

**Load marker**, for `verify_bashrc_hook`:

```bash
LINUXJJK_LOADED=$(( ${LINUXJJK_LOADED:-0} + 1 ))
LINUXJJK_DIR="$SCRIPT_DIR"
```

**Deliberately not exported.** Every new shell starts at zero, so a count above
one means the file was sourced twice in *one* shell — i.e. two hooks — rather
than a value inherited from a parent.

## git config layout

```
~/.gitconfig  ->  ~/.linuxjjk/.gitconfig      (symlink, made by init)
~/.gitid                                       machine-local [user], included
```

`~/.linuxjjk/.gitconfig` has `[include] path = ~/.gitid` near the top. A missing
include is silently ignored by git, so a machine with no `~/.gitid` simply has
no identity — which git complains about on the first commit, and which `init`
catches first.

Migration on this box was verified rather than assumed: the portable file was
confirmed a strict superset of the old `~/.gitconfig` except `user.*` before the
old one was replaced; afterwards `git var GIT_AUTHOR_IDENT` was correct,
`git config --list --show-origin` showed the identity coming from `~/.gitid`,
and a real test commit in a scratch repo was authored correctly. Old file
preserved at `~/.gitconfig.pre-linuxjjk.bak` (on `jeffklinux`).

`merge.tool` / `merge.guitool` are `kdiff3` (`/usr/bin/kdiff3`, labeled
Base / Local (mine) / Remote (theirs)); meld is the difftool. The `git db`
alias diffs against `merge-base origin/HEAD HEAD`, so it works in both `main`
and `master` repos (2026-09-30).

`difftool.meld.cmd` was changed from `~/.local/bin/git-meld-wrapper.sh` to bare
`git-meld-wrapper.sh` so PATH resolves it. Trade-off: only works from shells
that sourced `bashrc_jjk`. Fine for an interactive-only tool.

Note `git config --global --list` does **not** expand includes — use
`--includes` or plain `git config --get`. Not a bug; just surprising.

## `bin/`

Created 2026-08-25. `gitbranch`, `git-meld-wrapper.sh`, and
`git-tidy-branches` were consolidated here out of `~/.local/bin` and the
top level of this directory. On `banshee`, a leftover
`~/.local/bin/git-meld-wrapper.sh` symlink to the old top-level location was
dangling and was removed 2026-12-06; `.gitconfig` names the wrapper bare, so
PATH finds `bin/`.

**`bin/gitbranch` was then deleted.** It was a python3 script duplicating the
`gitbranch()` shell function in `.aliases`, and shell functions beat PATH
lookups, so the script was dead code feeding nothing. Confirmed behaviorally
identical across 11 cases (normal branches, `users/banshee/*` → `(~/…)` rewrite,
other users' prefixes, detached HEAD, empty repo, non-git dir). The function is
also 3.2× faster — 100 invocations: 854 ms vs 2771 ms, ~19 ms off every prompt
render.

### `bin/jjk_gitlog.py` + `git-trunk`/`tree`/`fsl`/`sl` (2026-08-26)

All four aliases have been **removed from `.gitconfig`**. What replaced them is
one module holding the shared engine, plus four real scripts:

```
bin/jjk_gitlog.py   the engine: display-width math, wrapping, row budget,
                    git plumbing.  Not executable -- it is imported, not run.
bin/git-trunk       the first-parent log -- trunk only, no side branches
bin/git-tree        every local branch, against the remote trunk
bin/git-fsl         this branch's own commits, back to where it left its base
bin/git-sl          the stack: local and origin/jkellam/* branches since base
```

Each view is 20–55 lines: a `revs()` function if it needs one, and a call to
`screen_log(name=…, blurb=…, extra_log_args=…, revs=…)`. Everything else is in
the module. `git-trunk` has no `revs()` at all.

Selection was verified commit-for-commit against every original alias, in both
`fw-cypress` and `fw-cypress2`, on `main` and on a feature branch: same commits,
same order, all four. The comparison harness runs each under a 200-row pty so
neither side is cut short — it lives in the session scratchpad, not here.

Two bugs in the aliases were fixed on the way through:

- **`sl` died on a detached HEAD.** `git branch --format` prints a literal
  `(HEAD detached at abc1234)` line, which the alias split on whitespace into
  four bogus revision arguments: `fatal: Not a valid object name abc1234)`. The
  script uses `for-each-ref`, which only ever lists real refs.
- **`tree` died in a repo with no `origin/main`**, which it named
  unconditionally. It is now asked for only if it resolves.

**`main` vs `master` is asked, not assumed.** `trunk_name()` in the module
answers it, in order of how much the answer can be trusted: the
`refs/remotes/origin/HEAD` symref (authoritative, set at clone time, and copes
with a trunk called neither); then whichever of `origin/main`, `origin/master`
resolves; then `main`/`master` locally for a repo with no remote; then `"main"`
so callers always get a string. Cached per process — one extra `git symbolic-ref`
per command.

This mattered more than it looks. Hardcoded `origin/main` did not error in a
`master` repo — it **silently dropped commits**. Verified against a purpose-built
`master` clone whose `origin/master` was one commit ahead of anything local: the
hardcoded version showed that commit **zero** times, and labeled the trunk
`(master)` instead of `(origin/master, master)`. Checked against four repo
shapes: `main`, `master`, a `master` clone with `origin/HEAD` deleted (falls to
step 2), and one whose `origin/HEAD` points at `develop`.

`git <mode> --help` shows nothing useful — git turns that into `man git-<mode>`.
Use `git <mode> -h`, which the script handles itself.

Why it was rewritten: the alias ended in `| head -n $((LINES - 3))`, which counts
*logical* lines, while a terminal scrolls on *physical rows*. Any line wider than
the window wrapped and the output overran the screen — the exact thing the `- 3`
was there to prevent. Measured in `fw-cypress2` at 80×24, every one of the 21
lines it emitted was 119–154 columns wide, so 21 lines of log took about 42 rows
of a 24-row window. The script wraps instead, with a hanging indent at the subject
column, and spends a budget of physical rows: same repo and window, 21 rows, 10
commits, nothing over 80 columns. Date format is also shorter, `MM-DD HH:MM` on a
24-hour clock, which buys back 8 columns.

**Aliases shadow PATH.** Git resolves an alias *before* it searches PATH for
`git-<name>`, so a `git-foo` script is unreachable as `git foo` for as long as
`alias.foo` exists. That is why the alias had to go, not just be left unused.

**`--graph` implies `--topo-order`, and that is what makes a big repo feel slow.**
With no commit-graph file git walks the whole reachable history before emitting
line one, and `--max-count` does *not* bound that walk. On a synthetic
150k-commit repo: 21 commits without `--graph` 0.002 s, with `--graph` 0.42 s,
with `--graph` plus a commit-graph 0.003 s. So the fix for a slow repo is
`git commit-graph write --reachable` (or `git maintenance start`), not a smaller
count. None of the `fw-cypress*` clones have a commit-graph; at ~1000 commits they
walk in ~3 ms, so it has never mattered here.

**The `%x1f` sentinel.** The format string starts with `%x1f`, which terminates
git's graph prefix, so `line.split("\x1f")` separates graph from fields no matter
how deep the graph is or how much color git injected into the rails. Lines with no
`%x1f` are graph-only rows (`|\`, `|/`) and pass through untouched. Without the
leading separator there is no reliable way to tell where the rails stop.

Written in python3 rather than bash+awk for one reason: display width. Widths come
from `unicodedata` — 0 for combining marks and format characters, 2 for East Asian
Wide/Fullwidth, 1 otherwise — and getting that right in awk is where this class of
script normally breaks. Verified against glibc's `wcswidth` at widths from 120 down
to 30 columns: no row ever exceeds the window, no subject or author text is lost,
and a parenthesized author never splits across rows.

### `bin/scanpdf` and `bin/scanflatbed` (2026-10-13)

Scan from the Canon MF743Cdw (`printer.home`) over eSCL via sane-airscan,
color, 300 dpi (the most eSCL offers), letter size, to a PDF in
`~/Documents/Scanned Documents/scan_YYYYMMDD_HHMMSS.pdf` unless a name is
given. `scanpdf` takes the whole feeder, both sides (`--legal` for legal
height); `scanflatbed` takes one page from the glass. The scanner cannot
detect a document's size, so a smaller original lands on a letter page.

The device is the static `airscan:e0:Canon MF743Cdw` entry in
`/etc/sane.d/airscan.conf`, which uses `printer.home`; the scripts' `ESCL=`
URL must match it.

**Discovery works now, found 2026-12-20.** The entry was static because mDNS
did not cross the VLANs. Since 2026-12-13 the network's mDNS Proxy carries
the printer's Bonjour announcements, so `scanimage -L` also lists the scanner
as `airscan:e2:Jeff's Printer`. The static entry stays anyway: the
discovered name follows the printer's Bonjour name, which can change (the
printer renames itself when it sees its name in use, which is how it once
got a garbled one), and discovery takes time and can come back incomplete.

Both scripts first ask `…/eSCL/ScannerStatus` with a 10 s timeout. After every
scan the scanner's port 80 silently drops connections for about 5 minutes, and
`scanimage` then just hangs; the pre-check turns that into a message.
`scanpdf` also stops on `ScannerAdfEmpty`. Output goes to a temp file beside
the target and is renamed into place, so a jam never leaves half a PDF; a
partial feeder scan with a non-zero `scanimage` status is kept, with a
warning. Neither overwrites an existing file. `scanpdf` prints the result
path shell-escaped (`printf %q`), ready to paste; `scanflatbed` still prints
it raw.

Don't run a test scan unless Jeff asks: each one starts another 5-minute
lockout.

### `bin/mouse-buttons`

Prints Solaar's name for each button on a Logitech mouse as it is pressed —
for working out what to bind. Solaar only hears a button whose control is
*diverted*, so the script temporarily diverts every divertable control
(never saved to the device, undone on exit including Ctrl-C) and decodes the
`REPROG_CONTROLS_V4` notifications. Imports Solaar's own library from
`/usr/share/solaar/lib`, with shims for both 1.1.11 and 1.1.20. Quit the
Solaar tray app first: two processes talking HID++ to one receiver confuse
each other. `--list` lists the controls, `--seconds N` stops after N seconds.

### `bin/syncthing-health` (2026-10-25)

Asks the local Syncthing's REST API whether it is healthy and puts up a
critical KDE notification (with an "Open Syncthing" button) when it isn't:
a folder in error or paused, failed items, a peer unseen for 6+ hours,
entries in Syncthing's own error list, or Syncthing not answering at all.
It notifies on a new problem, reminds every 4 hours while the problem lasts,
and says once when it clears. State is in `~/.local/state/syncthing-health/`.
`--dry-run` prints the findings, `--test` shows a sample notification.

Why it exists: `~/Documents/.stfolder` vanished on 2026-09-25 (cause never
found), and the folder sat in "folder marker missing" for a month with
nothing scanned or sent. The only signs were the journal and this machine's
own GUI. The server's GUI still said this machine was "Up to Date", because
that label only means the remote has everything the *server* has.

Run by machine-local units in `~/.config/systemd/user/` (not in this repo):
`syncthing-health.timer` (5 min after the user manager starts, then every
10 min) and `syncthing-health-login.service` (wanted by
`graphical-session.target`; waits 90 s for Syncthing to start its folders,
then runs `--login`, which always shows an open problem). Both use
`KillMode=process` so the detached `notify-send --wait` that backs the button
outlives the script.

## Monitor input (`.aliases`, `bin/go_home_helper.sh`)

A DELL U4025QW driven over DDC/CI by `ddcutil` (VCP feature `0x60`):

| function | does |
|---|---|
| `home` | input → DisplayPort-1 (`0x0f`) |
| `work` | input → Thunderbolt (`0x19`; ddcutil calls it "Unrecognized value") |
| `input_source` | current input as ddcutil's hex digits, from `getvcp 60 --brief` (`VCP 60 SNC x0f` → `0f`) |
| `toggle_input` | `0f` → `work`; anything else → `home`; unreadable → error, no guess |

`go_home_helper.sh` runs `toggle_input` (2026-10-22; it used to always run
`home`). The name predates the toggle and is kept because installed shortcuts
point at it — renaming means migrating the shortcut on both desktops. It sources
`bashrc_jjk` itself (a keybinding's shell is non-interactive, so `~/.bashrc`
returns early) and uses `notify-send` on failure, since there is no terminal.

The monitor's KVM may move the keyboard along with the picture. Then the press
that switches back lands on the other machine, which needs the same shortcut —
it reads `19` and goes to DisplayPort.

## `kdeinit` (2026-12-06)

A second script, for standing up a **new Fedora machine** close to `banshee`.
It refuses anywhere but Fedora: `ID` in `/etc/os-release` must be exactly
`fedora`, so derivatives such as Asahi Remix are refused too.
`KDEINIT_OS_RELEASE` overrides the path, and exists only for testing that.
It also refuses to run as root. `--dry-run` prints `would:` lines and
changes nothing. Same printers, tally and color rules as `init`. At the end
it runs `init`.

Run it twice: once from any session (GNOME is fine), then reboot into Plasma
and run it again. The Plasma settings need the live session (KWin,
plasmashell, kglobalaccel over D-Bus), so outside Plasma they get one yellow
"log into Plasma and re-run".

| Section | What, and how |
|---|---|
| Repositories | RPM Fusion free/nonfree (release rpms), `fedora-cisco-openh264` (`dnf config-manager setopt`), Brave (`addrepo --from-repofile`), 1Password (key plus a hand-written `.repo`, as 1Password documents; an existing but disabled `1password.repo` is yellow and left alone), Proton VPN (the newest `protonvpn-stable-release-*.noarch.rpm` from the per-release directory listing). Each one only when it's not already enabled. |
| KDE Plasma | `sudo dnf install @kde-desktop-environment` (interactive) if `plasma-workspace` is missing. The login screen is `plasmalogin`, or `sddm` where that's missing: `systemctl enable --force` and disable the old one. GNOME is not removed. Needs a reboot. |
| Packages | One interactive `dnf install --skip-unavailable` of whatever is missing: apps, codecs and GPU packages picked by PCI vendor (`10de` NVIDIA: akmod-nvidia, cuda, libva-nvidia-driver; `8086` Intel: intel-media-driver, mesa-va-drivers-freeworld; `1002` AMD: mesa-va-drivers-freeworld). A fresh NVIDIA install warns to wait for akmods and, with Secure Boot on, prints the `kmodgenca` / `mokutil --import` steps. |
| Syncthing | `syncthing` is in the package list; then `systemctl --user enable --now syncthing.service`, the user unit Fedora's package ships, as on banshee. Pairing and folders are left to its web UI (`http://127.0.0.1:8384`). The `syncthing-health` units are not installed by kdeinit. |
| Claude Code | `curl -fsSL https://claude.ai/install.sh \| bash` if `claude` isn't found. |
| FreeCAD | Latest GitHub release AppImage, under its release name in `~/Applications`, with `freecad-<ver>.desktop` and icon `freecad-<ver>` built from the AppImage's own desktop file (`--appimage-extract`). This is banshee's convention. Older AppImages are listed, not deleted. |
| Bambu Studio | `~/Applications/BambuStudio.AppImage`, a fixed name so the pin never changes. Prefers a `fedora` asset, else `ubu24`/`ubuntu24`. The version goes in `~/.local/state/linuxjjk/bambustudio.version`. kdeinit updates only an AppImage it stamped itself; one with no stamp (banshee's) is left alone. Not updated while running. |
| Key hold | `kcminputrc [Keyboard] KeyRepeat=repeat`, `plasmakeyboardrc [General] diacriticsPopupEnabled=false`, `NumLock=0` (on at login). |
| Touchpads | Every KWin input device with `touchpad=true`: `naturalScroll` true and `tapToClick` false, live over D-Bus and in `kcminputrc [Libinput][vendor][product][name]`. |
| Konsole | Banshee's KWin rule, under banshee's own id `46141a48-…`: wmclass `konsole`, position 0,0, "apply initially" (3). On banshee it is already the rule there. No height in the rule, on purpose: Konsole saves its window size per screen setup (`~/.local/state/konsolestaterc`, `5120x2160 screen: Height`, or `2 screens: …` when docked), so a laptop screen and the big monitor each keep their own size. Only the first Konsole on a new setup opens at the default size. One catch: the size is saved on close under the resolution active *then*. Any other Konsole rule is yellow. `kde/konsole/*` is copied if absent; `DefaultProfile` is set if unset. |
| Desktops | `createDesktop` up to 6, `rows` = 1. Never removes one (more than 6 is yellow). |
| Shortcuts | Ctrl+Meta+Left/Right (352321554 / 352321556) on KWin's "Switch One Desktop to the Left/Right". These are Plasma's defaults, so normally just confirmed; existing keys are kept. |
| Mouse button | Solaar: `kde/solaar/rules.yaml` if there's no rules file (an existing one without the rule is yellow, never edited), and `solaar config "MX Master 4" divert-keys Haptic Diverted`. Solaar is stopped while changing these, since it rewrites its config on exit, then restarted. A mouse that isn't connected is yellow. |
| Panel / icons | Through `evaluateScript`. If there's exactly one panel: bottom, 34 px, `floating` false, `lengthMode` fill, `hiding` none, and any Pager widget removed. Plasma's default panel layout puts the Pager right after the app menu; it stays empty until a second desktop exists, so it appears once kdeinit makes six. Banshee's panel has none; Jeff removed it by hand. More than one panel is yellow. Pins are banshee's list minus desktop files not installed here, set **once** (`pins-set` in `~/.config/linuxjjk/kdeinit.state`); later only an old `freecad-*.desktop` pin is moved to the newest. Desktop `iconSize` = 1. |

**The press-and-hold popup, found 2026-12-06.** The earlier fix (2026-10-23)
removed imsettings. The popup came back with the Fedora 45 upgrade
(2026-11-12), which brought `plasma-keyboard` 6.8 as KWin's input method. Its
`diacriticsPopupEnabled` defaults to true, and `KeyRepeat` defaults to
`accent` when `QT_IM_MODULE=plasmaim`. kdeinit sets both. Not yet applied on
banshee, and whether it takes effect without logging out is unverified.

**Tested 2026-12-06:**

- `bash -n` and `shellcheck -S warning` both clean.
- Non-Fedora refusal (Ubuntu, Mint, Asahi Remix, no os-release); `--help`;
  a bad option.
- Dry run on banshee: plain, under a pty, and with `env -i`.
- A throwaway Fedora 45 container (`registry.fedoraproject.org/fedora:45`,
  test user with sudo, GitHub and claude.ai blocked):
  - the repos were really added, and are green on the re-run
  - all 24 package names resolve together (Syncthing, added later, makes 25) with no misses
  - declining dnf's prompts leaves red errors
  - non-Plasma gives the yellow line
  - the git gap this turned up is now fixed
- The Konsole rule, key-hold, profile and state checks were run against a
  sandbox `XDG_CONFIG_HOME` / `XDG_DATA_HOME`, using a copy of banshee's
  `kwinrulesrc`: empty config gets the rule and is green on the re-run;
  banshee's copy is green and left untouched; a foreign rule is yellow.
- Pager removal, against the real panel: a Pager added by script was removed,
  the re-run was green, and the widget order was identical to before.
- The panel write script was run against the real plasmashell with values
  identical to the current ones (a no-op; `done` returned, the applets file
  unchanged).

**Not yet exercised:**

- a full install to a real Plasma desktop
- the touchpad, desktop and shortcut *writes*
- the Solaar restart path
- the AppImage downloads (the integration code mirrors what was done by hand
  for banshee's FreeCAD)

## Traps found the hard way

Each of these cost real debugging time. Don't re-learn them.

### kglobalaccel: `doRegister` on `_launch` kills the shortcut

The first Plasma version loaded the component with
`doRegister ['<file>', '_launch', …]`. Keys bound, read back fine, and pressing
them **did nothing**. In kglobalacceld 6.7 (`KGlobalAccelDPrivate::addAction`),
loading the desktop file creates a working `_launch` marked *present*; then
`addAction` creates a second, plain `_launch` that replaces it and is never
present. The component's `isActive` was `false` — every stock component was
`true`. System Settings avoids this by registering an **empty** action name and
unregistering it, which is what `init` now does; it also checks `isActive`.

Live repair without a logout: `unregister <file> _launch`. On its next settings
write (~1 s) kglobalaccel drops a component with no shortcuts left
(`globalshortcutsregistry.cpp`), and the next load builds it properly.
Restarting kglobalaccel is not an option — on Plasma 6 Wayland it runs inside
KWin (`plasma-kglobalaccel.service` is inactive).

### kglobalaccel reports an empty key as `0`

A freshly loaded shortcut with no keys reports `([([0,0,0,0],)],)`. Handing that
back with the real keys binds an empty sequence (`_launch=\tCtrl+Alt+…` in
`kglobalshortcutsrc`). `plasma_current_keys` filters out `0`.

### `${XDG_CURRENT_DESKTOP,,}` under `set -u`

From a TTY or over ssh the variable is **unset**, not empty, and `init` runs
with `set -u` — so `plasma_is_available` aborted the whole run with "unbound
variable". Copy it with `${XDG_CURRENT_DESKTOP:-}` first. Found only by testing
with `env -i`.

### The `bash -ic` hang (the worst one)

`verify_bashrc_hook` originally ran `bash -ic` with stdin inherited. From a real
terminal, an interactive bash with a tty on stdin enables job control and calls
`tcsetpgrp()` to take the terminal — but it isn't the foreground process group,
so the kernel sends `SIGTTOU` and **stops** it. `init` then waits forever on a
process that will never run again, and **Ctrl-C cannot help**, because the
signal goes to the terminal's foreground group, not the stopped probe. Observed
directly as `PID 246509  T  bash -ic printf "__LINUXJJK_PROBE__ …`.

`timeout 15` was useless: **an interactive bash ignores `SIGTERM`.**

Three guards, all load-bearing:

```bash
setsid -w                # own session -> no controlling terminal to fight over (the actual fix)
</dev/null               # never read from the terminal
timeout -k 5 15          # escalate to SIGKILL, since SIGTERM is ignored
```

**Why it wasn't caught:** every earlier test passed `</dev/null`, which silently
avoided the whole failure mode. **Anything that spawns an interactive shell must
be tested under a pty** — `timeout 30 script -qec '…' /dev/null`.

### Startup files print to stdout

The probe originally read its answer by line position and got Ubuntu's
"To run a command as administrator…" hint from `/etc/bash.bashrc` instead. Now
it emits a tagged `__LINUXJJK_PROBE__ <count> <dir>` line and greps for it.

### `~` in a substitution replacement gets tilde-expanded

`${var/#$HOME/~}` silently does nothing — the `~` expands back to `$HOME`, so it
replaces the prefix with itself. It must be `\~`:

```bash
tildify() { printf '%s' "${1/#$HOME/\~}"; }
```

### `-f` follows symlinks

Jeff's premise for the `.bashrc.d` drop-in was that it needs a real file because
Fedora's loop uses `[ -f "$rc" ]`. Not so — `-f` dereferences, so a symlink to a
regular file passes. Only a *dangling* symlink or a symlink to a directory
fails. That's why the drop-in is a symlink.

### `~/.bashrc.d/*` doesn't match dotfiles

Hence `50-linuxjjk.sh`, not `.linuxjjk`. Worth knowing: the pre-existing
`~/.bashrc.d/.bashrc` on this box would be invisible to Fedora's loop.

### Do not run `init` from a copy

`SCRIPT_DIR` is wherever `init` is, by design — so running the copy **on the USB
stick** makes the stick the source, and `init` dutifully repoints
`~/.bashrc`'s managed block at `/media/.../init`, and reports `~/.gitconfig` /
`~/.aliases` as wrong because they point into `~/.linuxjjk`. Done by accident
2026-08-25 while smoke-testing a stick copy; fixed by re-running
`~/.linuxjjk/init`, which repointed the block back.

Harmless and self-correcting, but worth knowing before wondering why a shell
suddenly depends on a mounted stick. To *test* a copy, run it against a sandbox
`$HOME` — never the real one.

### `GROUPS` is a bash builtin array

Assigning to it is an error. The variable is `REQUIRED_GROUPS`.

### gdbus unescapes `\n` inside a plasmashell script

`gdbus call … evaluateScript 'print("x\n");'` fails with a JS syntax error:
gdbus turns `\n` into a real newline before plasmashell parses the string.
Build newlines and tabs with `String.fromCharCode(10)` / `(9)`.
Separately, `print()` output from `evaluateScript` comes back concatenated,
with no newlines added.

### Others

- A repaired problem must not still count as an error. First version reported
  `1 error(s)` after successfully creating `~/.gitid`.
- Grepping a managed block for our path passes a half-edited block. Compare the
  whole block.
- `id -nG` (process) vs `id -nG "$user"` (`/etc/group`) are different questions.
  Note the process Claude Code runs in lacks gid 20, so the `dialout` warning
  may be an artifact when `init` is run from a tool rather than Jeff's terminal.

## How this gets tested

No feature is called done on inspection. The pattern:

1. **Copy the whole directory to a different name** (`dotfiles-renamed`, `dot`)
   to prove nothing depends on `.linuxjjk`.
2. **Run against a sandbox `$HOME`** so the real home is never the test subject.
3. **Shim external commands** to reach otherwise-unreachable branches — `id`,
   `getent`, `sudo`, `pgrep`, `code`, plus stub `check-install.sh` /
   `install.sh` so no real install happens. Driven by `FAKE_*` env vars
   (`FAKE_SYSTEM_GROUPS`, `FAKE_SESSION_GROUPS`, `FAKE_EXISTING_GROUPS`,
   `FAKE_SUDO_RC`, `FAKE_PGREP_RC`, `FAKE_INSTALL_RC`).
4. **Run under a pty** (`script -qec … /dev/null`) as well as with
   `</dev/null`, and always with an outer `timeout`.
5. **Check colors as bytes** (`| cat -v`) rather than by eye.

Roughly 40 cases have been exercised this way: every `.gitid` state, every
symlink state, both hook mechanisms plus tampered/duplicate/absent variants,
all eight group states, all seven VS Code states, and color/no-color output.

Added 2026-10-22/23:

- **kdotool (check 8):** stub `cargo` / `dnf` / `sudo` / `kdotool` on a
  throwaway PATH, about 11 cases — not Plasma, current, missing, old, old copy
  earlier on PATH, not on PATH, build failure, built-but-wrong-version, no
  `dnf`, `dnf` not helping, `dnf` helping. Not yet run for real on `banshee`.
- **Plasma shortcut (check 7):** against the **real** kglobalaccel, since it
  cannot be faked usefully — fresh install, re-run, a key removed and restored,
  a key added by hand and kept, then cleaned up. Unreachable bus via a bogus
  `DBUS_SESSION_BUS_ADDRESS`; name collision via `XDG_DATA_HOME`; neither
  desktop via `env -i`. Final proof was Jeff pressing the key in both NumLock
  states and the journal showing `app-net.local.go_home_helper.sh@….service`.
- **`toggle_input`:** a stand-in `ddcutil` driven by `FAKE_INPUT`; the real
  `ddcutil` only for the read-only `getvcp`. Never run the real toggle from a
  tool — it takes Jeff's screen away.
- **KWin scripts:** `print()` output does not reach the journal here. To see a
  script's output, have it `callDBus` back to a listener, as kdotool does.

## `jeffklinux` (Linux Mint, Cinnamon) — as of 2026-08-26

Not revisited since; it has none of the 2026-10 work yet.
`~/.linuxjjk/init` output as of then:

```
~/.gitid valid  (Jeff Kellam <jeff.kellam@sesame.com>)
~/.gitconfig properly configured (symlink -> ~/.linuxjjk/.gitconfig)
~/.aliases properly configured (symlink -> ~/.linuxjjk/.aliases)
~/.bashrc sources ~/.linuxjjk/bashrc_jjk
a new interactive bash loads bashrc_jjk once, from ~/.linuxjjk
VS Code setup healthy and up to date with ~/.linuxjjk/vscode-setup
all 6 script(s) in bin/ are executable
WARNING: banshee is in the 'dialout' group, but this login session started before that.
         Log out and back in for it to take effect.
WARNING: banshee is in the 'i2c' group, but this login session started before that.
         Log out and back in for it to take effect.
```

Both remaining warnings clear on a log out / log back in.

## `banshee` (Fedora 45 KDE, Plasma 6, Wayland) — as of 2026-12-06

Checked read-only; `init` itself was not run.

- Hook is the `~/.bashrc.d/50-linuxjjk.sh` drop-in (Fedora loops over the
  directory), which holds nothing else. `~/.gitconfig` and `~/.aliases` are
  symlinks into this directory; `~/.gitid` and `~/.bashrc_local` exist.
- The Plasma shortcut is installed, both keys bound in kglobalaccel, and was
  confirmed by Jeff in both NumLock states (2026-10-23). Its label still reads
  "Monitor to DisplayPort (home)": `init` only sets the name when it creates the
  shortcut. Rename in System Settings, or delete it and re-run `init` to get
  "Toggle monitor input (DisplayPort / Thunderbolt)".
- **`kdotool` 0.3.0 is installed** in `~/.local/bin`, by `cargo install` from
  crates.io (`~/.local/.crates.toml`; binary dated 2026-10-21 06:31). The
  2026-10-23 version of this doc said it was not installed yet; that was wrong
  or out of date when written.
- The VS Code stamp in `~/.config/linuxjjk/vscode.stamp` matches the current
  payload hash.
- `banshee` is in `dialout`; there is no `i2c` group (Fedora's udev rules give
  the session user the monitor's `/dev/i2c-*`), so that check is silent.
- **`kdiff3` is not installed**, though `.gitconfig` makes it the merge tool —
  `git mergetool` fails here until it is (`sudo dnf install kdiff3`).
- Syncthing health units are installed in `~/.config/systemd/user/` (see
  `bin/syncthing-health` above).
- Whether a full `init` has run since checks 7 and 8 changed is not recorded.
- **The press-and-hold accent popup is back** (plasma-keyboard; see `kdeinit`).
  `kdeinit --dry-run` here wants to change only that, the touchpad
  "Logitech USB Receiver" (event7, a real multitouch touchpad behind the
  receiver; the MX Master is event2), and kdiff3.

## Open items

**Needs Jeff's decision or action:**

- **Everything is pushed** as of 2026-12-06, with Jeff's OK (`origin/master` =
  `2909d8c`, which includes the 2026-10 commits, `CLAUDE.md`, the `scanpdf`
  change and `bin/syncthing-health`). `origin` is a **public** GitHub repo.
  Ask before every push.
- **`kdiff3` missing on `banshee`** — install it, or change `merge.tool`.
  `kdeinit` installs it.
- **`kdeinit` is uncommitted and not yet run for real on `banshee`.**
- **The USB sticks are stale again** — none of the 2026-10 or later work is on
  them. Ask before syncing.

- **Both USB sticks were re-synced 2026-08-26** and verified identical to
  `~/.linuxjjk` (30 files each) — `bin/` gained `jjk_gitlog.py` and the four view
  scripts, and `.gitconfig`, `init` and this file were updated. No symlinks are
  involved any more, so the sticks are a faithful copy. Previously synced
  2026-08-25 (25 files):
  `/media/banshee/USB321FD/.linuxjjk/` and
  `/media/banshee/2EA2-1DF1/linux/.linuxjjk/`. Superseded files on both were
  deleted at his instruction (old flat `.aliases`/`.bashrc_jjk`, `gitbranch`,
  `gitbranch.py3`, the top-level `setting-up-vscode.md`, and the old top-level
  `vscode-setup/` on 2EA2-1DF1; `gitbranch` and `git-meld-wrapper.sh` on
  USB321FD). He is explicit about reviewing before things propagate — ask before
  syncing again.
- **The USB copy of `vscode-setup` is now stale.** `~/vscode-setup/` was the
  other redundant copy and was deleted 2026-08-25 after confirming it was
  byte-identical to `vscode-setup/` here.
- **On `jeffklinux`, `~/.bashrc.d/` still holds the predecessor setup** (`.bashrc`, an older fork
  of `bashrc_jjk`; `.aliases`, an older fork with `ddccontrol`-based
  `laptop`/`windows`/`homepc` instead of `ddcutil`-based `work`/`home`). Nothing
  sources it any more — he removed the hand-added hook from `~/.bashrc`. Safe to
  retire when he's ready.
- **Log out / back in** for `dialout` and `i2c` on `jeffklinux`.

**USB round-trip notes:**

- Both sticks are **vfat**, mounted `fmask=0022,showexec`, so **the executable
  bit does not survive**. `init` comes back as `644`. Not a blocker — run
  `bash ~/.linuxjjk/init`, or `chmod +x init` after copying back.

  `bin/` used to be affected too, and silently: a `git-*` script back from a
  stick is unexecutable, so `git <name>` falls through to "not a git command"
  with nothing pointing at the permissions. `check_bin` now repairs
  that on every `init` run (check 6), so `bash ~/.linuxjjk/init` is the whole
  recovery. `init` itself still needs the `bash` prefix that one time, since it
  cannot chmod itself before it runs. The `vscode-setup` scripts were never
  affected — `init` invokes those via `bash` explicitly.
- vfat cannot store symlinks either, but nothing in `~/.linuxjjk` is a symlink
  (they all live in `$HOME` and are created by `init`), so that costs nothing.

**Known warts, not yet addressed:**

- **`.aliases` hardcodes `users/banshee/`** in `gitbranch()`. On a machine where
  he's a different user, the `(~/feature)` branch-name rewrite silently stops
  firing. `$USER` or a configurable prefix would travel better.
- **`git-sl` hardcodes `USER = "jkellam"`** for the `origin/<user>/*` branches
  in the stack — same portability problem.
- **`mergetool.meld.cmd` is broken on Linux** — points at
  `'~/AppData/Local/Programs/meld/meld'`, a Windows path. `merge.tool` is
  kdiff3, so this only bites with `git mergetool --tool=meld`. It's in the
  portable file, so it follows him everywhere.
- **Other Windows leftovers in `.gitconfig`**: `credential.helper = manager`
  (overridden for github.com and gist by `gh auth git-credential`),
  `[winUpdater]`, and `git top`, which rewrites `/` to `\`.
- **`init` is bash-only** by design (`BASH_SOURCE`, `bind`, that `PS1`). A zsh
  or macOS machine is a separate problem, not a tweak.
- Backups left behind on `jeffklinux`: `~/.gitconfig.pre-linuxjjk.bak`,
  `~/.bashrc.linuxjjk.bak`. Delete when confident. (None on `banshee`.)

**From the VS Code side** (see `vscode-setup/setting-up-vscode.md` for detail):

- Column marking (Alt+C, helpers 0.0.4) is installed and passes 21 headless
  tests but is **still awaiting his verdict from actual use**.
- `lastmac.e` holds one unbound, unported SlickEdit macro — ask if he wants it.

## Related Claude memory

The first session saved `feedback_init_status_colors.md` and
`feedback_answer_brevity.md` in `~/.claude/projects/-home-banshee/memory/`.
Neither exists any more (checked 2026-12-06). The color rule lives in "Hard
rules" above and in `CLAUDE.md`; brevity is covered by the memory
`answer_the_question_asked.md`. Also relevant: `never_push_without_permission.md`
and `scanner_post_scan_lockout.md`.
