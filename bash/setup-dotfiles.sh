#!/usr/bin/env bash
# From an empty Mac or Linux machine to chezmoi: installs Homebrew, git, gh and
# chezmoi where they are missing, signs in to GitHub and fetches your dotfiles.
#
#   curl -fsSL https://raw.githubusercontent.com/workoho/setup/main/bash/setup-dotfiles.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/workoho/setup/main/bash/setup-dotfiles.sh | bash -s -- <owner>/<repository> [<template owner>/<repository>]
#
# Without a repository it takes <your GitHub name>/dotfiles. With a template it
# offers to create that repository if it does not exist. Asks before it installs
# Homebrew, creates a repository or applies your dotfiles. Running it again goes
# on where it stopped. No secrets in here: this file is public.
set -euo pipefail

say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n%s\n' "$*" >&2; exit 1; }
yes() { local answer; read -r -p "$1 [y/N] " answer; [[ $answer == [yY]* ]]; }

find_brew() {
    local dir
    for dir in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
        [ -x "$dir/bin/brew" ] || continue
        eval "$("$dir/bin/brew" shellenv)"
        return 0
    done
    return 1
}

# Everything is in a function, so a download that breaks off runs nothing.
main() {
    local repo=${1-} template=${2-} installer tool tree config module new_brew= ready= missing=()
    # Piped into bash, stdin is this script. The questions need the keyboard.
    [ -t 0 ] || exec < /dev/tty || die "Run this in a terminal."
    [ "$(id -u)" -ne 0 ] || die "Run this as yourself, not as root."
    case "$(uname -s)" in
        Darwin) ;;
        Linux) for tool in curl git; do
                   command -v "$tool" > /dev/null || die "Install $tool with your package manager first."
               done ;;
        *) die "macOS and Linux only. On Windows use powershell/setup-dotfiles.ps1." ;;
    esac

    [[ -z $repo || $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || die "Not <owner>/<repository>: $repo"

    command -v brew > /dev/null || new_brew=1
    if [ -n "$new_brew" ] && ! find_brew; then
        say "Homebrew is missing. Its own installer asks for your password."
        yes "Install Homebrew from github.com/Homebrew/install?" || die "Nothing was installed."
        installer=$(mktemp)
        curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"
        /bin/bash "$installer"
        rm -f "$installer"
        find_brew || die "Homebrew is still missing."
    fi
    for tool in git gh chezmoi; do command -v "$tool" > /dev/null || missing+=("$tool"); done
    if [ "${#missing[@]}" -gt 0 ]; then
        say "Installing ${missing[*]}"
        brew install "${missing[@]}"
    fi

    if ! gh auth status --hostname github.com > /dev/null 2>&1; then
        say "Sign in to GitHub in the browser"
        gh auth login --hostname github.com --git-protocol https --web
    fi
    # Only for this script. The empty value drops the helpers of the system, which
    # may know another account.
    export GIT_CONFIG_COUNT=2 GIT_CONFIG_VALUE_0='' GIT_CONFIG_VALUE_1='!gh auth git-credential'
    export GIT_CONFIG_KEY_0=credential.https://github.com.helper GIT_CONFIG_KEY_1=credential.https://github.com.helper

    tree=$(chezmoi execute-template '{{ .chezmoi.workingTree }}')
    if [ -e "$tree/.git" ]; then
        say "Going on with the repository in $tree"
        # A broken-off clone can lack a submodule. One that is there stays as it is.
        for module in $(git -C "$tree" submodule status | sed -n 's/^-[^ ]* \([^ ]*\).*/\1/p'); do
            git -C "$tree" submodule update --init --recursive -- "$module"
        done
        # Only where the questions were never answered: init writes the file anew.
        config=$(chezmoi execute-template '{{ .chezmoi.configFile }}')
        [ -e "$config" ] || chezmoi init
    else
        [ -n "$repo" ] || repo="$(gh api user --jq .login)/dotfiles"
        if ! gh repo view "$repo" > /dev/null 2>&1; then
            [ -n "$template" ] || die "$repo does not exist, or you cannot see it."
            yes "Create the private repository $repo from $template?" || die "No repository was created."
            gh repo create "$repo" --private --template "$template"
        fi
        # GitHub copies a template's files after it has answered.
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            gh api "repos/$repo/commits" > /dev/null 2>&1 && ready=1 && break
            sleep 2
        done
        [ -n "$ready" ] || die "$repo is still empty. Run this again in a minute."
        say "Fetching $repo"
        chezmoi init "https://github.com/$repo.git"
    fi

    say "These files would change (A new, M replaced, D deleted, R script to run):"
    chezmoi status
    if yes "Apply now? To read the details first, say no and run: chezmoi diff"; then
        chezmoi apply
        say "Done. Open a new terminal."
    else
        say "Not applied yet. Next: chezmoi diff, then chezmoi apply"
        [ -z "$new_brew" ] || printf 'In this terminal, run this line first:\n  eval "$(%s shellenv)"\n' "$(command -v brew)"
    fi
    exit 0  # else bash goes on reading commands, now from the keyboard
}
main "$@"
