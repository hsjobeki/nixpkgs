{ lib, ... }:

let
  inherit (lib) mkOption types;

  person = types.record {
    required = {
      nixerSince = mkOption { type = types.int; };
      name = mkOption { type = types.str; };
    };
    wildcardType = types.bool;
  };

in
{
  options.people = mkOption { type = types.attrsOf person; };
}
