# `setup-dotfiles.ps1`

Takes a new Windows 11 machine to managed dotfiles: installs PowerShell 7, git, the GitHub CLI and
[chezmoi](https://www.chezmoi.io/) where they are missing, signs in to GitHub and fetches your repository.

Part of [workoho/setup](../README.md) — see there for the general one-liner conventions and how to pin a
version.

## Requirements

Windows 11 with winget. It runs in the Windows PowerShell 5.1 that a new machine has, unlike the other
scripts here, because installing PowerShell 7 is part of its job. Windows may ask for approval during an
installation.

## Usage

**You already have a dotfiles repository** named `dotfiles` in your own account:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/workoho/setup/main/powershell/setup-dotfiles.ps1)))
```

**Any other repository, or none yet.** The second name is a template: if the first repository does not
exist, the script offers to create it from there, private.

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/workoho/setup/main/powershell/setup-dotfiles.ps1))) -Repo <you>/dotfiles -Template <owner>/<template>
```

## What it does

1. Installs the four packages with winget.
2. Runs `gh auth login` in the browser if you are not signed in.
3. Runs `chezmoi init` for the repository, which asks that repository's own questions.
4. Lists the files that would change and asks before it applies them.

It also asks before it creates a repository. Running it again installs only what is missing
and goes on with the repository that is already there; it does not pull. For that there is `chezmoi update`.

The script holds no secrets and passes none on: the sign-in is stored by `gh`, and git gets it from there.
