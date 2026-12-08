{ self, selfLib, ... }:

{
  self.devShells.default = {
    flake = true;

    value =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        yaml = pkgs.formats.yaml { };

        toml = pkgs.formats.toml { };

        json = pkgs.formats.json { };

        prettierConfig = yaml.generate "prettier.yaml" {
          printWidth = 80;
          tabWidth = 2;
          useTabs = false;
          trailingComma = "all";
          endOfLine = "lf";
          proseWrap = "always";
        };

        cspellConfig = yaml.generate "cspell.yaml" {
          useGitignore = true;
          version = "0.2";
          language = "en";
          ignorePaths = [
            "flake.nix"
            "CHANGELOG.md"
            "test/*.json"
          ];
          words = [
            "amdgpu"
            "attrset"
            "bubblewrap"
            "bwrap"
            "cachix"
            "direnv"
            "dotenv"
            "dxgkrnl"
            "facter"
            "fetchurl"
            "foldl"
            "haras"
            "haraspkgs"
            "ints"
            "langservers"
            "markdownignore"
            "mdbook"
            "millimetres"
            "nixfmt"
            "nixos"
            "nixpkgs"
            "nushell"
            "pkgs"
            "realpath"
            "stdenv"
            "sysfs"
            "taplo"
            "treefmt"
            "typer"
            "upstreamed"
            "virtualisation"
            "envrc"
          ];
        };

        markdownlintConfig = json.generate "markdownlint.json" {
          "$schema" =
            "https://raw.githubusercontent.com/DavidAnson/markdownlint/main/schema/markdownlint-config-schema.json";
        };

        markdownLinkCheckConfig = json.generate "markdown-link-check.json" {
          ignorePatterns = [
            { pattern = "^#"; }
            { pattern = "^https://localhost"; }
            { pattern = "^http://localhost"; }
            { pattern = "^https://haras-unicorn.github.io/nixos-facter-detection-modules"; }
            {
              pattern = "^https://github.com/haras-unicorn/nixos-facter-detection-modules";
            }
          ];
        };

        optionsMarkdown =
          pkgs.runCommand "options.md"
            {
              nativeBuildInputs = [ pkgs.prettier ];
            }
            ''
              prettier --config ${prettierConfig} --parser markdown \
                < ${self.packages.${pkgs.stdenv.hostPlatform.system}.options} \
                > "$out"
            '';

        makeWrapper =
          name: package: files:
          pkgs.harasPackages.makeBubblewrapWrapper { inherit name package files; };

        nixfmtWrapped = makeWrapper "nixfmt" pkgs.nixfmt { };

        prettierWrapped = makeWrapper "prettier" pkgs.prettier { };

        taploWrapped = makeWrapper "taplo" pkgs.taplo { };

        cspellWrapped = makeWrapper "cspell" pkgs.cspell { };

        hxWrapped = makeWrapper "hx" pkgs.helix {
          "~/.cache/helix" = {
            mode = "rw";
          };
          ".helix/languages.toml" = {
            mode = "ro";
            source = helixLanguagesToml;
          };
        };

        helixServers = lib.mapAttrs (
          _: server:
          {
            inherit (server) command;
          }
          // lib.optionalAttrs (server.arguments != [ ]) {
            args = server.arguments;
          }
          // lib.optionalAttrs (server.config != { }) {
            inherit (server) config;
          }
        ) config.languages.servers;

        helixLanguages = lib.mapAttrsToList (
          name: language:
          {
            inherit name;
            auto-format = language.auto-format;
          }
          // lib.optionalAttrs (language.servers != [ ]) {
            language-servers = language.servers;
          }
          // lib.optionalAttrs (language.formatter != null) {
            formatter = {
              inherit (language.formatter) command;
            }
            // lib.optionalAttrs (language.formatter.arguments != [ ]) {
              args = language.formatter.arguments;
            };
          }
        ) config.languages.languages;

        helixLanguagesToml = toml.generate "languages.toml" (
          lib.optionalAttrs (helixServers != { }) {
            language-server = helixServers;
          }
          // lib.optionalAttrs (helixLanguages != [ ]) {
            language = helixLanguages;
          }
        );

        prettierLanguage = parser: {
          servers = [ ];
          formatter = {
            command = lib.getExe pkgs.prettier;
            arguments = [
              "--config"
              (builtins.toString prettierConfig)
              "--parser"
              parser
            ];
          };
        };
      in
      {
        packages = [
          pkgs.harasPackages.flake-root
          nixfmtWrapped
          prettierWrapped
          taploWrapped
          cspellWrapped
          hxWrapped
          pkgs.nil
          pkgs.nix
          pkgs.nix-unit
          pkgs.nixos-facter
          pkgs.fd
          pkgs.mdbook
          pkgs.treefmt
          pkgs.yaml-language-server
          pkgs.vscode-langservers-extracted
          pkgs.markdownlint-cli
          pkgs.markdown-link-check
          pkgs.marksman
        ];

        bwrap.files."cspell.yaml".source = cspellConfig;

        git = {
          enable = true;
          ignore = {
            templates = [ "Nix" ];
            patterns = ''
              # Repository

              .env
              docs/book
            '';
          };
          attributes = ''
            * text=auto eol=lf
          '';
        };

        direnv = {
          enable = true;
          extra = "dotenv_if_exists .env";
        };

        editorconfig = {
          enable = true;
          settings."*" = {
            end_of_line = "lf";
            charset = "utf-8";
            max_line_length = 80;
            indent_style = "space";
            indent_size = 2;
            tab_width = 2;
            insert_final_newline = true;
            trim_trailing_whitespace = true;
          };
        };

        languages = {
          servers = {
            nil.command = "nil";

            taplo = {
              command = "taplo";
              arguments = [
                "lsp"
                "stdio"
              ];
            };

            yaml-language-server = {
              command = "yaml-language-server";
              arguments = [ "--stdio" ];
            };

            marksman = {
              command = "marksman";
              arguments = [ "server" ];
            };

            vscode-json-language-server = {
              command = "vscode-json-language-server";
              arguments = [ "--stdio" ];
              config = {
                provideFormatter = true;
                format.enable = true;
                json.validate.enable = true;
              };
            };
          };

          languages = {
            nix = {
              servers = [ "nil" ];
              formatter = {
                command = lib.getExe pkgs.nixfmt;
                arguments = [
                  "--width"
                  "80"
                  "--indent"
                  "2"
                  "--filename"
                  "default.nix"
                ];
              };
            };

            toml.servers = [ "taplo" ];

            yaml = prettierLanguage "yaml" // {
              servers = [ "yaml-language-server" ];
            };

            json = prettierLanguage "json" // {
              servers = [ "vscode-json-language-server" ];
            };

            markdown = prettierLanguage "markdown" // {
              servers = [ "marksman" ];
            };
          };
        };

        license = {
          enable = true;
          spdx = "MIT";
          path = "LICENSE.md";
          attrs = {
            "<year>" = "2026";
            "<copyright holders>" = "haras-unicorn";
          };
        };

        codeOfConduct.contributorCovenant = {
          enable = true;
          path = "CODE_OF_CONDUCT.md";
        };

        contributing.enable = true;

        cli.commands = {
          detect = {
            description = "Save a nixos-facter report of this machine: dev detect <name>.";
            packages = [
              pkgs.nixos-facter
              prettierWrapped
            ];
            commands = ''
              name="''${1:?usage: dev detect <name>}"
              report="$(sudo nixos-facter | prettier --config ${prettierConfig} --parser json)"
              printf '%s\n' "$report" > "test/report-$name.json"
            '';
          };

          detection = {
            description = "Save the detection of a report: dev detection <name>.";
            packages = [
              pkgs.nix
              prettierWrapped
            ];
            commands = ''
              name="''${1:?usage: dev detection <name>}"
              detection="$(nix eval --json ".#tests.detection.test-$name.expr" | prettier --config ${prettierConfig} --parser json)"
              printf '%s\n' "$detection" > "test/detection-$name.json"
            '';
          };

          options = {
            description = "Refresh docs/options.md from the module options.";
            commands = "cat ${optionsMarkdown} > docs/options.md";
          };

          docs = {
            description = "Preview the documentation.";
            packages = [ pkgs.mdbook ];
            commands = "mdbook serve ./docs";
          };

          test = {
            description = "Run the unit tests.";
            packages = [
              pkgs.nix
              pkgs.nix-unit
            ];
            commands = ''nix-unit --flake ".#tests" --show-trace'';
          };

          check-links = {
            description = "Check Markdown links.";
            packages = [
              pkgs.fd
              pkgs.markdown-link-check
            ];
            commands = ''
              fd --glob '*.md' . -0 | xargs -0 -r markdown-link-check \
                --config ${markdownLinkCheckConfig} \
                --quiet
            '';
          };
        };

        check.checks = {
          cspell = {
            packages = [ cspellWrapped ];
            commands = "cspell lint . --no-progress";
          };

          markdownlint = {
            packages = [ pkgs.markdownlint-cli ];
            commands = ''
              markdownlint --config ${markdownlintConfig} --ignore-path .gitignore --ignore CHANGELOG.md --ignore LICENSE.md --ignore docs/options.md .
            '';
          };

          nil = {
            packages = [
              pkgs.fd
              pkgs.nil
            ];
            commands = ''
              status=0
              output="$(fd --glob '*.nix' . -0 | xargs -0 -r nil diagnostics 2>&1)" || status=$?
              if [ -n "$output" ]; then
                printf '%s\n' "$output" >&2
                status=1
              fi
              test "$status" -eq 0
            '';
          };

          options = {
            commands = "diff ${optionsMarkdown} docs/options.md";
          };
        };

        format.formatters = {
          nixfmt = {
            packages = [ nixfmtWrapped ];
            command = "nixfmt";
            includes = [ "*.nix" ];
          };

          taplo = {
            packages = [ taploWrapped ];
            command = "taplo";
            options = [ "format" ];
            includes = [ "*.toml" ];
          };

          prettier = {
            packages = [ prettierWrapped ];
            command = "prettier";
            options = [
              "--write"
              "--config"
              (builtins.toString prettierConfig)
            ];
            includes = [
              "*.json"
              "*.md"
              "*.yaml"
              "*.yml"
            ];
            excludes = [
              "flake.lock"
              ".release-please-manifest.json"
              "CHANGELOG.md"
              "LICENSE.md"
            ];
          };
        };

        workflows = {
          check = {
            on.pull_request = { };
            installable = null;
            steps = [ { run = "nix flake check --show-trace"; } ];
          };

          docs = {
            on.push.branches = [ "main" ];

            permissions = {
              contents = "read";
              "id-token" = "write";
              pages = "write";
            };

            installable = ".#docs";

            steps = [
              {
                uses = "actions/upload-pages-artifact@v3";
                "with".path = "./result";
              }
              { uses = "actions/deploy-pages@v4"; }
            ];
          };

          release-pr = {
            on.push.branches = [ "main" ];

            permissions = {
              contents = "write";
              "pull-requests" = "write";
            };

            installable = null;
            installNix = false;
            cachix = null;

            steps = [
              {
                uses = "googleapis/release-please-action@v4";
                "with" = {
                  command = "manifest";
                  token = "\${{ secrets.RELEASE_PLEASE_TOKEN }}";
                  "config-file" = ".release-please-config.json";
                  "manifest-file" = ".release-please-manifest.json";
                  "default-branch" = "main";
                };
              }
            ];
          };
        };
      };
  };

  perSystem =
    { pkgs, lib, ... }:
    let
      hideInternalOptions =
        option:
        option
        // {
          visible = option.visible or true && (builtins.head option.loc) != "_module";
          declarations = [ ];
        };
    in
    {
      packages.options =
        (pkgs.harasPackages.mkOptionsDocs {
          modules = [
            lib.types.noCheckForDocsModule
            selfLib.modules.hardwareFacterReport
            self.nixosModules.default
          ];
          transformOptions = hideInternalOptions;
        }).optionsCommonMark;

      packages.docs = pkgs.harasPackages.mkMdbook { src = self; };
    };
}
