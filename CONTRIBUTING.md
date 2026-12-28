# Contributing

Thanks for helping. Please open an issue before writing code, so the solution can be
agreed first. [MAINTENANCE.md](MAINTENANCE.md) explains what is in scope and how
changes get approved.

## Report a bug

Use the bug report form. Remove the names of your dev box, project, dev center and
company from anything you paste.

## Propose a solution

Comment on the issue with what you would change, what the user would notice, and any
drawback you see. A few sentences are enough. Wait for the maintainer's approval
before you start.

## Send a pull request

1. Fork the repo and create a branch.
2. Make the change, with a test for it.
3. Run the tests. They never contact Azure:

   ```powershell
   Import-Module Pester -MaximumVersion 3.99
   Invoke-Pester tests
   ```

4. Open the pull request and link the issue.

## Code rules

- The code must run on Windows PowerShell 5.1, with nothing extra to install.
- Keep `.ps1` files in plain ASCII. PowerShell 5.1 misreads other characters.
- Call the Azure CLI only through `Invoke-Az` and its helpers in `lib\Az.ps1`.
- Do not put parentheses or other shell characters in `az` arguments. `az` is a
  `.cmd` file, and they break the call.
- One-shot actions must never wait for input. Only the menu and `setup` may ask.
- Never commit `config.json`.
