{ lib, ... }:

let
  identity = {
    name = "Jiho Song";
    email = "me@jihosong.dev";
    signingKey = "C357DE5B22337AA187AF70B40DFA01A9CCF622D0!";
  };
in
{
  programs.git = {
    signing = {
      format = "openpgp";
      key = lib.mkDefault identity.signingKey;
      signByDefault = true;
    };
    settings.user = { inherit (identity) name email; };
  };
}
