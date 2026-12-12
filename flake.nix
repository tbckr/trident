{
  description = "trident — keyless OSINT reconnaissance CLI";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
        version = if (self ? shortRev) then self.shortRev else "dev";
        commit = self.shortRev or "none";
        lmd = self.lastModifiedDate or "19700101000000";
        date = "${builtins.substring 0 4 lmd}-${builtins.substring 4 2 lmd}-${builtins.substring 6 2 lmd}T${builtins.substring 8 2 lmd}:${builtins.substring 10 2 lmd}:${builtins.substring 12 2 lmd}Z";
      in
      {
        packages.default = pkgs.buildGo126Module {
          pname = "trident";
          inherit version;
          src = self;
          vendorHash = "sha256-F0piMYALPYs05juT6c6bSiAWcCgQ0iwISrK9m7lrJDA=";
          # buildGoModule finds packages with `find`, which unlike Go's ./...
          # descends into dot directories; the semgrep rule fixtures there
          # import packages that are not vendored.
          excludedPackages = [ ".semgrep" ];

          ldflags = [
            "-s" "-w"
            "-X github.com/tbckr/trident/internal/version.Commit=${commit}"
            "-X github.com/tbckr/trident/internal/version.Date=${date}"
          ];

          nativeBuildInputs = [ pkgs.installShellFiles ];

          postBuild = ''
            go build -o $TMPDIR/docgen ./cmd/docgen
            $TMPDIR/docgen --version=${version} --output-dir=$TMPDIR/docs
          '';

          postInstall = ''
            # buildGoModule installs every main package; docgen is a build tool.
            rm $out/bin/docgen

            installManPage $TMPDIR/docs/man/*.1

            installShellCompletion --cmd trident \
              --bash <($out/bin/trident completion bash) \
              --zsh  <($out/bin/trident completion zsh) \
              --fish <($out/bin/trident completion fish)
          '';

          meta = with pkgs.lib; {
            description = "Keyless OSINT reconnaissance CLI";
            homepage = "https://github.com/tbckr/trident";
            license = licenses.gpl3Only;
            mainProgram = "trident";
          };
        };

        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            betterleaks
            go_1_26
            golangci-lint
            goreleaser
            just
            nodejs_24
            # semgrep
            shellcheck
            svu
          ];

          shellHook = ''
            if [ -d .githooks ] && [ "$(git config --local --get core.hooksPath 2>/dev/null)" != ".githooks" ]; then
              git config --local core.hooksPath .githooks
              echo "trident devShell: enabled .githooks/pre-commit (secret scanning)"
            fi
          '';
        };
      }
    );
}
