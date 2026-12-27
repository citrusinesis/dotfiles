{
  lib,
  stdenvNoCC,
  fetchurl,
  writeShellApplication,
  curl,
  gnugrep,
  gnused,
  jq,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "codex-bin";
  version = "0.180.0";

  src = fetchurl {
    url = "https://github.com/openai/codex/releases/download/rust-v${finalAttrs.version}/codex-package-aarch64-apple-darwin.tar.gz";
    hash = "sha256-X5f30Awi3ngjv9LaVWGg92xER0m3sJF/1v+qM4MZNLE=";
  };

  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    root="$out/libexec/codex"
    mkdir -p "$root" "$out/bin"
    tar -xzf "$src" -C "$root"
    ln -s "$root/bin/codex" "$out/bin/codex"
    runHook postInstall
  '';

  dontConfigure = true;
  dontBuild = true;
  # OpenAI signs these binaries; stripping or patching them breaks the signature.
  dontFixup = true;

  passthru.updateScript = writeShellApplication {
    name = "update-codex-bin";
    runtimeInputs = [
      curl
      gnugrep
      gnused
      jq
    ];
    text = ''
      package=pkgs/codex-bin/default.nix
      if [[ ! -f $package ]]; then
        echo "run from the repository root" >&2
        exit 1
      fi

      auth=()
      if [[ -n ''${GITHUB_TOKEN:-} ]]; then
        auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
      fi

      tag=$(curl -fsSL "''${auth[@]}" https://api.github.com/repos/openai/codex/releases/latest | jq -er .tag_name)
      latest=''${tag#rust-v}
      if [[ $tag != rust-v* || ! $latest =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "unexpected codex-bin release tag: $tag" >&2
        exit 1
      fi

      current=${lib.escapeShellArg finalAttrs.version}
      if [[ $latest == "$current" ]]; then
        echo "codex-bin is up to date at $current" >&2
        exit 0
      fi

      version_line='^  version = "[^"]*";$'
      hash_line='^    hash = "[^"]*";$'
      for pattern in "$version_line" "$hash_line"; do
        if [[ $(grep -c "$pattern" "$package") != 1 ]]; then
          echo "expected exactly one line matching '$pattern' in $package" >&2
          exit 1
        fi
      done

      url="https://github.com/openai/codex/releases/download/$tag/codex-package-aarch64-apple-darwin.tar.gz"
      hash=$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -er .hash)

      updated=$(mktemp)
      trap 'rm -f "$updated"' EXIT
      sed -e "s|$version_line|  version = \"$latest\";|" -e "s|$hash_line|    hash = \"$hash\";|" "$package" >"$updated"
      cat "$updated" >"$package"

      echo "codex-bin $current -> $latest"
    '';
  };

  meta = {
    description = "OpenAI Codex CLI for macOS";
    homepage = "https://github.com/openai/codex";
    license = lib.licenses.asl20;
    mainProgram = "codex";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
