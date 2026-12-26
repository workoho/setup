# `setup-dotfiles.sh`

Takes a new Mac or Linux machine to managed dotfiles: installs Homebrew, git, the GitHub CLI and
[chezmoi](https://www.chezmoi.io/) where they are missing, signs in to GitHub and fetches your repository.

Part of [workoho/setup](../README.md) — see there for the general one-liner conventions and how to pin a
version.

## Requirements

macOS on Apple silicon, or Linux with `curl` and `git`. Homebrew no longer installs on Intel Macs, so one of
those has to have it already. Run it as yourself in a terminal, not as root; Homebrew's own installer
asks for your password. On macOS that installer also brings the Xcode Command Line Tools.

## Usage

**You already have a dotfiles repository** named `dotfiles` in your own account:

```bash
curl -fsSL https://raw.githubusercontent.com/workoho/setup/main/bash/setup-dotfiles.sh | bash
```

**Any other repository, or none yet.** The second name is a template: if the first repository does not
exist, the script offers to create it from there, private.

```bash
curl -fsSL https://raw.githubusercontent.com/workoho/setup/main/bash/setup-dotfiles.sh | bash -s -- <you>/dotfiles <owner>/<template>
```

## What it does

1. Installs Homebrew with its own installer, then git, gh and chezmoi with Homebrew.
2. Runs `gh auth login` in the browser if you are not signed in.
3. Runs `chezmoi init` for the repository, which asks that repository's own questions.
4. Lists the files that would change and asks before it applies them.

It also asks before it installs Homebrew or creates a repository. Running it again installs only what is missing
and goes on with the repository that is already there; it does not pull. For that there is `chezmoi update`.

The script holds no secrets and passes none on: the sign-in is stored by `gh`, and git gets it from there.
