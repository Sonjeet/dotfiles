#!/usr/bin/env bash
#
# Runs install.sh against a throwaway home directory and checks the result.
# The real home directory is never the target: every run uses --no-system and
# a clean environment whose HOME is a temp directory.
#
#   tests/sandbox.sh          links, backups, local files, git config, and
#                             the health check. Takes a few seconds.
#   tests/sandbox.sh --full   also the headless Neovim sync. Downloads several
#                             hundred MB into the temp directory and takes a
#                             few minutes.
#
# The temp directory is deleted on exit.
#
set -euo pipefail

FULL=0
for arg in "$@"; do
  case "$arg" in
    --full) FULL=1 ;;
    *) echo "usage: $(basename "$0") [--full]" >&2; exit 2 ;;
  esac
done

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="${TMPDIR:-/tmp}"
SANDBOX="$(mktemp -d "${TMP%/}/dotfiles-sandbox.XXXXXX")"
LOG="$SANDBOX.log"
LOCK="$REPO/nvim/.config/nvim/lazy-lock.json"
LOCK_BEFORE="$SANDBOX.lock"
FAILED=0

cleanup() { rm -rf "$SANDBOX" "$LOG" "$LOCK_BEFORE"; }
trap cleanup EXIT

pass() { printf '  ok    %s\n' "$*"; }
fail() { printf '  FAIL  %s\n' "$*"; FAILED=1; }
step() { printf '\n==> %s\n' "$*"; }

# install.sh reads ZSH, ZSH_CUSTOM, and XDG_DATA_HOME from the environment,
# and an interactive shell exports ZSH. env -i keeps those from pointing the
# run at the real oh-my-zsh or the real Neovim data.
#
# PATH entries under the real home are dropped too. Tools installed per user
# expect the real HOME and can fail under a different one, and a new Mac
# would not have them.
SANDBOX_PATH=""
OLD_IFS="$IFS"
IFS=":"
for dir in $PATH; do
  case "$dir" in
    "$HOME"/*) ;;
    *) SANDBOX_PATH="${SANDBOX_PATH:+$SANDBOX_PATH:}$dir" ;;
  esac
done
IFS="$OLD_IFS"

sandboxed() {
  env -i HOME="$SANDBOX" PATH="$SANDBOX_PATH" TERM="${TERM:-xterm-256color}" "$@"
}

# Quick mode leaves Neovim's plugins and packages out of the install and of
# the health check.
if [ "$FULL" = 1 ]; then
  install() { sandboxed "$REPO/install.sh" --no-system "$@"; }
else
  install() { sandboxed "$REPO/install.sh" --no-system --no-nvim "$@"; }
fi

# expect_ok <description> <command...>: the command must exit 0.
expect_ok() {
  local what="$1"
  shift
  if "$@" >"$LOG" 2>&1; then
    pass "$what"
  else
    fail "$what (exit $?)"
    sed 's/^/          /' "$LOG"
  fi
}

# expect_fail <description> <command...>: the command must exit nonzero.
expect_fail() {
  local what="$1"
  shift
  if "$@" >"$LOG" 2>&1; then
    fail "$what (exit 0)"
    sed 's/^/          /' "$LOG"
  else
    pass "$what"
  fi
}

# log_has <description> <fixed string>: the last command's output contains it.
log_has() {
  if grep -qF -- "$2" "$LOG"; then
    pass "$1"
  else
    fail "$1"
  fi
}

iterm_keys() {
  # defaults exits nonzero for a key that does not exist; the message it
  # prints is what gets compared.
  { defaults read com.googlecode.iterm2 PrefsCustomFolder 2>&1 || true; } | tail -n 1
  { defaults read com.googlecode.iterm2 LoadPrefsFromCustomFolder 2>&1 || true; } | tail -n 1
}

# <path under the sandbox home>:<path in the repo>
LINKS=(
  ".zshrc:zsh/.zshrc"
  ".zprofile:zsh/.zprofile"
  ".tmux.conf:tmux/.tmux.conf"
  ".config/nvim:nvim/.config/nvim"
  ".gitconfig:git/.gitconfig"
  ".clang-format:clang-format/.clang-format"
  ".config/mise/config.toml:mise/.config/mise/config.toml"
)

ITERM_BEFORE="$(iterm_keys)"
cp "$LOCK" "$LOCK_BEFORE"

# Files a new Mac could already have. install.sh must move them aside.
mkdir -p "$SANDBOX/.config/nvim"
echo "old zshrc" >"$SANDBOX/.zshrc"
echo "old init" >"$SANDBOX/.config/nvim/init.lua"

step "First run (sandbox home: $SANDBOX)"
expect_ok "install.sh exited 0" install
if [ "$(grep -cF 'skip (--no-system)' "$LOG")" = 2 ]; then
  pass "system and iTerm2 stages skipped"
else
  fail "system and iTerm2 stages were not both skipped"
fi
if [ "$(iterm_keys)" = "$ITERM_BEFORE" ]; then
  pass "iTerm2 defaults on this Mac are unchanged"
else
  fail "iTerm2 defaults on this Mac changed"
fi

step "Existing files were backed up"
for entry in ".zshrc:old zshrc" ".config/nvim/init.lua:old init"; do
  backup="$(find "$SANDBOX/.dotfiles-backup" -path "*/${entry%%:*}" -type f -print -quit 2>/dev/null)"
  if [ -n "$backup" ] && [ "$(cat "$backup")" = "${entry#*:}" ]; then
    pass "~/${entry%%:*} moved to ${backup#"$SANDBOX"/}"
  else
    fail "~/${entry%%:*} was not backed up"
  fi
