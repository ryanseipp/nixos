{
  # Allow Hadolint's dependencies to use GHC's bundled libraries.
  flake.overlays.hadolint = _final: prev: {
    hadolint = prev.haskell.lib.compose.justStaticExecutables (
      prev.haskellPackages.hadolint.override {
        language-docker = prev.haskell.lib.compose.overrideCabal (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace language-docker.cabal \
              --replace-fail '&& <1.14' '&& <1.15'
          '';
        }) prev.haskellPackages.language-docker;
        spdx = prev.haskell.lib.compose.overrideCabal (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace spdx.cabal \
              --replace-fail '^>=3.12.1.0 || ^>=3.16.1.0' '^>=3.12.1.0 || ^>=3.14.2.0 || ^>=3.16.1.0'
          '';
        }) prev.haskellPackages.spdx;
      }
    );
  };
}
