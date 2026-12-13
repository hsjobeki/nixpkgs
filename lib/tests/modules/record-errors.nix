# Different cases of records giving errors
{ lib, config, ... }:
let
  inherit (lib) mkOption types;
  cases = {
    both = types.record {
      optional.a = mkOption { };
      required.a = mkOption { };
    };
    optionalDefault = types.record {
      optional.a = mkOption { default = 1; };
    };
    notAnOption = types.record {
      required.a = types.int;
    };
    readOnly = types.record {
      required.a = mkOption {
        default = 1;
        readOnly = true;
      };
    };
    missing = types.record {
      required.a = mkOption { type = types.int; };
    };
  };
in
{
  options.case = mkOption { type = types.str; };
  options.value = mkOption { type = cases.${config.case}; };
  config.value.a = lib.mkIf (config.case != "missing") 2;
}
