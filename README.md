# az-devbox

Resume, connect to and hibernate your Microsoft Dev Box from a small Windows menu.

> **Beta.** This version has not been tried on many computers yet. Please
> [report problems](https://github.com/cdpazos27/az-devbox/issues).

## Get started

1. Download **Source code (zip)** from the [releases page](https://github.com/cdpazos27/az-devbox/releases)
   and extract the whole folder.
2. Double-click `devbox.cmd`.
3. Follow the prompts.

The first run checks for the Azure CLI, its `devcenter` extension and an Azure
login, and offers to fix whatever is missing. It then finds your dev boxes and
saves your choice in `config.json`. If it finds none, type the names shown at
<https://devbox.microsoft.com>.

You need Windows 10 or 11 and access to a dev box.

## Use it

Run `devbox.cmd` for the menu, or give it one action:

| Command | What it does |
|---|---|
| `devbox.cmd status` | Show the power state |
| `devbox.cmd resume` | Start the box and wait until it is running |
| `devbox.cmd connect` | Open the remote desktop session |
| `devbox.cmd go` | Resume, then connect |
| `devbox.cmd hibernate` | Hibernate the box, without asking for confirmation |
| `devbox.cmd setup` | Choose a different dev box |

Actions exit with 0 on success and 1 on failure. Apart from `setup`, they never
wait for input, so they are safe in shortcuts and scheduled tasks.

## Settings

`config.json` is personal and ignored by git. `config.example.json` shows every setting.

| Setting | Default | Meaning |
|---|---|---|
| `devBoxName`, `devCenter`, `project` | | Which dev box to use |
| `userId` | `me` | Leave as `me` for your own box |
| `pollSeconds` | 10 | Pause between status checks while waiting |
| `pollTimeoutSeconds` | 300 | When to stop waiting |
| `showMascot` | `true` | Set to `false` if the title and cat show up as empty squares |

## Troubleshooting

- **Azure CLI not found right after installing it:** open a new window and try again.
- **Setup finds no dev boxes:** your account may not see the subscription. Type the
  names instead. If that fails too, ask IT whether you have the Dev Box User role.
- **Wrong account or tenant:** run `az logout`, then `az login --tenant <tenant>`.
- **Windows warns about the downloaded file:** choose **More info > Run anyway**, or
  right-click the ZIP before extracting it and select **Properties > Unblock**.
- **The remote session does not open:** install the Windows App from the Microsoft
  Store, and allow it when Windows asks.

## Development

`devbox.ps1` is the entry point, and `lib\` holds one file per concern. Every Azure
CLI call goes through `lib\Az.ps1`. The tests use the Pester 3.4 that ships with
Windows and never contact Azure:

```powershell
Import-Module Pester -MaximumVersion 3.99
Invoke-Pester tests
```

## Contributing and support

This is a spare-time project with no planned features. [MAINTENANCE.md](MAINTENANCE.md)
explains what to expect, and [CONTRIBUTING.md](CONTRIBUTING.md) how to propose a change.
Report security problems as described in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)
