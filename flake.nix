{
  description = "A tool to decrypt Apple Music songs. An active subscription is still needed.";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        system = system;
        config = {
          allowUnfree = true;
          android_sdk.accept_license = true;
        };
      };
      ndk-version = "23.1.7779620";
      androidPkgs = pkgs.androidenv.composeAndroidPackages {
        useGoogleAPIs = false;
        abiVersions = [ "x86" ];
        includeNDK = true;
        cmakeVersions = [ "3.30.3" ];
        ndkVersions = [ ndk-version ];
        platformVersions = [ "33" ];
      };
      android-sdk = androidPkgs.androidsdk;
    in
    {

      packages.x86_64-linux.default = pkgs.callPackage ./default.nix { inherit androidPkgs; };
      devShells.x86_64-linux.default = pkgs.mkShell {
        packages = with pkgs; [
          clang
          android-sdk
          cmake
        ];
        shellHook = ''
          export ANDROID_HOME=${android-sdk}/libexec/android-sdk;
          export ANDROID_NDK_HOME=$ANDROID_HOME/ndk/${ndk-version}/;
          export ANDROID_NDK_ROOT=$ANDROID_HOME/ndk/${ndk-version}/;
        '';
      };

    };
}
