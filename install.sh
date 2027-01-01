#!/usr/bin/env bash
#
# Sets up a Mac from this repo. Idempotent. Safe to re-run. Anything it would
# overwrite is moved to ~/.dotfiles-backup/<timestamp>/ first.
#
#   ./install.sh              install tools, link configs, sync Neovim, check
#   ./install.sh --dry-run    print what would happen, change nothing
#   ./install.sh --no-system  skip every step that reaches outside $HOME:
#                             Xcode Command Line Tools, Homebrew, iTerm2 settings
#   ./install.sh --no-nvim    skip the headless Neovim sync (plugins, Mason
#                             packages, parsers)
#   ./install.sh --check      run only the health check
#
# Flags combine, e.g. ./install.sh --dry-run --no-system
#
# Written for the bash 3.2 that ships with macOS: no associative arrays.
#
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ZSH_DIR="${ZSH:-$HOME/.oh-my-zsh}"
ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH_DIR/custom}"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
NVIM_DATA="${XDG_DATA_HOME:-$HOME/.local/share}/nvim"
NVIM_LOCK="$DOTFILES/nvim/.config/nvim/lazy-lock.json"
ITERM_DOMAIN="com.googlecode.iterm2"
ITERM_FOLDER="$DOTFILES/iterm2"
FONT_FILE="$HOME/Library/Fonts/JetBrainsMonoNerdFont-Regular.ttf"

# What Neovim should end up with. These repeat lists from the Neovim config so
# that the config itself needs no changes. Keep them in step with:
#   MASON_PACKAGES  nvim/.config/nvim/lua/plugins/lsp.lua
#                   (mason-lspconfig and mason-tool-installer ensure_installed)
#   TS_PARSERS      nvim/.config/nvim/lua/plugins/treesitter.lua (parsers)
# A name missing here still installs the first time Neovim opens normally.
MASON_PACKAGES="clangd pyright ruff clang-format codelldb debugpy stylua"
TS_PARSERS="c cpp cmake python lua vim vimdoc query markdown markdown_inline json yaml toml bash"

# <path in the repo>:<path under $HOME>
LINKS=(
  "zsh/.zshrc:.zshrc"
  "zsh/.zprofile:.zprofile"
  "tmux/.tmux.conf:.tmux.conf"
  # The whole directory, not single files: init.lua requires modules under
  # lua/, and lazy.nvim writes lazy-lock.json back through the link.
  "nvim/.config/nvim:.config/nvim"
  "git/.gitconfig:.gitconfig"
  "clang-format/.clang-format:.clang-format"
  "mise/.config/mise/config.toml:.config/mise/config.toml"
)

DRY_RUN=0
NO_SYSTEM=0
NO_NVIM=0
CHECK_ONLY=0

for arg in "$@"; do
  case "$arg" in
    --dry-run)   DRY_RUN=1 ;;
    --no-system) NO_SYSTEM=1 ;;
    --no-nvim)   NO_NVIM=1 ;;
    --check)     CHECK_ONLY=1 ;;
    *)
      echo "ERROR: unknown option: $arg" >&2
      echo "usage: $(basename "$0") [--dry-run] [--no-system] [--no-nvim] [--check]" >&2
      exit 2
      ;;
  esac
done

