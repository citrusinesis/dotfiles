{
  lib,
  stdenv,
  fetchurl,
  gnutar,
  zstd,
  writeShellApplication,
  curl,
  gnugrep,
  gnused,
  jq,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "kata-kernel";
  version = "3.26.0";

  src = fetchurl {
    url = "https://github.com/kata-containers/kata-containers/releases/download/${finalAttrs.version}/kata-static-${finalAttrs.version}-arm64.tar.zst";
    hash = "sha256-g89Z0G72ZWUzj3jrR8NKSIXY15MSF4ZQ77Wyza01eSI=";
  };

  nativeBuildInputs = [
    gnutar
    zstd
  ];

  # Apple Container links the kernel file itself as default.kernel-arm64, so $out is the flat binary.
  # vmlinux.container is a symlink into the versioned kernel in the same directory.
  buildCommand = ''
    tar --zstd -xf $src ./opt/kata/share/kata-containers/
    cp -L ./opt/kata/share/kata-containers/vmlinux.container $out
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-kata-kernel";
    runtimeInputs = [
      curl
      gnugrep
      gnused
      jq
    ];
    text = ''
      package=pkgs/kata-kernel/default.nix
      if [[ ! -f $package ]]; then
        echo "run from the repository root" >&2
        exit 1
      fi

      auth=()
      if [[ -n ''${GITHUB_TOKEN:-} ]]; then
        auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
      fi

      latest=$(curl -fsSL "''${auth[@]}" https://api.github.com/repos/kata-containers/kata-containers/releases/latest | jq -er .tag_name)
      if [[ ! $latest =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "unexpected kata-containers release tag: $latest" >&2
        exit 1
      fi

      current=${lib.escapeShellArg finalAttrs.version}
      if [[ $latest == "$current" ]]; then
        echo "kata-kernel is up to date at $current" >&2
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

      url="https://github.com/kata-containers/kata-containers/releases/download/$latest/kata-static-$latest-arm64.tar.zst"
      hash=$(nix store prefetch-file --json --hash-type sha256 "$url" | jq -er .hash)

      updated=$(mktemp)
      trap 'rm -f "$updated"' EXIT
      sed -e "s|$version_line|  version = \"$latest\";|" -e "s|$hash_line|    hash = \"$hash\";|" "$package" >"$updated"
      cat "$updated" >"$package"

      echo "kata-kernel $current -> $latest"
    '';
  };

  meta = {
    description = "Kata Containers guest kernel used as the Apple Container default kernel";
    homepage = "https://github.com/kata-containers/kata-containers";
    license = lib.licenses.gpl2Only;
    platforms = [ "aarch64-darwin" ];
  };
})
