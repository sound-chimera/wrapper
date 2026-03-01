{
  pkgs,
  androidPkgs,
  ...
}:

let
  # Android NDK r23b (matches your project)

  androidNdk = androidPkgs.ndk-bundle;
  cmake = androidPkgs.cmake;

  ndkRoot = "${androidNdk}/libexec/android-sdk/ndk-bundle";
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
    # clang
  ];

  dontStrip = true;
  dontAutoPatchelf = true;
  dontPatchELF = true;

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
      -o wrapper-unwrapped \
      wrapper.c cmdline.c
  '';

  installPhase = ''
    mkdir -p "$out/rootfs/system/bin"
    mkdir -p "$out/bin"
    mkdir -p "$out/rootfs/data"
    mkdir -p "$out/rootfs/proc"
    mkdir -p "$out/rootfs/dev/fd"

    # install wrapper (HOST binary)
    install -m555 wrapper-unwrapped $out/bin/wrapper-unwrapped

    # install android binary
    install -m555 $out/bin/main $out/rootfs/system/bin/main

    # vendor rootfs
    cp -r ${rootfs}/rootfs/system/lib64 $out/rootfs/system/
    cp ${rootfs}/rootfs/system/bin/linker64 $out/rootfs/system/bin/

    makeWrapper $out/bin/wrapper-unwrapped $out/bin/wrapper \
      --set MAIN_EXECUTABLE "/system/bin/main" \
      --set MAIN_ROOTFS "$out/rootfs"
  '';

  meta = {
    description = "Android userspace main + Linux wrapper using chroot and bionic";
    platforms = [ "x86_64-linux" ];
  };
}
