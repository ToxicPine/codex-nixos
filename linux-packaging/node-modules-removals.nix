{ lib }:

{
  shellScript =
    {
      targetNodeModules,
      packages ? [ ],
    }:
    ''
      target_node_modules=${targetNodeModules}
      ${lib.concatMapStringsSep "\n" (packageName: ''
        rm -rf "$target_node_modules/${packageName}"
      '') packages}
    '';
}
