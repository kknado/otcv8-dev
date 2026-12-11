#!/usr/bin/env bash
set -euo pipefail

# The upstream Boost.Asio code uses the pre-executor API. Build only the
# required Boost libraries and keep their headers ahead of Homebrew's Boost.
root="$PWD"
deps="$(mktemp -d "$RUNNER_TEMP/otc-deps.XXXXXX")"
cd "$deps"
fetch() {
  curl -fsSL --retry 3 "$1" -o "$2"
  echo "$3  $2" | shasum -a 256 -c -
}
fetch https://archives.boost.io/release/1.76.0/source/boost_1_76_0.tar.bz2 boost.tar.bz2 \
  f0397ba6e982c4450f27bf32a2a83292aba035b827a5623a14636ea583318c41
tar -xjf boost.tar.bz2
cd boost_1_76_0
./bootstrap.sh --with-toolset=clang --with-libraries=filesystem,system
./b2 -j3 toolset=clang cxxstd=17 define=BOOST_NO_CXX98_FUNCTION_BASE \
  link=static variant=release --layout=system stage
boost="$PWD"
cd "$deps"

# Build the GLX variant of GLEW against the same XQuartz used for rendering.
fetch https://github.com/nigels-com/glew/releases/download/glew-2.2.0/glew-2.2.0.tgz glew.tgz \
  d4fc82893cfb00109578d0a1a2337fb8ca335b3ceccf97b97e5cc7f08e4353e1
tar -xzf glew.tgz
glew="$deps/glew-2.2.0"
xcrun clang -arch arm64 -O2 -DGLEW_STATIC -DGLEW_APPLE_GLX -DGLEW_NO_GLU \
  -I"$glew/include" -I/opt/X11/include -c "$glew/src/glew.c" -o glew.o
xcrun ar rcs libGLEW.a glew.o

cd "$root"
git apply .github/ci/apple-clang.patch
sdk="$(xcrun --show-sdk-path)"
ssl="$(brew --prefix openssl@3)"
zip="$(brew --prefix libzip)"
lua="$(brew --prefix luajit)"
physfs="$(brew --prefix physfs)"
# Select the 5.1 ABI explicitly to avoid upstream's Intel-only LuaJIT linker flags.
cmake -S . -B build-arm64 -G Ninja \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PROJECT_INCLUDE="$root/.github/ci/mac-pch.cmake" \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 \
  "-DCMAKE_CXX_FLAGS=-Wno-c++11-narrowing -DBOOST_NO_CXX98_FUNCTION_BASE -DGLEW_APPLE_GLX -DGLEW_NO_GLU -I$boost -I$glew/include -I/opt/X11/include" \
  "-DCMAKE_EXE_LINKER_FLAGS=-L/opt/X11/lib" \
  -DBOOST_ROOT="$boost" -DBOOST_LIBRARYDIR="$boost/stage/lib" -DBoost_NO_SYSTEM_PATHS=ON \
  -DLUAJIT=OFF -DLUA_INCLUDE_DIR="$lua/include/luajit-2.1" -DLUA_LIBRARY="$lua/lib/libluajit-5.1.dylib" \
  -DGLEW_INCLUDE_DIR="$glew/include" -DGLEW_LIBRARY="$deps/libGLEW.a" \
  -DOPENSSL_LIBRARY="$ssl/lib/libssl.dylib" -DOPENSSL_CRYPTO_LIBRARY="$ssl/lib/libcrypto.dylib" \
  -DOPENSSL_INCLUDE_DIR="$ssl/include" -DPHYSFS_LIBRARY="$physfs/lib/libphysfs.dylib" \
  -DPHYSFS_INCLUDE_DIR="$physfs/include" -DLIBZIP_LIBRARY="$zip/lib/libzip.dylib" \
  -DLIBZIP_INCLUDE_DIR_ZIP="$zip/include" -DLIBZIP_INCLUDE_DIR_ZIPCONF="$zip/include" \
  -DZLIB_LIBRARY="$sdk/usr/lib/libz.tbd" -DZLIB_INCLUDE_DIR="$sdk/usr/include" \
  -DBZIP2_LIBRARY_RELEASE="$sdk/usr/lib/libbz2.tbd" -DBZIP2_INCLUDE_DIR="$sdk/usr/include"
cmake --build build-arm64 --parallel 3 --target otclient -- -k 0
install -m 755 build-arm64/otclient ./otclient
mkdir -p build-arm64/licenses
cp LICENSE build-arm64/licenses/OTCv8.txt
cp "$glew/LICENSE.txt" build-arm64/licenses/GLEW.txt
cp "$boost/LICENSE_1_0.txt" build-arm64/licenses/Boost.txt