say()  { printf '  %s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }
die()  { echo "ERROR: $*" >&2; exit 1; }
run()  { if [ "$DRY_RUN" = 1 ]; then say "would: $*"; else "$@"; fi; }

# --- link <repo-relative-path> <target> ------------------------------------
# Symlinks target -> repo file. Existing real files are moved to $BACKUP.
link() {
  local src="$DOTFILES/$1" dst="$2"

  if [ ! -e "$src" ]; then
    say "SKIP $dst (missing in repo: $1)"
    return
  fi
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    say "ok   $dst"
    return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    say "backup $dst -> $BACKUP/"
    run mkdir -p "$BACKUP/$(dirname "${dst#"$HOME"/}")"
    run mv "$dst" "$BACKUP/${dst#"$HOME"/}"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  say "link $dst -> $src"
}

# Prints the path to brew, or nothing. Apple Silicon Macs install it to
# /opt/homebrew, Intel Macs to /usr/local; neither is on PATH in a new shell.
find_brew() {
  if command -v brew >/dev/null 2>&1; then
    command -v brew
  elif [ -x /opt/homebrew/bin/brew ]; then
    echo /opt/homebrew/bin/brew
  elif [ -x /usr/local/bin/brew ]; then
    echo /usr/local/bin/brew
  fi
}

# Prints "<major>.<minor>" for the nvim on PATH, or nothing.
nvim_version() {
  nvim --version 2>/dev/null | sed -n '1s/^NVIM v\([0-9][0-9]*\.[0-9][0-9]*\).*/\1/p'
}

# Plugin names pinned in lazy-lock.json, one per line.
locked_plugins() {
  sed -n 's/^  "\([^"]*\)": {.*/\1/p' "$NVIM_LOCK"
}

# --- system tools ----------------------------------------------------------
# Everything here reaches outside $HOME, so --no-system skips all of it.
stage_system() {
  step "System tools"
  if [ "$NO_SYSTEM" = 1 ]; then
    say "skip (--no-system)"
    return
  fi

  [ "$(uname -s)" = "Darwin" ] || die "this script supports macOS only"

  # git, a C compiler, and Homebrew itself all need the Command Line Tools.
  if xcode-select -p >/dev/null 2>&1; then
    say "ok   Xcode Command Line Tools"
  elif [ "$DRY_RUN" = 1 ]; then
    say "would: xcode-select --install, then stop until it finishes"
  else
    say "Xcode Command Line Tools are missing. Starting the installer."
    xcode-select --install || true
    echo >&2
    echo "Finish the Command Line Tools install in the dialog that opened," >&2
    echo "then run this script again." >&2
    exit 1
  fi

  local brew_bin
  brew_bin="$(find_brew)"
  if [ -n "$brew_bin" ]; then
    say "ok   Homebrew at $brew_bin"
  elif [ "$DRY_RUN" = 1 ]; then
    say "would: install Homebrew with the official install script"
  else
    say "installing Homebrew (it asks for your password)"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    brew_bin="$(find_brew)"
    [ -n "$brew_bin" ] || die "Homebrew installed but brew was not found"
  fi

  if [ -z "$brew_bin" ]; then
    say "would: brew bundle install --no-upgrade --file $DOTFILES/Brewfile"
    return
  fi

  # Put brew and the tools it installs on PATH for the rest of this script.
  eval "$("$brew_bin" shellenv)"

  # --no-upgrade: a re-run installs what is missing and leaves the versions
  # already installed alone. The check itself must not update Homebrew, so
  # that a dry run changes nothing.
  if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --no-upgrade --file "$DOTFILES/Brewfile" >/dev/null 2>&1; then
    say "ok   every Brewfile entry is installed"
  else
    run brew bundle install --no-upgrade --file "$DOTFILES/Brewfile"
  fi
}

# --- prerequisites ---------------------------------------------------------
stage_prereqs() {
  step "Checking prerequisites"
  local missing="" c
  for c in zsh git; do
    command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
  done
  [ -z "$missing" ] || die "required but not installed:$missing"
  say "zsh  $(zsh --version | cut -d' ' -f2)"
  say "git  $(git --version | cut -d' ' -f3)"

  # The Brewfile installs these. Linking still works without them, so a
  # missing one is reported here and again by the health check.
  for c in nvim tmux fzf; do
    if command -v "$c" >/dev/null 2>&1; then
      say "$c  found"
    elif [ "$NO_SYSTEM" = 1 ]; then
      say "$c  MISSING - it is in the Brewfile; run without --no-system to install it"
    else
      say "$c  MISSING - it is in the Brewfile; check the Homebrew output above"
    fi
  done
}

# --- oh-my-zsh and third-party zsh plugins ---------------------------------
clone_plugin() {
  local name="$1" url="$2" dir="$ZSH_CUSTOM/plugins/$1"
  if [ -d "$dir" ]; then
    say "ok   $name"
  else
    say "cloning $name"
    run mkdir -p "$ZSH_CUSTOM/plugins"
    run git clone --depth=1 "$url" "$dir"
  fi
}

stage_ohmyzsh() {
  step "oh-my-zsh"
  if [ -d "$ZSH_DIR" ]; then
    say "ok   already installed at $ZSH_DIR"
  else
    say "cloning into $ZSH_DIR"
    run git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$ZSH_DIR"
  fi

  # Upstream copies of the two plugins .zshrc lists last. A plugin under
  # $ZSH_CUSTOM/plugins takes precedence over one oh-my-zsh bundles, and older
  # oh-my-zsh versions bundle neither.
  step "Third-party zsh plugins"
  clone_plugin zsh-autosuggestions     https://github.com/zsh-users/zsh-autosuggestions.git
  clone_plugin zsh-syntax-highlighting https://github.com/zsh-users/zsh-syntax-highlighting.git
}

# --- symlinks --------------------------------------------------------------
stage_links() {
  step "Linking configs"
  local entry
  for entry in "${LINKS[@]}"; do
    link "${entry%%:*}" "$HOME/${entry#*:}"
  done
}

# --- machine-local files ---------------------------------------------------
# Created once, never overwritten, never tracked.
stage_local() {
  step "Machine-local files"
  if [ -f "$HOME/.zshrc.local" ]; then
    say "ok   ~/.zshrc.local exists (not managed by this repo)"
  else
    say "creating empty ~/.zshrc.local for machine-specific shell config"
    run touch "$HOME/.zshrc.local"
  fi

  if [ -f "$HOME/.gitconfig.local" ]; then
    say "ok   ~/.gitconfig.local exists (not managed by this repo)"
  elif [ "$DRY_RUN" = 1 ]; then
    say "would: create ~/.gitconfig.local with an email template"
  else
    say "creating ~/.gitconfig.local - set your email for this machine in it"
    cat >"$HOME/.gitconfig.local" <<'EOF'
# Machine-specific git config. Included by ~/.gitconfig, not tracked by the
# dotfiles repo. Uncomment and set the email to use on this machine:
#
# [user]
# 	email = you@example.com
EOF
  fi
}

# --- iTerm2 ----------------------------------------------------------------
# iTerm2 reads its settings from a folder when these two keys are set. They
# live in the macOS defaults database, not under $HOME, so --no-system skips
# this stage.
stage_iterm() {
  step "iTerm2 settings"
  if [ "$NO_SYSTEM" = 1 ]; then
    say "skip (--no-system)"
    return
  fi

  local folder load
  folder="$(defaults read "$ITERM_DOMAIN" PrefsCustomFolder 2>/dev/null || true)"
  load="$(defaults read "$ITERM_DOMAIN" LoadPrefsFromCustomFolder 2>/dev/null || true)"
  if [ "$folder" = "$ITERM_FOLDER" ] && [ "$load" = "1" ]; then
    say "ok   iTerm2 loads its settings from $ITERM_FOLDER"
    return
  fi

  if pgrep -xq iTerm2; then
    say "WARNING: iTerm2 is running. Quit and reopen it to load the new settings."
  fi
  run defaults write "$ITERM_DOMAIN" PrefsCustomFolder -string "$ITERM_FOLDER"
  run defaults write "$ITERM_DOMAIN" LoadPrefsFromCustomFolder -bool true
}

# --- Neovim ----------------------------------------------------------------
# Installs plugins, Mason packages, and treesitter parsers without opening
# the editor, so the first real launch has nothing left to download.
#
# Each run ends with +qa. Neovim runs +commands before VimEnter, so
# mason-tool-installer's install-on-start never begins in these runs. The
# config's own treesitter install does begin, during startup. The first run
# waits for it, so no later run quits in the middle of a parser build.
NVIM_LOG=""
LOCK_COPY=""

nvim_headless() {
  local label="$1"
  shift
  say "$label"
  if [ "$DRY_RUN" = 1 ]; then
    say "would: nvim --headless $* +qa"
    return
  fi
  printf '\n===== %s =====\n' "$label" >>"$NVIM_LOG"
  if ! nvim --headless "$@" +qa >>"$NVIM_LOG" 2>&1 </dev/null; then
    say "FAILED: $label (log: $NVIM_LOG)"
  fi
}

stage_nvim() {
  step "Neovim plugins, Mason packages, and parsers"
  if [ "$NO_NVIM" = 1 ]; then
    say "skip (--no-nvim)"
    return
  fi
  if ! command -v nvim >/dev/null 2>&1; then
    say "skip: nvim is not installed"
    return
  fi

  local parser_list="" missing="" p
  for p in $TS_PARSERS; do parser_list="$parser_list'$p',"; done

  if [ "$DRY_RUN" = 0 ]; then
    NVIM_LOG="$(mktemp "${TMPDIR:-/tmp}/dotfiles-nvim-log.XXXXXX")"
    LOCK_COPY="$(mktemp "${TMPDIR:-/tmp}/dotfiles-lazy-lock.XXXXXX")"
    cp "$NVIM_LOCK" "$LOCK_COPY"
    say "log: $NVIM_LOG"
  fi

  # Startup installs any missing plugin at its pinned commit, then this waits
  # for the parsers.
  nvim_headless "plugins and treesitter parsers (a few minutes on a new machine)" \
    "+lua require('nvim-treesitter').install({ $parser_list }):wait(300000)"

  # init.lua bootstraps lazy.nvim from its stable branch and lazy then records
  # that commit in lazy-lock.json. Put the pinned lockfile back and let
  # restore move lazy.nvim, and anything else that drifted, to the pins.
  if [ "$DRY_RUN" = 0 ]; then
    cmp -s "$LOCK_COPY" "$NVIM_LOCK" || cp "$LOCK_COPY" "$NVIM_LOCK"
    rm -f "$LOCK_COPY"
  fi
  nvim_headless "plugin versions from lazy-lock.json" "+Lazy! restore"

  # :MasonInstall reinstalls a package that is already present, so pass only
  # the missing ones. mason-lspconfig skips its own installs in headless mode.
  for p in $MASON_PACKAGES; do
    [ -d "$NVIM_DATA/mason/packages/$p" ] || missing="$missing $p"
  done
  if [ -n "$missing" ]; then
    nvim_headless "Mason packages:$missing" "+MasonInstall$missing"
  else
    say "ok   Mason packages already installed"
  fi

  # Picks up any tool the config lists that MASON_PACKAGES does not.
  nvim_headless "Mason tools listed in the config" "+MasonToolsInstallSync"
}

# --- health check ----------------------------------------------------------
# Reports what works and what is missing. Installs and links nothing.
CHECK_FAILED=0
CHECK_WARNED=0
ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; CHECK_FAILED=$((CHECK_FAILED + 1)); }
warn() { printf '  warn  %s\n' "$*"; CHECK_WARNED=$((CHECK_WARNED + 1)); }
skip() { printf '  skip  %s\n' "$*"; }

check_commands() {
  local c version
  for c in zsh git nvim tmux fzf rg fd tree-sitter cmake cc node python3 git-lfs; do
    if ! command -v "$c" >/dev/null 2>&1; then
      bad "$c is not on PATH"
      continue
    fi
    # The whole output is captured, then cut to its first line here. Piping
    # into head could end the command early and read as a failure.
    case "$c" in
      tmux) version="$(tmux -V 2>&1)" || version="" ;;
      *)    version="$("$c" --version 2>&1)" || version="" ;;
    esac
    version="${version%%$'\n'*}"
    if [ -n "$version" ]; then
      ok "$c: $version"
    else
      bad "$c is on PATH but does not run ($(command -v "$c"))"
    fi
  done

  # The config uses vim.lsp.config, which arrived in Neovim 0.11.
  version="$(nvim_version)"
  if [ -n "$version" ]; then
    if [ "${version%%.*}" -gt 0 ] || [ "${version#*.}" -ge 11 ]; then
      ok "Neovim $version is 0.11 or later"
    else
      bad "Neovim $version is older than 0.11, which the config needs"
    fi
  fi
}

