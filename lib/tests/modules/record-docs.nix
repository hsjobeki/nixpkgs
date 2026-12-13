# Documentation on record fields, including wildcard type
{ lib, options, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.people = mkOption {
    type = types.attrsOf (
      types.record {
        required.name = mkOption {
          type = types.str;
          description = "The name.";
        };
        optional.age = mkOption {
          type = types.int;
          description = "The age.";
        };
        wildcardType = types.submodule {
          options.enable = mkOption {
            type = types.bool;
            default = false;
          };
        };
      }
    );
  };

  options.result = mkOption {
    default = lib.concatMapStringsSep " " (o: o.name) (lib.optionAttrSetToDocList options.people);
  };
}
