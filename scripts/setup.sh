#!/usr/bin/env bash
#
# setup.sh - One-shot Node.js project bootstrap
#
# Detects your Node version manager (nvm, fnm, n, asdf, volta, Homebrew),
# installs the required Node version from .nvmrc / .node-version / package.json,
# runs npm install, and starts the dev server.
#
# Usage:
#   bash scripts/setup.sh            full setup + dev server
#   bash scripts/setup.sh --no-dev   setup without starting dev server
#   bash scripts/setup.sh --check    check Node version only
#
# Works in any Node project that has .nvmrc, .node-version, or
# package.json engines.node configured.
#
# Remote usage (when hosted on GitHub):
#   curl -fsSL https://raw.githubusercontent.com/<owner>/<repo>/main/scripts/setup.sh | bash

set -euo pipefail

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()    { printf "${BLUE}[info]${NC}  %s\n" "$1"; }
success() { printf "${GREEN}[ok]${NC}    %s\n" "$1"; }
warn()    { printf "${YELLOW}[warn]${NC}  %s\n" "$1"; }
fail()    { printf "${RED}[error]${NC} %s\n" "$1" >&2; exit 1; }

# --- Parse args ---
RUN_DEV=true
CHECK_ONLY=false
for arg in "$@"; do
  case $arg in
    --no-dev)  RUN_DEV=false ;;
    --check)   CHECK_ONLY=true; RUN_DEV=false ;;
    -h|--help)
      head -25 "$0" | tail -23
      exit 0 ;;
    *) fail "Unknown option: $arg" ;;
  esac
done

# --- Read required Node version from project config ---
get_required_version() {
  if [[ -f ".nvmrc" ]]; then
    tr -d '[:space:]' < .nvmrc
    return
  fi
  if [[ -f ".node-version" ]]; then
    tr -d '[:space:]' < .node-version
    return
  fi
  if [[ -f "package.json" ]]; then
    grep -oE '"node"\s*:\s*"[^"]*"' package.json 2>/dev/null | grep -oE '[0-9]+' | head -1
    return
  fi
  echo ""
}

# --- Compare major versions ---
version_gte() {
  local current="$1"
  local required="$2"
  local cur_major req_major
  cur_major=$(echo "$current" | sed 's/^v//' | cut -d. -f1)
  req_major=$(echo "$required" | sed 's/^v//' | cut -d. -f1)
  [[ "${cur_major:-0}" -ge "${req_major:-0}" ]]
}

# --- Detect which Node version manager the user has ---
detect_manager() {
  # nvm is a shell function, not a binary - check for its install location
  local nvm_dir="${NVM_DIR:-$HOME/.nvm}"
  if [[ -s "$nvm_dir/nvm.sh" ]]; then
    echo "nvm"
    return
  fi

  # fnm, n, asdf, volta are real binaries
  for cmd in fnm n asdf volta; do
    if command -v "$cmd" >/dev/null 2>&1; then
      echo "$cmd"
      return
    fi
  done

  # Homebrew (macOS or Linuxbrew)
  if command -v brew >/dev/null 2>&1; then
    echo "homebrew"
    return
  fi

  echo "none"
}

# --- Install or update Node via the detected manager ---
install_node() {
  local manager="$1"
  local version="$2"

  case "$manager" in
    nvm)
      info "Using nvm to install Node v${version}..."
      . "${NVM_DIR:-$HOME/.nvm}/nvm.sh"
      nvm install "$version"
      nvm use "$version"
      ;;

    fnm)
      info "Using fnm to install Node v${version}..."
      fnm install "$version"
      fnm use "$version"
      ;;

    n)
      info "Using n to install Node v${version}..."
      if ! n "$version" 2>/dev/null; then
        warn "n needs elevated permissions, retrying with sudo..."
        sudo n "$version"
      fi
      ;;

    asdf)
      info "Using asdf to install Node v${version}..."
      asdf install nodejs "$version"
      asdf local nodejs "$version"
      ;;

    volta)
      info "Using volta to install Node v${version}..."
      volta install "node@${version}"
      ;;

    homebrew)
      info "Using Homebrew to install/update Node..."
      if brew list --versions node >/dev/null 2>&1; then
        brew upgrade node || true
      else
        brew install node
      fi
      ;;

    none)
      warn "No Node version manager detected."
      info "Installing nvm automatically..."
      if ! command -v curl >/dev/null 2>&1; then
        fail "curl is required to install nvm. Please install curl first."
      fi
      curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
      export NVM_DIR="$HOME/.nvm"
      . "$NVM_DIR/nvm.sh"
      nvm install "$version"
      nvm use "$version"
      ;;
  esac
}

# --- Main ---
main() {
  echo ""
  info "Scanning project requirements..."

  REQUIRED=$(get_required_version)
  if [[ -z "$REQUIRED" ]]; then
    fail "Cannot determine required Node version. Add .nvmrc, .node-version, or engines.node in package.json."
  fi
  info "Project requires Node v${REQUIRED}+"

  # Check current Node
  CURRENT="not installed"
  if command -v node >/dev/null 2>&1; then
    CURRENT=$(node -v)
  fi
  info "Current Node: ${CURRENT}"

  if version_gte "$CURRENT" "$REQUIRED"; then
    success "Node version is sufficient"
  else
    if [[ "$CHECK_ONLY" = true ]]; then
      fail "Node v${REQUIRED}+ required, found ${CURRENT}. Run without --check to install automatically."
    fi
    warn "Node needs to be updated"

    MANAGER=$(detect_manager)
    info "Detected manager: ${MANAGER}"

    install_node "$MANAGER" "$REQUIRED"

    # Re-check
    CURRENT=$(node -v)
    if version_gte "$CURRENT" "$REQUIRED"; then
      success "Node updated to ${CURRENT}"
    else
      fail "Update failed. Node is still ${CURRENT}. Please install v${REQUIRED}+ manually."
    fi
  fi

  if [[ "$CHECK_ONLY" = true ]]; then
    echo ""
    success "All checks passed."
    exit 0
  fi

  # npm install
  if [[ -f "package.json" ]]; then
    echo ""
    info "Installing dependencies..."
    npm install --ignore-scripts
    success "Dependencies installed"
  fi

  # Start dev server
  if [[ "$RUN_DEV" = true ]] && [[ -f "package.json" ]]; then
    echo ""
    info "Starting development server..."
    info "Press Ctrl+C to stop."
    echo ""
    npm run dev
  else
    echo ""
    success "Setup complete. Run 'npm run dev' to start."
  fi
}

main "$@"
