{
  lib,
  stdenv,
  proton-pass-cli,
  _1password-cli,
  makeWrapper,
  bun,
  ...
}:

stdenv.mkDerivation rec {
  pname = "vault-sync";
  version = "1.0.0";

  src = ./.;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib/vault-sync

    # Copy source files (no dependencies to install, bun runs TypeScript natively)
    cp -r src $out/lib/vault-sync/
    cp package.json $out/lib/vault-sync/

    makeWrapper ${bun}/bin/bun $out/bin/vault-sync \
      --add-flags "$out/lib/vault-sync/src/index.ts" \
      --prefix PATH : ${
        lib.makeBinPath [
          proton-pass-cli
          _1password-cli
        ]
      }

    runHook postInstall
  '';

  meta = {
    description = "Bidirectional sync between Proton Pass and 1Password vaults";
    homepage = "https://github.com/ToyVoDev/nixcfg";
    license = lib.licenses.mit;
    platforms = lib.platformsOf [
      bun
      _1password-cli
      proton-pass-cli
    ];
    maintainers = with lib.maintainers; [ toyvo ];
    mainProgram = "vault-sync";
  };
}
