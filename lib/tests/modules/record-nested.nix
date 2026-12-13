# Try out various cases involving records, including nesting
{ lib, config, ... }:
let
  inherit (lib) mkOption types;

  address = types.record {
    required.city = mkOption { type = types.str; };
    optional.street = mkOption { type = types.str; };
  };
in
{
  options.person = mkOption {
    type = types.record {
      required = {
        name = mkOption {
          type = types.str;
          apply = lib.toUpper;
        };
        home = mkOption { type = address; };
        tags = mkOption { default = [ ]; };
        extra = mkOption {
          type = types.record { optional.x = mkOption { }; };
          default = { };
        };
      };
      optional = {
        work = mkOption { type = address; };
        hidden = mkOption { type = types.str; };
        nickname = mkOption { };
      };
    };
  };

  config.person = lib.mkMerge [
    {
      name = "alice";
      home.city = "Utrecht";
      nickname = {
        any = "value";
      };
    }
    { home.street = "Main street"; }
    { hidden = lib.mkIf false "not set"; }
  ];

  options.result = mkOption {
    default = builtins.toJSON {
      inherit (config.person)
        name
        home
        nickname
        tags
        extra
        ;
      hasWork = config.person ? work;
      hasHidden = config.person ? hidden;
    };
  };
}