check_links() {
  local entry src dst
  for entry in "${LINKS[@]}"; do
    src="$DOTFILES/${entry%%:*}"
    dst="$HOME/${entry#*:}"
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
      ok "~/${entry#*:} -> ${entry%%:*}"
    elif [ -L "$dst" ]; then
      bad "~/${entry#*:} links to $(readlink "$dst"), not into this repo"
    elif [ -e "$dst" ]; then
      bad "~/${entry#*:} is a real file, not a link into this repo"
    else
      bad "~/${entry#*:} is missing"
    fi
  done
}

check_zsh() {
  local name out
  if [ -f "$ZSH_DIR/oh-my-zsh.sh" ]; then
    ok "oh-my-zsh at $ZSH_DIR"
  else
    bad "oh-my-zsh is missing from $ZSH_DIR"
  fi
  for name in zsh-autosuggestions zsh-syntax-highlighting; do
    if [ -f "$ZSH_CUSTOM/plugins/$name/$name.plugin.zsh" ]; then
      ok "zsh plugin $name"
    else
      bad "zsh plugin $name is missing from $ZSH_CUSTOM/plugins"
    fi
  done

  # A clean start prints nothing. oh-my-zsh reports a missing plugin or theme
  # on stdout, so both streams count.
  if out="$(zsh -ic exit 2>&1 </dev/null)" && [ -z "$out" ]; then
    ok "zsh starts with no output"
  else
    bad "zsh printed this at startup:"
    printf '%s\n' "$out" | sed 's/^/          /'
  fi
}

