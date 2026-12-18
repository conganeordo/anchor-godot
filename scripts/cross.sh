#!/usr/bin/env bash
# Run from the anchor-godot root, with anchor-rust checked out beside it.
set -euo pipefail
bin=addons/anchor/bin
mkdir -p "$bin"
args=(--locked --release --manifest-path native/Cargo.toml --target-dir native/target)
case "$1" in
  android)
    : "${ANDROID_NDK_HOME:?set ANDROID_NDK_HOME to an installed Android NDK}"
    tools="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
    rustup target add aarch64-linux-android x86_64-linux-android
    for arch in aarch64 x86_64; do
      target="$arch-linux-android"
      abi=$arch
      if [[ $arch == aarch64 ]]; then abi=arm64-v8a; fi
      linker="${tools}/${target}24-clang"
      RUSTFLAGS="-Clinker=$linker -Clink-arg=-Wl,-z,max-page-size=16384" \
        cargo build "${args[@]}" --target "$target"
      mkdir -p "$bin/android/$abi"
      lib="$bin/android/$abi/libanchor_godot.so"
      cp "native/target/$target/release/libanchor_godot.so" "$lib"
      "$tools/llvm-readelf" --dyn-syms "$lib" | grep -w gdext_rust_init
      "$tools/llvm-readelf" -lW "$lib" | awk '$1=="LOAD" {n++; if ($NF!="0x4000" && $NF!="0x10000") exit 1} END{if(!n)exit 1}'
    done
    ;;
  ios)
    export IPHONEOS_DEPLOYMENT_TARGET=14.0
    rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
    for target in aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios; do
      cargo rustc "${args[@]}" --lib --crate-type staticlib --target "$target"
    done
    mkdir -p native/target/sim
    dev=native/target/aarch64-apple-ios/release/libanchor_godot.a
    sim=native/target/sim/libanchor_godot.a
    lipo -create native/target/{aarch64-apple-ios-sim,x86_64-apple-ios}/release/libanchor_godot.a -output "$sim"
    lipo "$sim" -verify_arch arm64 x86_64
    lipo "$dev" -verify_arch arm64
    xcodebuild -create-xcframework -library "$dev" -library "$sim" -output "$bin/AnchorCore.xcframework"
    plutil -lint "$bin/AnchorCore.xcframework/Info.plist"
    # Require the initialization symbol to survive real device and simulator links.
    for target in arm64-apple-ios14.0 arm64-apple-ios14.0-simulator x86_64-apple-ios14.0-simulator; do
      sdk=iphoneos
      archive=$dev
      if [[ $target == *simulator ]]; then sdk=iphonesimulator; archive=$sim; fi
      xcrun --sdk "$sdk" clang -target "$target" -Wl,-u,_gdext_rust_init -framework Security -framework Foundation \
        -x c - -x none "$archive" -o "native/target/check-$target" <<< 'int main(void){return 0;}'
      nm -gU "native/target/check-$target" | grep -w _gdext_rust_init
    done
    ;;
  web)
    args=(--locked --release --manifest-path native/web/Cargo.toml --target-dir native/target)
    target=wasm32-unknown-emscripten
    flags="-Clink-args=-sSIDE_MODULE=2 -Cpanic=abort -Zdefault-visibility=hidden -Zlink-native-libraries=no"
    for mode in single threads; do
      extra=""
      suffix=""
      features=web-single
      if [[ $mode == threads ]]; then
        extra="-Clink-args=-pthread -Ctarget-feature=+atomics"
        suffix=.threads
        features=web
      fi
      RUSTFLAGS="$flags $extra" cargo build "${args[@]}" -Zbuild-std=std,panic_abort --target "$target" --features "$features"
      cp "native/target/$target/release/anchor_godot.wasm" "$bin/anchor_godot$suffix.wasm"
    done
    ;;
  *) exit 2 ;;
esac
