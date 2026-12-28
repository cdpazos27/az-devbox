# Maintenance

This is a small tool, made for fun and to help people. It is maintained in spare
time by one person. New features are not planned, and there is no promised
response time.

## What to expect

- **Fixed when possible:** bugs that stop setup, resume, connect or hibernate from
  working, and changes in the Azure CLI that break the tool.
- **Considered:** small improvements that someone proposes and is willing to build.
- **Out of scope:** a graphical app, scheduling, managing several boxes at once, and
  platforms other than Windows.

## How changes happen

1. Someone opens an issue.
2. Someone proposes a solution in that issue. Anyone can.
3. The maintainer approves the proposal, asks for changes, or declines it.
4. A pull request implements the approved proposal.
5. The maintainer reviews and merges it.

[CONTRIBUTING.md](CONTRIBUTING.md) has the practical details.

## Releases

Versions follow [Semantic Versioning](https://semver.org). There is no schedule: a
release is made when there is something worth releasing. Only the latest release
gets fixes.

To make a release:

1. Run the tests.
2. Try `resume`, `connect` and `hibernate` on a real dev box.
3. Update [CHANGELOG.md](CHANGELOG.md).
4. Tag the commit `vX.Y.Z` and publish a GitHub release from the tag.

## If this project goes quiet

The [MIT license](LICENSE) lets you fork the project and carry on without asking.
