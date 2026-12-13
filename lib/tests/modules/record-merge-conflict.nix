{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  imports = [
    { options.value = mkOption { type = types.record { optional.a = mkOption { }; }; }; }
    { options.value = mkOption { type = types.record { required.a = mkOption { }; }; }; }
  ];
  config.value.a = 1;
}
