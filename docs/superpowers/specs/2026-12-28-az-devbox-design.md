# az-devbox: design

## Intent

A small Windows tool to resume, connect to and hibernate a Microsoft Dev Box.
It replaces a personal script that has proven itself in daily use. The new
version must be shareable: a coworker downloads the repo folder, double-clicks
`devbox.cmd`, and is guided through everything that is missing.

## Goals

- Keep the existing menu and one-shot actions.
- No code edits needed to use it on another machine or with another box.
- Detect missing prerequisites, offer to fix them, then check again.
- Fix the known defects of the original script (see Behaviour fixes).

## Non-goals

- Managing several boxes at once, scheduling, or a GUI.
- An installer or PowerShell Gallery package.
- Changing the original `devbox-resume` folder.
- Creating or pushing to a GitHub remote.

## Anti-goals

- A real box name, project, tenant or account ending up in the repo.
- A one-shot action hanging on a prompt.
- A failure that hides the Azure CLI's own error message.

## Constraints

- Windows PowerShell 5.1, which every coworker already has. No other runtime.
- `.ps1` files are ASCII only: 5.1 misreads UTF-8 files without a BOM.
- `az` is a `.cmd` file. Arguments containing parentheses break it, so queries
  must avoid them and filtering happens in PowerShell.

## Approaches

- **A. One script file.** Easy to send around, but setup, config, Azure calls
  and menu share one file that is hard to test.
- **B. Entry script plus `lib\` files. Chosen.** Each part can be tested without
  touching a real VM. The whole folder is needed, which suits sharing by repo.
- **C. Installable PowerShell module.** Dropped: more install steps for
  coworkers, little gain.

## Layout

    devbox.cmd            double-click wrapper; passes arguments and exit code
    devbox.ps1            entry: parse action, load lib, run action or menu
    lib\Az.ps1            the only place that runs `az`
    lib\Config.ps1        read, validate and write config.json
    lib\Setup.ps1         prerequisite checks and first-run setup
    lib\DevBox.ps1        status, resume, connect, hibernate, go
    lib\Menu.ps1          mascot and interactive menu
    assets\mascot.txt     ASCII art (UTF-8)
    config.example.json   placeholder values
    tests\                Pester tests
    README.md             coworker setup, usage, troubleshooting
    .gitattributes        CRLF for .cmd and .ps1

## Config

`config.json` sits beside `devbox.ps1` and is git-ignored.

| Key | Required | Default |
|---|---|---|
| `devBoxName` | yes | |
| `devCenter` | yes | |
| `project` | yes | |
| `userId` | no | `me` |
| `pollSeconds` | no | 10 |
| `pollTimeoutSeconds` | no | 300 |
| `showMascot` | no | true |

A missing file or missing required value starts setup in the menu. Invalid JSON
is reported with the file path and never overwritten without asking.

## Setup

Checks run in this order. In the menu each failure explains itself, asks to fix
it, and checks again. Declining exits with manual instructions.

1. **Azure CLI.** Offer `winget install --exact --id Microsoft.AzureCLI`, then
   reload PATH from the registry. Without winget, show the download link and
   wait for Enter before checking again.
2. **`devcenter` extension.** Offer `az extension add --name devcenter`.
3. **Login.** Check `az account show`. Offer `az login --allow-no-subscriptions`,
   because a coworker may have Dev Box access but no visible subscription.
4. **Config.** If missing, run discovery.

Discovery lists `Microsoft.DevCenter/projects`, reads each project's dev center,
and lists the user's boxes in it. It looks in the default subscription first and
in the others only if that finds nothing. The user picks a box or enters M to
type the dev center, project and box name. If discovery finds nothing, it goes
straight to typing. Typed values are verified with a status call before saving;
if that fails, the error is shown and the user can retry or save anyway.

## Actions

`devbox.cmd [status | resume | connect | hibernate | go | setup]`

- `go` is resume, then connect.
- `setup` is new, always interactive, and reruns discovery.
- The other one-shot actions never prompt. A failed check prints the fix and
  exits 1. One-shot `hibernate` needs no confirmation, as today.
- The menu keeps keys 1 to 4, R and Q, and adds S for setup. Menu hibernate
  still asks for confirmation.
- To keep one-shot runs quick, they skip the extension and login checks and
  rely on the error from the real call.

## Behaviour fixes

- Polling tolerates two consecutive failed status reads and gives up on the
  third. A successful read resets the count.
- The timeout uses real elapsed time, including time spent inside `az`.
- `status` exits 1 when the status is unavailable.

## Errors

`Invoke-Az` returns success, output and error text. If the error text indicates
a login problem, such as an `AADSTS` code or a request to run `az login`, the
menu offers login and retries once; one-shot runs print the instruction. Other
errors are shown as Azure CLI wrote them.

## Mascot

Read explicitly as UTF-8, with console output set to UTF-8. The art uses Braille
characters that some older console fonts lack, so `showMascot: false` hides it.

## Testing

Pester 3.4, which ships with Windows. Tests replace `Invoke-Az` and cover config
validation, discovery, login retry, polling, timeout and exit codes. Final check
on the real box is read-only (`status` and discovery). Resume and hibernate are
run for real only with the owner's go-ahead.

## Left to the builder

Exact wording, colours, function names, and test organisation.
