#!/bin/zsh
# Builds third_party/llama.cpp into runtime/llama.xcframework for Apple Watch, its simulator and this Mac.
# Uses clang directly, so CMake isn't needed. CPU only.
#
# arm64_32 is built for the S6 chip. Its dot-product instructions matter for quantized models, and
# the default watch target leaves them off. Series 4, 5 and the first SE lack them and can't run this build.
set -euo pipefail
ROOT=${0:A:h:h}; SRC=$ROOT/third_party/llama.cpp; OUT=$ROOT/runtime; WORK=$OUT/.build-llama
COMMIT=$(git -C $SRC rev-parse --short HEAD)
rm -rf $WORK $OUT/llama.xcframework; mkdir -p $WORK/gen $WORK/include

version() { sed -nE "s/^set\($2 +([0-9]+)\)/\1/p" $1; }
gm=$(version $SRC/ggml/CMakeLists.txt GGML_VERSION_MAJOR); gn=$(version $SRC/ggml/CMakeLists.txt GGML_VERSION_MINOR); gp=$(version $SRC/ggml/CMakeLists.txt GGML_VERSION_PATCH)
sed -e "s/@GGML_VERSION@/$gm.$gn.$gp/" -e "s/@GGML_BUILD_COMMIT@/$COMMIT/" -e "s/@GGML_VERSION_MAJOR@/$gm/" -e "s/@GGML_VERSION_MINOR@/$gn/" \
    -e "s/@GGML_VERSION_PATCH@/$gp/" $SRC/ggml/src/ggml-version.h.in > $WORK/gen/ggml-version.h
sed -e "s/@LLAMA_VERSION@/$(git -C $SRC describe --tags --always)/" -e "s/@LLAMA_BUILD_COMMIT@/$COMMIT/" $SRC/src/llama-version.h.in > $WORK/gen/llama-version.h

cp $SRC/include/llama.h $SRC/ggml/include/{ggml,ggml-cpu,ggml-backend,ggml-alloc,ggml-opt,gguf}.h $WORK/include/
print 'module LlamaC { header "llama.h" link "c++" export * }' > $WORK/include/module.modulemap

cd $SRC
SOURCES=(src/*.cpp src/models/*.cpp ggml/src/{ggml,ggml-alloc,ggml-quants}.c ggml/src/{ggml,ggml-backend,ggml-backend-meta,ggml-backend-dl,ggml-backend-reg,ggml-opt,ggml-threading,gguf}.cpp
         ggml/src/ggml-cpu/*.c ggml/src/ggml-cpu/*.cpp ggml/src/ggml-cpu/{amx,tiled}/*.cpp ggml/src/ggml-cpu/arch/arm/{quants.c,repack.cpp})

build() { # name sdk target cpu
    local dir=$WORK/$1; mkdir -p $dir
    local flags="-target $3 -mcpu=$4 -isysroot $(xcrun --sdk $2 --show-sdk-path) -O3 -DNDEBUG -D_DARWIN_C_SOURCE -DGGML_USE_CPU -DGGML_SCHED_MAX_COPIES=1 \
        -DGGML_USE_CPU_REPACK -I$WORK/gen -Iinclude -Isrc -Iggml/include -Iggml/src -Iggml/src/ggml-cpu -w"
    cat > $dir/compile <<SCRIPT
#!/bin/zsh
o=$dir/\${1//\//_}.o
if [[ \$1 == *.c ]]; then xcrun clang -std=c11 $flags -c \$1 -o \$o; else xcrun clang++ -std=c++17 -fvisibility-inlines-hidden $flags -c \$1 -o \$o; fi
SCRIPT
    chmod +x $dir/compile
    print -l $SOURCES | xargs -n 1 -P 10 $dir/compile
    xcrun libtool -static -no_warning_for_no_symbols -o $dir/libllama.a $dir/*.o
    print "built $1"
}
build watch32 watchos arm64_32-apple-watchos10.0 apple-s6
build watch64 watchos arm64-apple-watchos26.0 apple-s9
build sim watchsimulator arm64-apple-watchos10.0-simulator apple-m1
build mac macosx arm64-apple-macos14.0 apple-m1
mkdir -p $WORK/watch; lipo -create $WORK/watch32/libllama.a $WORK/watch64/libllama.a -output $WORK/watch/libllama.a
xcodebuild -create-xcframework $(for p in watch sim mac; do print -- -library $WORK/$p/libllama.a -headers $WORK/include; done) -output $OUT/llama.xcframework
print "llama.cpp $COMMIT, SDK $(xcrun --sdk watchos --show-sdk-version)" > $OUT/llama.xcframework/BUILD.txt
