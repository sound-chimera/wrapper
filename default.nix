{
  pkgs,
  androidPkgs,
  ...
}:

let
  # Android NDK r23b (matches your project)

  androidNdk = androidPkgs.androidsdk;

  ndkRoot = "${androidNdk}/libexec/android-sdk/ndk/23.1.7779620";
  toolchain = "${ndkRoot}/toolchains/llvm/prebuilt/linux-x86_64";

  rootfs = pkgs.stdenvNoCC.mkDerivation {
    pname = "wrapper-rootfs";
    version = "1.0";
    src = ./.;
    phases = [
      "unpackPhase"
      "installPhase"
    ];
    installPhase = ''
      mkdir -p "$out"
      cp -R $src/rootfs "$out" 
    '';
  };
in
pkgs.stdenv.mkDerivation {
  pname = "wrapper";
  version = "1.0";

  src = ./.;

  nativeBuildInputs = [
    pkgs.cmake
    pkgs.makeWrapper
  ];

  # We are *cross-compiling Android binaries*, but running build tools on Linux
  dontUseCmakeBuildDir = true;

  configurePhase = ''
    export ANDROID_NDK_PATH=${ndkRoot}
    export TOOLCHAIN=${toolchain}
    export MAIN_ROOTFS_PATH=${rootfs}/rootfs/system/lib64
    export MAIN_RUNTIME_OUTPUT_DIR="$out/bin"

    mkdir -p "$MAIN_RUNTIME_OUTPUT_DIR"

    cmake . \
      -DCMAKE_C_COMPILER=${toolchain}/bin/x86_64-linux-android22-clang \
      -DCMAKE_CXX_COMPILER=${toolchain}/bin/x86_64-linux-android22-clang++ \
  '';

  buildPhase = ''
    # Build "main" via CMake
    cmake --build . --target main

    # Build "wrapper" exactly like ExternalProject_Add
    cc -O3 -Wall \
      -o wrapper \
      wrapper.c cmdline.c
  '';

  installPhase = ''
    mkdir -p $out/bin
    # Wrapper (Linux-hosted launcher)
    cp wrapper $out/bin/

    # patchelf --set-interpreter ${rootfs}/rootfs/system/bin/linker64 "$out/bin/main"

    # Optional helper script
    makeWrapper $out/bin/wrapper $out/bin/run-wrapper \
      --set MAIN_EXECUTABLE "$out/bin/main" \
      --set MAIN_ROOTFS ${rootfs}/rootfs
  '';

  meta = {
    description = "Android userspace main + Linux wrapper using chroot and bionic";
    platforms = [ "x86_64-linux" ];
  };
}