check_tmux() {
  command -v tmux >/dev/null 2>&1 || return 0
  # Loads the config into a throwaway server on its own socket, so a running
  # tmux is untouched. tmux exits 0 either way; errors arrive on stderr.
  local dir out
  dir="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-tmux.XXXXXX")"
  out="$(tmux -S "$dir/sock" -f /dev/null start-server \; source-file "$HOME/.tmux.conf" \; kill-server 2>&1 || true)"
  rm -rf "$dir"
  if [ -z "$out" ]; then
    ok "tmux loads ~/.tmux.conf with no errors"
  else
    bad "tmux reported errors in ~/.tmux.conf:"
    printf '%s\n' "$out" | sed 's/^/          /'
  fi
}

check_nvim() {
  if [ "$NO_NVIM" = 1 ]; then
    skip "Neovim plugins, Mason packages, parsers, and startup (--no-nvim)"
    return
  fi

  local name missing="" total=0 complete=1 out
  for name in $(locked_plugins); do
    total=$((total + 1))
    [ -d "$NVIM_DATA/lazy/$name" ] || missing="$missing $name"
  done
  if [ -z "$missing" ]; then
    ok "all $total plugins in lazy-lock.json are installed"
  else
    bad "Neovim plugins missing:$missing"
    complete=0
  fi

  missing=""
  total=0
  for name in $MASON_PACKAGES; do
    total=$((total + 1))
    [ -d "$NVIM_DATA/mason/packages/$name" ] || missing="$missing $name"
  done
  if [ -z "$missing" ]; then
    ok "all $total Mason packages are installed"
  else
    bad "Mason packages missing:$missing"
    complete=0
  fi

  missing=""
  total=0
  for name in $TS_PARSERS; do
    total=$((total + 1))
    [ -f "$NVIM_DATA/site/parser/$name.so" ] || missing="$missing $name"
  done
  if [ -z "$missing" ]; then
    ok "all $total treesitter parsers are installed"
  else
    bad "treesitter parsers missing:$missing"
    complete=0
  fi

  # Starting Neovim with something missing would begin installing it, and the
  # check must not change anything. -i NONE keeps it from writing shada.
  if ! command -v nvim >/dev/null 2>&1; then
    return
  elif [ "$complete" = 0 ]; then
    skip "Neovim startup, until the items above are installed"
  elif out="$(nvim --headless -i NONE +qa 2>&1 </dev/null)" && [ -z "$out" ]; then
    ok "Neovim starts with no errors"
  else
    bad "Neovim printed this at startup:"
    printf '%s\n' "$out" | sed 's/^/          /'
  fi
}