done

step "Links"
for entry in "${LINKS[@]}"; do
  dst="$SANDBOX/${entry%%:*}"
  src="$REPO/${entry#*:}"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    pass "~/${entry%%:*} -> ${entry#*:}"
  else
    fail "~/${entry%%:*} is not a symlink to ${entry#*:}"
  fi
done
if [ -f "$SANDBOX/.config/nvim/lua/core/options.lua" ]; then
  pass "lua/core/options.lua resolves through the nvim link"
else
  fail "lua/core/options.lua does not resolve through the nvim link"
fi

step "Machine-local files and git config"
if [ -f "$SANDBOX/.zshrc.local" ]; then
  pass "~/.zshrc.local created"
else
  fail "~/.zshrc.local missing"
fi
if grep -q 'email = ' "$SANDBOX/.gitconfig.local" 2>/dev/null; then
  pass "~/.gitconfig.local created with the email template"
else
  fail "~/.gitconfig.local missing or has no email template"
fi
git_global() { sandboxed git config --global --includes --get "$1" 2>/dev/null || true; }
if [ "$(git_global user.name)" = "Sonjeet Paul" ]; then
  pass "git user.name comes from the tracked .gitconfig"
else
  fail "git user.name is '$(git_global user.name)'"
fi
if [ -n "$(git_global alias.dag)" ]; then
  pass "git alias dag is set"
else
  fail "git alias dag is not set"
fi
if [ -z "$(git_global user.email)" ]; then
  pass "git user.email is not set by the repo"
else
  fail "git user.email is '$(git_global user.email)'"
fi

step "Second run changes nothing"
expect_ok "install.sh exited 0" install
for entry in "${LINKS[@]}"; do
  log_has "reported ok: ~/${entry%%:*}" "ok   $SANDBOX/${entry%%:*}"
done
if grep -qE '^  (link|backup|creating|cloning) ' "$LOG"; then
  fail "second run linked, backed up, created, or cloned something:"
  grep -E '^  (link|backup|creating|cloning) ' "$LOG"
else
  pass "no new links, backups, files, or clones"
fi

if [ "$FULL" = 1 ]; then
  step "Neovim data"
  data="$SANDBOX/.local/share/nvim"
  missing=""
  for name in $(sed -n 's/^  "\([^"]*\)": {.*/\1/p' "$LOCK"); do
    [ -d "$data/lazy/$name" ] || missing="$missing $name"
  done
  if [ -z "$missing" ]; then
    pass "every plugin in lazy-lock.json has a directory"
  else
    fail "plugins missing:$missing"
  fi
  missing=""
  for name in clangd pyright ruff clang-format codelldb debugpy stylua; do
    [ -d "$data/mason/packages/$name" ] || missing="$missing $name"
  done
  if [ -z "$missing" ]; then
    pass "7 Mason packages installed"
  else
    fail "Mason packages missing:$missing"
  fi
  missing=""
  for name in c cpp cmake python lua vim vimdoc query markdown markdown_inline json yaml toml bash; do
    [ -f "$data/site/parser/$name.so" ] || missing="$missing $name"
  done
  if [ -z "$missing" ]; then
    pass "14 treesitter parsers installed"
  else
    fail "parsers missing:$missing"
  fi
  if cmp -s "$LOCK" "$LOCK_BEFORE"; then
    pass "lazy-lock.json in the repo is unchanged"
  else
    fail "lazy-lock.json in the repo changed:"
    diff "$LOCK_BEFORE" "$LOCK" || true
    cp "$LOCK_BEFORE" "$LOCK"
  fi

  step "Opening a C++ file"
  mkdir -p "$SANDBOX/demo"
  printf 'int main() { return 0; }\n' >"$SANDBOX/demo/main.cpp"
  cat >"$SANDBOX/demo/check.lua" <<'EOF'
local buf = vim.api.nvim_get_current_buf()
local attached = vim.wait(30000, function()
  return #vim.lsp.get_clients({ bufnr = buf, name = "clangd" }) > 0
end, 100)
local highlighted = vim.treesitter.highlighter.active[buf] ~= nil
io.stdout:write(("clangd=%s highlight=%s\n"):format(tostring(attached), tostring(highlighted)))
EOF
  (cd "$SANDBOX/demo" && sandboxed nvim --headless -i NONE main.cpp "+luafile check.lua" +qa) >"$LOG" 2>&1 || true
  log_has "clangd attaches" "clangd=true"
  log_has "treesitter highlighting is active" "highlight=true"
  if [ "$(grep -cv '^clangd=' "$LOG")" = 0 ]; then
    pass "no install activity or errors on open"
  else
    fail "unexpected output on open:"
    grep -v '^clangd=' "$LOG" | sed 's/^/          /'
  fi
fi

step "Health check"
expect_ok "--check passes after the install" install --check
log_has "system checks skipped" "skip  Homebrew packages, font, and iTerm2 settings (--no-system)"

step "Health check reports breakage"
rm "$SANDBOX/.tmux.conf"
[ "$FULL" = 1 ] && rm -rf "$SANDBOX/.local/share/nvim/mason/packages/stylua"
expect_fail "--check fails after breaking the install" install --check
log_has "names the missing link" "FAIL  ~/.tmux.conf is missing"
if [ "$FULL" = 1 ]; then
  log_has "names the missing Mason package" "FAIL  Mason packages missing: stylua"
fi

echo
if [ "$FAILED" = 0 ]; then
  echo "All sandbox checks passed."
else
  echo "Some sandbox checks FAILED."
fi
exit "$FAILED"
