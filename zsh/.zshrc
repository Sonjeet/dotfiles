# ---------------------------------------------------------------------------
# Machine-specific config, part 1 of 2
# ---------------------------------------------------------------------------
# Two files hold everything that applies to one machine only. Neither is in
# this repo:
#
#   ~/.zshrc.pre.local   sourced here, before oh-my-zsh. For tool blocks that
#                        ask to sit at the top of .zshrc.
#   ~/.zshrc.local       sourced at the end of this file. For work PATHs,
#                        per-host aliases, and tool init blocks.
#
# Installers that append to .zshrc (and there are many) should have their
# lines moved into one of those files so this file stays portable.
[ -f "$HOME/.zshrc.pre.local" ] && source "$HOME/.zshrc.pre.local"

# ---------------------------------------------------------------------------
# oh-my-zsh
# ---------------------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="robbyrussell"

# install.sh clones upstream zsh-autosuggestions and zsh-syntax-highlighting
# into $ZSH/custom/plugins/, where they take precedence over any copy
# oh-my-zsh bundles.
# They must stay last, and syntax-highlighting must come after
# autosuggestions, or highlighting will not attach to the buffer.
plugins=(
  copyfile
  web-search
  zsh-interactive-cd   # requires fzf
  sudo
  dirhistory
  jsontools
  zsh-autosuggestions
  zsh-syntax-highlighting
)

source "$ZSH/oh-my-zsh.sh"

# ---------------------------------------------------------------------------
# Machine-specific config, part 2 of 2
# ---------------------------------------------------------------------------
[ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"