check_system() {
  if [ "$NO_SYSTEM" = 1 ]; then
    skip "Homebrew packages, font, and iTerm2 settings (--no-system)"
    return
  fi

  local brew_bin folder load
  brew_bin="$(find_brew)"
  if [ -z "$brew_bin" ]; then
    bad "Homebrew is not installed"
  elif HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" bundle check --no-upgrade --file "$DOTFILES/Brewfile" >/dev/null 2>&1; then
    ok "every Brewfile entry is installed"
  else
    bad "Brewfile entries are missing (brew bundle check --no-upgrade --verbose --file $DOTFILES/Brewfile)"
  fi

  if [ -f "$FONT_FILE" ]; then
    ok "JetBrainsMono Nerd Font is installed"
  else
    bad "JetBrainsMono Nerd Font is missing ($FONT_FILE)"
  fi

  folder="$(defaults read "$ITERM_DOMAIN" PrefsCustomFolder 2>/dev/null || true)"
  load="$(defaults read "$ITERM_DOMAIN" LoadPrefsFromCustomFolder 2>/dev/null || true)"
  if [ "$folder" = "$ITERM_FOLDER" ] && [ "$load" = "1" ]; then
    ok "iTerm2 loads its settings from $ITERM_FOLDER"
  else
    bad "iTerm2 is not set to load its settings from $ITERM_FOLDER"
  fi
}

