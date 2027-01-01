# Homebrew: put brew and everything it installs on PATH.
# Apple Silicon Macs install to /opt/homebrew, Intel Macs to /usr/local.
if [ -x /opt/homebrew/bin/brew ]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi
