# dotfiles

Neovim, zsh, tmux, git, and iTerm2 config for macOS, with a script that sets
up a new Mac from it.

## Set up a new Mac

```sh
xcode-select --install
git clone https://github.com/Sonjeet/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

1. `xcode-select --install` opens a dialog. Wait for it to finish; it provides
   git and a C compiler.
2. The repo is public, so `git clone` needs no GitHub login.
3. `install.sh` asks for your password when it installs Homebrew.

Then:

- Set your email in `~/.gitconfig.local`.
- Quit and reopen iTerm2 so it loads the settings from this repo.
- Run `exec zsh`, or open a new terminal window.

## What install.sh does

In order:

1. Installs Homebrew if it is missing, then everything in `Brewfile`.
2. Clones oh-my-zsh, zsh-autosuggestions, and zsh-syntax-highlighting.
3. Symlinks the configs into place. A file already at a target path is moved
   to `~/.dotfiles-backup/<timestamp>/` first.
4. Creates `~/.zshrc.local` and `~/.gitconfig.local` if they are missing.
5. Points iTerm2 at `iterm2/` for its settings.
6. Starts Neovim headlessly to install plugins at the commits in
   `lazy-lock.json`, the Mason packages, and the treesitter parsers. This
   takes a few minutes and downloads several hundred MB.
7. Runs the health check and exits nonzero if anything failed.

It is safe to run again. A second run changes nothing that is already in
place.

| Flag | Effect |
|---|---|
| `--dry-run` | Prints each step and changes nothing. |
| `--no-system` | Skips everything outside `$HOME`: Xcode Command Line Tools, Homebrew, and the iTerm2 settings. |
| `--no-nvim` | Skips the headless Neovim sync, and the Neovim part of the health check. |
| `--check` | Runs only the health check. |

## What is linked

| Repo path | Linked at |
|---|---|
| `zsh/.zshrc` | `~/.zshrc` |
| `zsh/.zprofile` | `~/.zprofile` |
| `tmux/.tmux.conf` | `~/.tmux.conf` |
| `nvim/.config/nvim/` | `~/.config/nvim` |
| `git/.gitconfig` | `~/.gitconfig` |
| `clang-format/.clang-format` | `~/.clang-format` |
| `mise/.config/mise/config.toml` | `~/.config/mise/config.toml` |

Because these are links, editing `~/.zshrc` edits the file in this repo.
Commit and push the change, then run `git pull` on the other Mac. Re-run
`install.sh` there only if the change adds a linked file, a Brewfile entry,
or a Neovim plugin, Mason package, or parser.

The mise config is linked, but mise itself is not installed or activated.

`.vimrc` at the top of the repo is an older Vim config. `install.sh` does not
link it.

## Machine-specific config

These three files hold anything that belongs to one machine. They are not in
this repo, and `install.sh` never overwrites them.

| File | Use |
|---|---|
| `~/.zshrc.pre.local` | Sourced at the top of `.zshrc`, before oh-my-zsh. For tool blocks that ask to be first. |
| `~/.zshrc.local` | Sourced at the end of `.zshrc`. For work PATHs, aliases, and tool init blocks. |
| `~/.gitconfig.local` | Included by `.gitconfig`. For `user.email` and other per-machine git settings. |

Two things write to the linked files without asking:

- Installers that append to `~/.zshrc` or `~/.zprofile`. Move their lines
  into one of the local files.
- `git config --global`, which writes to `~/.gitconfig`. Edit
  `~/.gitconfig.local` by hand for machine-specific settings.

The health check warns when this repo has uncommitted changes, which is how
both show up.

## iTerm2

`iterm2/com.googlecode.iterm2.plist` holds the profile, colors, and pointer
settings. `install.sh` sets two iTerm2 preferences so that it loads them:
`PrefsCustomFolder` to this repo's `iterm2/` folder and
`LoadPrefsFromCustomFolder` to true. The folder path is absolute, so re-run
`install.sh` if you move the repo.

Check the font on a new Mac. The profile's font is stored as
`JetBrainsMonoNF-Regular 12`. That name was read from the font file in Nerd
Fonts 3.5.1 and has not been tried in iTerm2 yet. Open Settings > Profiles >
Text. If the font shown is not JetBrainsMono Nerd Font, select it there.

When you change a setting, iTerm2 can offer to save it to the folder. Saving
writes to the plist in this repo, so review it with `git diff` before
committing.

## Versions

- Neovim plugins install at the commits in `nvim/.config/nvim/lazy-lock.json`.
- Homebrew formulae, Mason packages, oh-my-zsh, and the two zsh plugins
  install at their latest versions.
- `install.sh` runs `brew bundle install --no-upgrade`, so a re-run leaves
  installed formulae at the versions they have.

Shell history, Neovim undo history, and other personal state are not carried
over.

## Adding to the Neovim config

`install.sh` repeats two lists from the Neovim config, in `MASON_PACKAGES`
and `TS_PARSERS` near the top of the script. When you add a Mason package or
a parser to the config, add it there as well. A name left out still installs
the first time Neovim opens normally; it is only missing from the headless
sync and the health check.

## Tests

```sh
tests/sandbox.sh          # a few seconds
tests/sandbox.sh --full   # a few minutes, downloads several hundred MB
```

Both run `install.sh --no-system` against a temporary home directory and
delete it afterwards. The real home directory and system settings are not
touched. `--full` adds the headless Neovim sync, then opens a C++ file to
confirm that clangd attaches and highlighting is on.
