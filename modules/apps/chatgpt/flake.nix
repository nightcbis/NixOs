{
  description = "ChatGPT desktop app from nixpkgs-unstable";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = { self, nixpkgs }:
    let
      mkPackageSet = system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
    in
    {
      packages.x86_64-linux = {
        chatgpt = (mkPackageSet "x86_64-linux").chatgpt;
        default = self.packages.x86_64-linux.chatgpt;
      };
    };
}
