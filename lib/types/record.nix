{ lib }:

let
  inherit (lib)
    attrNames
    concatMapStringsSep
    concatStringsSep
    filterAttrs
    intersectAttrs
    isAttrs
    isOption
    mapAttrs
    mkOptionType
    zipAttrsWith
    ;

  inherit (lib.modules)
    evalOptionValue
    mergeDefinitions
    ;

  inherit (lib.options)
    showDefs
    showFiles
    ;

  inherit (lib.strings)
    escapeNixIdentifier
    ;

  inherit (lib.types)
    defaultFunctor
    optionDescriptionPhrase
    ;

  # give the record `declarations` and `declarationPositions`
  normalizeFields =
    kind: fields:
    mapAttrs (
      name: decl:
      let
        pos = builtins.unsafeGetAttrPos name fields;
        file = pos.file or "<unknown-file>";
      in
      if !isOption decl then
        throw "The ${kind} record field `${escapeNixIdentifier name}' must be declared with `lib.mkOption'."
      else
        decl
        // {
          declarations = decl.declarations or [ file ];
          declarationPositions =
            decl.declarationPositions or [
              (
                if pos != null then
                  pos
                else
                  {
                    inherit file;
                    line = null;
                    column = null;
                  }
              )
            ];
        }
    ) fields;

  # merge two declarations for field `name`
  mergeFieldDecls =
    name: a: b:
    let
      alreadyDeclared = throw "The record field `${escapeNixIdentifier name}' in ${showFiles b.declarations} is already declared in ${showFiles a.declarations}.";
      bothHave = k: a ? ${k} && b ? ${k};
      typeSet =
        if bothHave "type" then
          let
            mergedType = a.type.typeMerge b.type.functor;
          in
          if mergedType == null then alreadyDeclared else { type = mergedType; }
        else
          { };
    in
    if bothHave "default" || bothHave "example" || bothHave "description" || bothHave "apply" then
      alreadyDeclared
    else
      b
      // a
      // typeSet
      // {
        declarations = a.declarations ++ b.declarations;
        declarationPositions = a.declarationPositions ++ b.declarationPositions;
      };

  mergeFields =
    a: b: a // b // mapAttrs (name: _: mergeFieldDecls name a.${name} b.${name}) (intersectAttrs a b);

  record =
    {
      optional ? { },
      required ? { },
      wildcardType ? null,
    }:
    let
      both = intersectAttrs optional required;
      optionalWithDefault = filterAttrs (_: opt: opt ? default) optional;

      fields =
        if both != { } then
          throw "The record fields ${showNames both} are declared in `optional' and in `required'."
        else if optionalWithDefault != { } then
          throw "The optional record fields ${showNames optionalWithDefault} have a `default'. Declare them in `required', or remove the `default'."
        else
          mapAttrs (_: decl: decl // { type = decl.type or lib.types.raw; }) (
            normalizeFields "optional" optional // normalizeFields "required" required
          );

      showNames = names: concatMapStringsSep ", " (n: "`${escapeNixIdentifier n}'") (attrNames names);

      check = {
        __functor = _self: isAttrs;
        isV2MergeCoherent = true;
      };
    in
    mkOptionType {
      name = "record";
      description =
        if wildcardType == null then
          "record"
        else
          "open record of ${
            optionDescriptionPhrase (class: class == "noun" || class == "composite") wildcardType
          }";
      descriptionClass = if wildcardType == null then "noun" else "composite";
      inherit check;
      merge = {
        __functor =
          self: loc: defs:
          (self.v2 { inherit loc defs; }).value;
        v2 =
          { loc, defs }:
          let
            # attribute definitions with record's file
            defsByName = zipAttrsWith (_: defs: defs) (
              map (
                def:
                mapAttrs (_: value: {
                  inherit (def) file;
                  inherit value;
                }) def.value
              ) defs
            );

            unknownDefs = removeAttrs defsByName (attrNames fields);

            # fields with no definition can have a default or gives an access error
            fieldEvals = mapAttrs (
              name: decl: evalOptionValue (loc ++ [ name ]) decl (defsByName.${name} or [ ])
            ) fields;

            wildcardEvals =
              if wildcardType == null then
                { }
              else
                mapAttrs (name: defs: mergeDefinitions (loc ++ [ name ]) wildcardType defs) unknownDefs;

            # present fields are the required ones and defined optional ones
            presentFields = filterAttrs (name: _: required ? ${name} || defsByName ? ${name}) fieldEvals;
          in
          {
            headError =
              let
                invalidDefs = builtins.filter (def: !isAttrs def.value) defs;
              in
              if invalidDefs != [ ] then
                { message = "Definition values: ${showDefs invalidDefs}"; }
              else if wildcardType == null && unknownDefs != { } then
                {
                  message = "The record has no field for these definitions:${
                    concatStringsSep "" (
                      lib.mapAttrsToList (
                        name: defs:
                        "\n- `${escapeNixIdentifier name}':${lib.replaceStrings [ "\n" ] [ "\n  " ] (showDefs defs)}"
                      ) unknownDefs
                    )
                  }";
                }
              else
                null;
            value = mapAttrs (_: v: v.value) presentFields // mapAttrs (_: v: v.mergedValue) wildcardEvals;
            valueMeta.attrs =
              mapAttrs (_: v: v.valueMeta) presentFields
              // mapAttrs (_: v: v.checkedAndMerged.valueMeta) wildcardEvals;
          };
      };
      nestedTypes = lib.optionalAttrs (wildcardType != null) {
        inherit wildcardType;
      };
      getSubOptions =
        prefix:
        # wildcards get documented as `<name>`
        lib.optionalAttrs (wildcardType != null) {
          "<name>" = wildcardType.getSubOptions (prefix ++ [ "<name>" ]);
        }
        // mapAttrs (
          name: decl:
          decl
          // {
            loc = prefix ++ [ name ];
          }
        ) fields;
      functor = defaultFunctor "record" // {
        type = record;
        payload = {
          inherit optional required wildcardType;
        };
        binOp =
          a: b:
          let
            conflicts = intersectAttrs a.optional b.required // intersectAttrs a.required b.optional;
          in
          if conflicts != { } then
            throw "The record fields ${showNames conflicts} are declared as optional and as required."
          else
            {
              optional = mergeFields (normalizeFields "optional" a.optional) (
                normalizeFields "optional" b.optional
              );
              required = mergeFields (normalizeFields "required" a.required) (
                normalizeFields "required" b.required
              );
              wildcardType =
                if a.wildcardType == null then
                  b.wildcardType
                else if b.wildcardType == null then
                  a.wildcardType
                else
                  let
                    merged = a.wildcardType.typeMerge b.wildcardType.functor;
                  in
                  if merged == null then
                    throw "The `wildcardType' values of a record, `${a.wildcardType.description}' and `${b.wildcardType.description}', cannot be merged."
                  else
                    merged;
            };
      };
    };

in
{
  inherit record;
}
