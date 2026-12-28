# Security

## Report a vulnerability

Please do not open a public issue. On this repo's **Security** tab, choose **Report a
vulnerability** to send a private report. There is no promised response time, but
security reports come first. Only the latest release gets fixes.

## What the tool does with your data

- It never sees or stores your password or tokens. The Azure CLI handles the login.
- `config.json` stores the names of your dev box, project and dev center, on your
  computer only.
- It talks to Azure through the Azure CLI and sends nothing anywhere else.
- It installs the Azure CLI or its `devcenter` extension only after you agree.
- `devbox.cmd` uses `-ExecutionPolicy Bypass` so that the script can run. This applies
  to that one process and does not change your computer's settings.
