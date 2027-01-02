{ config, ... }:

/*
  ====[ clang-format ]====
  :: dotfile

  Configures the code formatter for C & C++.
*/
{
  home-manager.users.jamescraven =
    let
      inherit (config.ext) flakeRoot;
    in
    {
      home.file.".clang-format".text = builtins.readFile "${flakeRoot}/assets/.clang-format";
    };
}
