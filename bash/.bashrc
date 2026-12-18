# Cross-platform bash config (macOS + Linux/WSL2)

# OS detection + Homebrew shellenv
case "$OSTYPE" in
  darwin*) BREW_PREFIX="/opt/homebrew";              SETUP_OS="macos" ;;
  linux*)  BREW_PREFIX="/home/linuxbrew/.linuxbrew"; SETUP_OS="linux" ;;
esac
[[ -x "$BREW_PREFIX/bin/brew" ]] && eval "$($BREW_PREFIX/bin/brew shellenv)"

path_remove() {
  local dir="$1"
  [[ -n "$dir" ]] || return 0
  PATH=":$PATH:"
  PATH="${PATH//:$dir:/:}"
  PATH="${PATH#:}"
  PATH="${PATH%:}"
}

path_prepend() {
  local dir="$1"
  [[ -d "$dir" ]] || return 0
  path_remove "$dir"
  PATH="$dir${PATH:+:$PATH}"
}

path_append() {
  local dir="$1"
  [[ -d "$dir" ]] || return 0
  path_remove "$dir"
  PATH="${PATH:+$PATH:}$dir"
}

# true color
export TERM="xterm-256color"

# Keep PATH order explicit and synced with fish/zsh:
# mise shims -> Homebrew -> user bins -> tool installs/system -> app-bundled tools.
path_prepend "$HOME/.antigravity/antigravity/bin"
path_prepend "$HOME/.local/bin"
path_prepend "$BREW_PREFIX/sbin"
path_prepend "$BREW_PREFIX/bin"
path_prepend "$HOME/.local/share/mise/shims"
if [[ "$SETUP_OS" == "macos" ]]; then
  export SCRCPY_SERVER_PATH=/Applications/极空间.app/Contents/Resources/app.asar.unpacked/bin/platform-tools/scrcpy-server
  path_append "/Applications/极空间.app/Contents/Resources/app.asar.unpacked/bin/platform-tools"
fi

# OrbStack CLI integration (macOS only; skip if not installed)
if [[ "$SETUP_OS" == "macos" ]] && [[ -f ~/.orbstack/shell/init.bash ]]; then
  source ~/.orbstack/shell/init.bash
fi

export PATH
unset -f path_remove path_prepend path_append

# macOS remote SSH sessions: Keychain agent socket isn't forwarded to SSH sessions
if [[ "$SETUP_OS" == "macos" ]] && [[ -n "$SSH_CONNECTION" ]]; then
  export SSH_AUTH_SOCK="$HOME/.ssh/ssh-agent.sock"
  /usr/bin/ssh-add -l >/dev/null 2>&1
  if [[ $? -eq 2 ]]; then
    rm -f "$SSH_AUTH_SOCK"
    /usr/bin/ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null 2>&1
  fi
  _fp=$(ssh-keygen -l -E sha256 -f ~/.ssh/id_ed25519.pub 2>/dev/null | awk '{print $2}')
  if [[ -n "$_fp" ]] && ! /usr/bin/ssh-add -l 2>/dev/null | grep -qF "$_fp"; then
    /usr/bin/ssh-add --apple-load-keychain ~/.ssh/id_ed25519 >/dev/null 2>&1
  fi
  unset _fp
fi

# Interactive-only
case $- in
  *i*)
    export GPG_TTY=$(tty)

    # SSH Agent Management (Linux only — macOS remote SSH sessions handled above)
    # Linux/WSL2 uses keychain to persist across sessions.
    if [[ "$SETUP_OS" == "linux" ]] && command -v keychain >/dev/null 2>&1; then
      keychain --quiet ~/.ssh/id_ed25519
      kc_file="$HOME/.keychain/$(hostname -s)-bash"
      [[ -f "$kc_file" ]] && source "$kc_file"
    fi

    if [[ "$SETUP_OS" == "linux" ]] && command -v gnome-keyring-daemon >/dev/null 2>&1; then
      if [[ -z "$GNOME_KEYRING_CONTROL" ]]; then
        gnome-keyring-daemon --start --components=secrets --daemonize >/dev/null 2>&1
      fi
    fi

    # mise (interactive only; non-interactive shells use shims on PATH above.
    # Keeping activation inside *i* prevents infinite recursion on Debian where
    # SSH_SOURCE_BASHRC sources .bashrc for `bash --noprofile -c` spawned by
    # mise's `[env] _.source`.)
    command -v mise >/dev/null 2>&1 && eval "$(mise activate bash)"

    # zoxide
    command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"

    # starship
    command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"

    # generic env
    export EZA_ICONS_AUTO=1

    # generic aliases (cross-platform)
    alias ls="eza"
    alias ll="eza -lh"
    alias lc="eza --tree --level=1 --sort=size"
    alias nls="npm list --dep=0"
    alias gsb="git status -sb"
    alias gm="git merge --no-ff"
    alias tree="tree -N"
    alias mv_comit='find . -name "*.zip" -print0 | xargs -0 -I {} mv {} .'

    # macOS-only aliases / sources
    if [[ "$SETUP_OS" == "macos" ]]; then
      alias tmm="/Applications/tinyMediaManager.app/Contents/MacOS/tinyMediaManager"
      alias chrome="/Applications/Google\ Chrome.app/Contents/MacOS/Google\ Chrome"
      alias gitbk_serve="gitbook --lrport 9999 --port 31231 serve"
      alias rm="trash"
      alias localip="ifconfig en0 | grep 'net ' | awk '{print \$2}'"

      if [ -f "$HOME/.openclaw/completions/openclaw.bash" ]; then
        source "$HOME/.openclaw/completions/openclaw.bash"
      fi
    fi
    ;;
esac


# Force Go programs (agy) to use the glibc DNS resolver. The pure-Go resolver
# waits on the unreachable IPv6 nameservers in /etc/resolv.conf (RA-advertised
# Google DNS, UDP/53 blackholed), making every lookup take 10-20s and blowing
# agy's 10s keyringAuth deadline -> login prompt on every start.
# This is specific to raspberrypi4's network (RA-advertised IPv6 DNS blackholed
# on UDP/53) -- gated by hostname so it doesn't leak to other machines.
if [[ "$(hostname -s)" == "raspberrypi4" ]]; then
  export GODEBUG="netdns=cgo"
fi
