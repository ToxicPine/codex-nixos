{ lib }:

let
  packageParent = packageName: builtins.dirOf packageName;

  replacePackage =
    {
      packageName,
      sourceNodeModules,
    }:
    let
      parent = packageParent packageName;
    in
    ''
      rm -rf "$target_node_modules/${packageName}"
      ${lib.optionalString (parent != ".") ''
        mkdir -p "$target_node_modules/${parent}"
      ''}
      cp -R "${sourceNodeModules}/${packageName}" "$target_node_modules/${packageName}"
      chmod -R u+w "$target_node_modules/${packageName}"
    '';
in
{
  shellScript =
    {
      targetNodeModules,
      replacements ? [ ],
    }:
    ''
      target_node_modules=${targetNodeModules}
      ${lib.concatMapStringsSep "\n" replacePackage replacements}
    '';
}
