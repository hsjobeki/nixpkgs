# Merging record declarations with overlapping fields
{ lib, options, ... }:
let
  inherit (lib) mkOption types;
in
{
  imports = [
    {
      options.person = mkOption {
        type = types.record {
          required.name = mkOption { type = types.str; };
          optional.age = mkOption { type = types.ints.unsigned; };
        };
      };
    }
    {
      options.person = mkOption {
        type = types.record {
          required.name = mkOption { description = "The name of the person."; };
          optional.email = mkOption { type = types.str; };
          wildcardType = types.bool;
        };
      };
    }
  ];

  config.person = {
    name = "Alice";
    email = "alice@example.org";
    admin = true;
  };

  options.result = mkOption {
    default = builtins.toJSON (
      let
        docs = lib.optionAttrSetToDocList options.person;
        nameDoc = lib.findFirst (o: o.name == "person.name") null docs;
      in
      {
        inherit (options.person.type) description;
        names = lib.attrNames options.person.value;
        nameDescription = nameDoc.description;
        nameType = nameDoc.type;
        nameDeclarations = builtins.length nameDoc.declarations;
      }
    );
  };
}
