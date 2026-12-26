#!/usr/bin/env bash
set -euo pipefail

sudo xbps-install -Sy git curl make

if ! command -v mise >/dev/null 2>&1; then
    curl -fsSL https://mise.run | sh
fi

export PATH="$HOME/.local/bin:$PATH"

if [[ ! -d "$HOME/dotfiles/.git" ]]; then
    git clone https://github.com/thara/dotfiles.git "$HOME/dotfiles"
fi

cd "$HOME/dotfiles"

mise trust
make bootstrap
mise dot status
