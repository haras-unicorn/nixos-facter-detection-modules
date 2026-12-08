# AGENTS.md

NixOS modules that turn a `nixos-facter` report into NixOS options, so a machine
configuration can read what hardware it has instead of hardcoding it. The flake
is built on [haraspkgs](https://github.com/haras-unicorn/haraspkgs).

## Structure

- `src/`: all the Nix. Every file is a flake-parts module that `makeFlake`
  imports.
  - `lib/`: helpers shared through `selfLib`. Their unit tests sit in the same
    file, under `self.unitTests`.
  - `nixos/`: the NixOS modules, exported together as `nixosModules.default`.
    One file declares the detection options and one implements them for each
    supported report version.
  - `dev.nix`: the dev shell and the docs packages.
  - `tests.nix`: tests that run the modules against real reports.
- `test/`: `nixos-facter` reports and the detection each should produce, as
  `report-<name>.json` and `detection-<name>.json` pairs. A report without a
  detection makes the tests fail and prints the detection to save.
- `docs/`: the mdbook. `docs/options.md` is generated.

The Nix lives directly in `src/` and not in `src/nix/`. This repository is only
a Nix flake, so there is no other language to separate it from.

## Development

Enter the shell with `nix develop` or direnv. `dev --help` lists the commands.
The ones that matter are `dev format`, `dev check`, `dev test`, `dev docs`,
`dev options`, `dev detect <name>` (save a report of this machine) and
`dev detection <name>` (save the detection of a report).

CI runs `nix flake check`, which covers the same checks and the unit tests.
Releases come from release-please, driven by conventional commits.

## Generated files

The dev shell in `src/dev.nix` is the source of truth. Edit it and not the files
it produces:

- `.gitignore`, `.gitattributes`, `.envrc`, `LICENSE.md`, `CODE_OF_CONDUCT.md`,
  `CONTRIBUTING.md` and `.github/workflows/*.yaml` are written when the shell
  starts. The committed copies are mirrors, because GitHub and direnv read them
  before the shell exists.
- EditorConfig, prettier, cspell, markdownlint and the editor language config
  are not in the repository. The shell delivers them to the tools.
- `docs/options.md` comes from `dev options`, and a check fails when it is
  stale.
- `flake.lock` comes from Nix.

The release-please files are written by hand.
