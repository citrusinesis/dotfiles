{
  lib,
  stdenv,
  fetchurl,
  xar,
  cpio,
  writeShellApplication,
  curl,
  gnugrep,
  gnused,
  jq,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "apple-container";
  version = "1.7.1";

  src = fetchurl {
    url = "https://github.com/apple/container/releases/download/${finalAttrs.version}/container-${finalAttrs.version}-installer-signed.pkg";
    hash = "sha256-tnOcrz1HylOnjxp+3zJSFCCnXHlBg4w876dfMLgPWpc=";
  };

  nativeBuildInputs = [
    xar
    cpio
  ];

  unpackPhase = ''
    xar -xf $src
    gunzip -dc Payload | cpio -i
  '';

  installPhase = ''
    mkdir -p $out/bin $out/libexec
    cp -a bin/container bin/container-apiserver $out/bin/
    cp -a libexec/container $out/libexec/
  '';

  dontConfigure = true;
  dontBuild = true;
  # Apple signs these binaries; stripping or patching them breaks the signature.
  dontFixup = true;

  passthru.updateScript = writeShellApplication {
    name = "update-apple-container";
    runtimeInputs = [
      curl
      gnugrep
      gnused
      jq
    ];
    text = ''
      package=pkgs/apple-container/default.nix
      if [[ ! -f $package ]]; then
        echo "run from the repository root" >&2
        exit 1
      fi

      auth=()
      if [[ -n ''${GITHUB_TOKEN:-} ]]; then
        auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
      fi

      # apple/container tags releases with bare versions (1.7.1), so a v-prefixed tag fails validation.
      latest=$(curl -fsSL "''${auth[@]}" https://api.github.com/repos/apple/container/releases/latest | jq -er .tag_name)
      if [[ ! $latest =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "unexpected apple-container release tag: $latest" >&2
        exit 1
      fi

      current=${lib.escapeShellArg finalAttrs.version}
      if [[ $latest == "$current" ]]; then
        echo "apple-container is up to date at $current" >&2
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

      url="https://github.com/apple/container/releases/download/$latest/container-$latest-installer-signed.pkg"
      hash=$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -er .hash)

      updated=$(mktemp)
      trap 'rm -f "$updated"' EXIT
      sed -e "s|$version_line|  version = \"$latest\";|" -e "s|$hash_line|    hash = \"$hash\";|" "$package" >"$updated"
      cat "$updated" >"$package"

      echo "apple-container $current -> $latest"
    '';
  };

  meta = {
    description = "Apple's native container runtime for macOS";
    homepage = "https://github.com/apple/container";
    license = lib.licenses.asl20;
    mainProgram = "container";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
