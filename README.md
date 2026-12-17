# configuration

Dotfiles and machine setup for two macOS profiles: `personal` and `zerofox`.
Shared configuration lives in `base/`. Each profile adds only what differs.

## Select a profile

Create a `.env` file in the repository root. Git ignores it.

```sh
echo 'DOTFILES_PROFILE=personal' > .env
```

The scripts stop if `DOTFILES_PROFILE` is missing or doesn't match a directory
in `profiles/`. An environment variable overrides `.env`:

```sh
DOTFILES_PROFILE=zerofox ./install.sh --show .zshrc
```

## Install

`install.sh` is a dry run unless you pass `--apply` (or `-a`). The dry run shows a diff
for each config file, missing Brewfile entries, macOS defaults that differ, and
the steps it would run.

```sh
./install.sh                # review
./install.sh --apply        # apply; replaced files go to ~/.config-backup/<timestamp>
./install.sh --only files   # config files only: no brew, pnpm, defaults, or hooks
./install.sh --show .zshrc  # print the file this profile renders
```

`~/.codex/config.toml` is written only when it's missing, because Codex keeps
machine state in it.

For T3 Code, the keys in [the two base files](base/home/.t3/userdata/) define
which preferences sync. `settings.json` holds model choices, favorites and
thread behavior. `client-settings.json` holds interface preferences.
[The T3 filter](t3.jq) selects the portable parts of nested settings.

`./copy.sh` compares only those preferences, even with an older snapshot.
`./install.sh --apply` merges them into existing files. Provider access,
device IDs, browser profiles, project overrides and new T3 settings stay on
each Mac. Switching model providers replaces the previous provider's model
options. Run `./copy.sh` before installing if you want to keep local edits.
Earlier installs left existing client settings alone.

Install also uninstalls Homebrew packages (formulae, casks, taps, and VS Code
extensions) that the Brewfile no longer lists. It compares against the Brewfile
of the previous install: a package that was listed then and isn't now gets
removed, while a package you installed since then is only reported, so you can
copy it with `copy.sh` first. On a machine's first install there's nothing to
compare against, so the dry run lists every unlisted package as a removal.

Global agent skills work the same way, from `agent-skills.txt`: install adds
missing skills with `skills add -g`, and removes skills the list dropped since
the previous install. Skills that aren't in the repo are always only reported,
including on a first install, because the repo has no earlier record of them.

The list has a section per set of agents. Each section starts with an `agents`
line, and its skills install for those agents only:

```text
agents claude-code codex
anthropics/skills frontend-design

agents claude-code
gabrielrojasc/skills google-docs
```

`copy.sh` puts each skill in the section that matches the agents it's installed
for, and adds a section for a new set of agents. When a skill moves to another
section, install removes it and adds it again for the new agents.

A source can include a subdirectory, as in `cursor/plugins/pstack`, for skills
the CLI finds only from there. `copy.sh` takes it from the skill's path in the
CLI's lock file, so add the skill however you like and run `copy.sh`.

`apps.txt` lists the apps in `/Applications` that you installed by hand. It
leaves out Apple's apps, Homebrew casks, and Mac App Store apps, because the
Brewfile covers the last two. These apps update themselves, so install never
installs or updates them. It only lists the ones this machine lacks.
`copy.sh` adds apps you install and removes apps you uninstall. A listed app
this machine never had stays listed, because the machine may just not have
installed it yet.

## Upgrade

`upgrade.sh` lists what's outdated, and upgrades it with `--apply` (or `-a`): Homebrew
formulae and casks (including casks that update themselves, followed by
`brew cleanup --prune=all`, which also deletes every cached download), Mac App Store
apps, the profile's toolchain (mise on `personal`, proto on `zerofox`), pnpm
globals, uv tools such as `cswap`, global agent skills (`skills update -g`), and
the Unblocked CLI (`unblocked update --yes`) and Boat CLI (`boat self-update`),
if they're installed. None of the skills CLI, Unblocked, or Boat can report
what's outdated, so the dry run only counts skills and prints the Unblocked and
Boat versions. Upgrading `cswap` also restarts its menu bar service, if it's
installed, so the service runs the new version.

```sh
./upgrade.sh          # list what's outdated
./upgrade.sh --apply  # upgrade it
```

Toolchain upgrades stay within the versions the toolchain config asks for, such
as `node = "lts"`.

## Copy changes back

After you change configuration on a machine, run:

```sh
./copy.sh
```

`copy.sh` compares each file with what `install.sh` last wrote and carries only
your local edits into the repository. Changes that another machine pushed, and
that this machine hasn't installed yet, are kept. Files that `install.sh --apply`
has never written on this machine are skipped, so run it once before your first
copy.

`copy.sh` shows each new change with its file and line, and asks who gets it:

- `y`: every profile. The change moves to `base/`.
- `n`: only this profile. The change stays in this profile's patch.
- `q`: only this profile, for this change and every one after it.

This machine keeps the change either way; the answer decides who else gets it.
When it finishes, `copy.sh` lists each file it changed and where the changes
went.

Other options:

- `--no-sort`: keep every new change in this profile's patch without asking.
- `--sort`: offer the hunks already in this profile's patches for promotion to
  `base/`.

Some merges need a hand fix:

- A local edit overlaps a change in the repository.
- A change in `base/` touches the same lines as this profile's patch.

In both cases the scripts leave that file alone and write the merged version,
with conflict markers, to `.conflicts/<key>`. For example, for `~/.zshrc`, fix
the markers in `.conflicts/home/.zshrc`, then run:

```sh
./copy.sh --resolve .zshrc
```

## Layout

```text
base/
├── home/                  # mirrors $HOME; shared by every profile
├── Brewfile
├── pnpm-globals.txt
├── agent-skills.txt       # "agents ..." sections of "<source> <skill>" per global skill
├── apps.txt               # apps installed by hand, one name per line
├── bots/                  # Grok Bot setup; never installed
└── Basic.terminal
profiles/<name>/
├── profile.sh             # install and copy hooks
├── bots.txt               # this profile's Grok Bot fleet
├── home/                  # whole files only this profile has; override base/
└── patches/               # one patch per base/ file this profile changes
bots/                      # Grok Bot snapshot, description, and skill scripts, field list
```

To see what a profile changes in a shared file, read its patch, for example
`profiles/zerofox/patches/home/.zshrc.patch`.

`base/bots/` records the Grok Bot setup, with each profile's differences in
its patches. See [bots/README.md](bots/README.md).

## Test

```sh
tests/e2e.sh
```

The test installs and copies each profile against a temporary copy of the
repository and a temporary `$HOME`. It writes a log to `~/tmp/dotfiles-e2e/`.
