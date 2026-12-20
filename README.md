# Reelsmith

A simple one-second-a-day video app: keep one short clip per day and compile the days into a single video.

## Status

Pre-release. The repository is being set up for `0.1.0`; there is nothing to install yet.

## Contributing / branch policy

This repo follows the TK ForgeWorks branching model ([`docs/branching-and-release.md`](https://github.com/tkforgeworks/.github/blob/main/docs/branching-and-release.md)):

- `main` is the released state and only moves by merging a release PR.
- Work accumulates on the current release branch, `v0.1.0/main`.
- Topic branches are named `v0.1.0/REEL-N-short-topic` and PR into the release branch, never into `main`.
- Commit subjects are the changelog: `REEL-N: Imperative summary`, with `REEL-N: Fix ...` for bug fixes.

Work is tracked in Jira project [REEL](https://tkforgeworks.atlassian.net/browse/REEL).

## License

Apache-2.0 — see [`LICENSE`](LICENSE). Image assets (logos, icons,
illustrations, screenshots) are **not** covered and are all rights reserved;
see [`NOTICE`](NOTICE).
