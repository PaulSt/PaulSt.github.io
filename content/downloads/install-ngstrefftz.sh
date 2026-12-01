#!/bin/bash
# Build the NGSTrefftz v0.1.2 add-on against the Göttingen NGSolve module.
set -e

BASEDIR=$(realpath -m -- "${BASEDIR:-$HOME}")
release=v0.1.2
name="$release-serial"
src="$BASEDIR/src/ngstrefftz-$release"
build="$BASEDIR/build/ngstrefftz/$name"
prefix="$BASEDIR/packages/ngstrefftz/$name"
module_dir="$BASEDIR/modules/ngstrefftz"
mkdir -p "$BASEDIR/src" "$module_dir"

# Register the local modules directory and load the build dependencies.
module use "$BASEDIR/modules"
modules=(
    gcc/9.3.0
    python/3.9.0
    intel-parallel-studio/cluster.2020.4
    ngsolve/serial
)
module load "${modules[@]}" cmake

# Fetch the NGSTrefftz sources.
if [[ ! -d "$src" ]]; then
    git clone --branch "$release" --depth 1 https://github.com/PaulSt/NGSTrefftz.git "$src"
fi
if [[ $(git -C "$src" describe --tags --always --dirty) != "$release" ]]; then
    echo "Expected a clean checkout of $release in $src" >&2
    exit 1
fi
git -C "$src" submodule update --init --recursive

# Configure the build. In v0.1.2 the CMake project is in src/.
CC=gcc CXX=g++ cmake -S "$src/src" -B "$build" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$prefix"

# Build and install.
cmake --build "$build" --parallel "${SLURM_CPUS_PER_TASK:-1}" --target install

# Register the installed package as a module.
python_dir=$(python3 -c 'from netgen.config import NG_INSTALL_DIR_PYTHON; print(NG_INSTALL_DIR_PYTHON)')
cat > "$module_dir/$name" <<MODULE
#%Module1.0################################################# -*- tcl -*-
#
# GWDG Cluster gwdu10X

proc ModulesHelp { } {
    puts stderr "\tSets up environment for NGSTrefftz"
}

module-whatis "NGSTrefftz $release (shared memory)"

$(printf 'prereq        %s\n' "${modules[@]}")
conflict      ngstrefftz

set           base              {$prefix}
prepend-path  PYTHONPATH        \$base/$python_dir
MODULE

ln -sfn "$name" "$module_dir/serial"
