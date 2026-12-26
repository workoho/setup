# From an empty Windows 11 machine to chezmoi: installs PowerShell 7, git, gh and
# chezmoi where they are missing, signs in to GitHub and fetches your dotfiles.
#
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/workoho/setup/main/powershell/setup-dotfiles.ps1)))
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/workoho/setup/main/powershell/setup-dotfiles.ps1))) -Repo <owner>/<repository> -Template <owner>/<repository>
#
# Without a repository it takes <your GitHub name>/dotfiles. With a template it
# offers to create that repository if it does not exist. Asks before it creates a
# repository or applies your dotfiles. Running it again goes on where it stopped.
# No secrets in here: this file is public. ASCII only, and it has to run in the
# Windows PowerShell 5.1 that a new machine has.
param([string]$Repo, [string]$Template)

function Install-MyDotfiles {
    param([string]$Repo, [string]$Template)
    $ErrorActionPreference = 'Stop'
    function Assert-Ok([string]$What) { if ($LASTEXITCODE -ne 0) { throw "$What failed." } }
    # cmd, because 5.1 turns what a program writes to stderr into an error.
    function Test-Gh([string]$Arguments) { cmd /c "gh $Arguments >nul 2>&1"; $LASTEXITCODE -eq 0 }
    function Test-Yes([string]$Question) { (Read-Host "$Question [y/N]") -match '^y' }

    if ($Repo -and $Repo -notmatch '^[\w.-]+/[\w.-]+$') { throw "Not <owner>/<repository>: $Repo" }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget is missing. Install "App Installer" from the Microsoft Store first.'
    }
    $packages = [ordered]@{
        pwsh    = 'Microsoft.PowerShell'
        git     = 'Git.Git'
        gh      = 'GitHub.cli'
        chezmoi = 'twpayne.chezmoi'
    }
    foreach ($tool in $packages.Keys) {
        if (Get-Command $tool -ErrorAction SilentlyContinue) { continue }
        Write-Host "`n==> Installing $tool"
        winget install --id $packages[$tool] --exact --source winget --accept-source-agreements --accept-package-agreements
        # This window still has the PATH from before the installation.
        foreach ($scope in 'Machine', 'User') { $env:Path += ';' + [Environment]::GetEnvironmentVariable('Path', $scope) }
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool is still missing." }
    }

    if (-not (Test-Gh 'auth status --hostname github.com')) {
        Write-Host "`n==> Sign in to GitHub in the browser"
        gh auth login --hostname github.com --git-protocol https --web
        Assert-Ok 'The sign-in'
    }

    # Only for this window. The empty value drops the helpers of the system, which
    # may know another account. Not GIT_CONFIG_COUNT, because PowerShell cannot
    # set a variable to an empty value.
    $env:GIT_CONFIG_PARAMETERS = "'credential.https://github.com.helper=' 'credential.https://github.com.helper=!gh auth git-credential'"
    try {
        $tree = chezmoi execute-template '{{ .chezmoi.workingTree }}'
        Assert-Ok 'chezmoi'
        if (Test-Path (Join-Path $tree '.git')) {
            Write-Host "`n==> Going on with the repository in $tree"
            # A broken-off clone can lack a submodule. One that is there stays as it is.
            foreach ($line in @(git -C $tree submodule status) -like '-*') {
                git -C $tree submodule update --init --recursive -- ($line -split ' ')[1]
                Assert-Ok 'Fetching a submodule'
            }
            # Only where the questions were never answered: init writes the file anew.
            $config = chezmoi execute-template '{{ .chezmoi.configFile }}'
            if (-not (Test-Path $config)) { chezmoi init; Assert-Ok 'chezmoi init' }
        } else {
            if (-not $Repo) { $Repo = "$(gh api user --jq .login)/dotfiles"; Assert-Ok 'Asking GitHub for your name' }
            if (-not (Test-Gh "repo view $Repo")) {
                if (-not $Template) { throw "$Repo does not exist, or you cannot see it." }
                if (-not (Test-Yes "Create the private repository $Repo from ${Template}?")) { throw 'No repository was created.' }
                gh repo create $Repo --private --template $Template
                Assert-Ok 'Creating the repository'
            }
            # GitHub copies a template's files after it has answered.
            foreach ($i in 1..10) {
                $ready = Test-Gh "api repos/$Repo/commits"
                if ($ready) { break }
                Start-Sleep -Seconds 2
            }
            if (-not $ready) { throw "$Repo is still empty. Run this again in a minute." }
            Write-Host "`n==> Fetching $Repo"
            chezmoi init "https://github.com/$Repo.git"
            Assert-Ok 'chezmoi init'
        }

        Write-Host "`n==> These files would change (A new, M replaced, D deleted, R script to run):"
        chezmoi status
        Assert-Ok 'chezmoi status'
        if (Test-Yes 'Apply now? To read the details first, say no and run: chezmoi diff') {
            chezmoi apply
            Assert-Ok 'chezmoi apply'
            Write-Host "`n==> Done. Open a new PowerShell 7 window."
        } else {
            Write-Host "`n==> Not applied yet. Next: chezmoi diff, then chezmoi apply"
        }
    } finally {
        Remove-Item Env:GIT_CONFIG_PARAMETERS
    }
}
Install-MyDotfiles -Repo $Repo -Template $Template
