# Changelog

This file follows [Keep a Changelog](https://keepachangelog.com), and versions follow
[Semantic Versioning](https://semver.org).

## [0.1.0-beta.1] - 2026-12-28

First beta.

### Added

- Menu and one-shot actions to resume, connect to and hibernate a dev box.
- Guided setup that checks the Azure CLI, its `devcenter` extension and the login,
  then finds your dev boxes.
- Personal settings in `config.json`.

### Known gaps

- Resume, connect and hibernate have automated tests, but this version has not yet
  been tried end to end on a real dev box.
- Guided installation has not yet been tried on a clean computer.

[0.1.0-beta.1]: https://github.com/cdpazos27/az-devbox/releases/tag/v0.1.0-beta.1