check_git() {
  if [ -n "$(git config --global --includes --get user.email 2>/dev/null || true)" ]; then
    ok "git user.email is set"
  else
    warn "git user.email is not set - add it to ~/.gitconfig.local"
  fi

  if ! git -C "$DOTFILES" rev-parse --git-dir >/dev/null 2>&1; then
    warn "$DOTFILES is not a git checkout"
  elif [ -n "$(git -C "$DOTFILES" status --porcelain 2>/dev/null)" ]; then
    warn "$DOTFILES has uncommitted changes (git -C $DOTFILES status)"
  else
    ok "$DOTFILES has no uncommitted changes"
  fi
}

stage_check() {
  step "Health check"
  check_commands
  check_links
  check_zsh
  check_tmux
  check_nvim
  check_system
  check_git

  echo
  if [ "$CHECK_FAILED" = 0 ]; then
    say "Health check passed ($CHECK_WARNED warnings)."
    return 0
  fi
  say "Health check FAILED: $CHECK_FAILED problems, $CHECK_WARNED warnings."
  return 1
}

# --- main ------------------------------------------------------------------
if [ "$CHECK_ONLY" = 1 ]; then
  stage_check
  exit $?
fi

stage_system
stage_prereqs
stage_ohmyzsh
stage_links
stage_local
stage_iterm
stage_nvim

if [ "$DRY_RUN" = 1 ]; then
  step "Done"
  say "(dry run - nothing was changed, and the health check was skipped)"
  exit 0
fi

status=0
stage_check || status=$?

step "Done"
cat <<'EOF'
  Next:
    exec zsh                     reload the shell
    tmux source ~/.tmux.conf     if a tmux server is already running
    quit and reopen iTerm2       so it loads the settings from this repo

  Machine-specific config stays out of this repo:
    ~/.zshrc.pre.local   sourced at the top of .zshrc
    ~/.zshrc.local       sourced at the end of .zshrc
    ~/.gitconfig.local   git settings for this machine, such as user.email
EOF
exit "$status"
