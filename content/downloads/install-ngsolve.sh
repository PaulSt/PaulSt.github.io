#!/bin/bash
# Run with bash install-ngsolve.sh for the single-node example.
# Pass mpi to build with Open MPI, MUMPS, HYPRE and the PETSc Python bindings.
set -e

BASEDIR=$(realpath -m -- "${BASEDIR:-$HOME}")
release=v6.2.2204
variant=${1:-serial}

# Load the modules for this build.
modules=(
    gcc/9.3.0
    python/3.9.0
    intel-parallel-studio/cluster.2020.4
)
case "$variant" in
    serial) mpi=OFF ;;
    mpi)
        mpi=ON
        modules+=(openmpi/gcc/64/current)
        ;;
    *)
        echo "Usage: bash install-ngsolve.sh [serial|mpi]" >&2
        exit 2
        ;;
esac
module load "${modules[@]}" cmake

src="$BASEDIR/src/ngsolve-$release"
name="$release-$variant"
build="$BASEDIR/build/ngsolve/$name"
prefix="$BASEDIR/packages/ngsolve/$name"
module_dir="$BASEDIR/modules/ngsolve"
mkdir -p "$BASEDIR/src" "$module_dir"

# Fetch the NGSolve sources.
if [[ ! -d "$src" ]]; then
    git clone --branch "$release" --depth 1 https://github.com/NGSolve/ngsolve.git "$src"
fi
if [[ $(git -C "$src" describe --tags --always --dirty) != "$release" ]]; then
    echo "Expected a clean checkout of $release in $src" >&2
    exit 1
fi
git -C "$src" submodule update --init --recursive

# Use the install layout of the Python interpreter loaded above.
python_dir=$(python3 -c "from distutils.sysconfig import get_python_lib; print(get_python_lib(1, 0, ''))")
export PYTHONPATH="$prefix/$python_dir${PYTHONPATH:+:$PYTHONPATH}"
if [[ $mpi == ON ]]; then
    python3 -m pip install --target "$prefix/$python_dir" mpi4py petsc petsc4py
fi

# Configure the build.
CC=gcc CXX=g++ cmake -S "$src" -B "$build" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$prefix" \
    -DPYTHON_EXECUTABLE="$(command -v python3)" \
    -DUSE_GUI=OFF \
    -DUSE_NATIVE_ARCH=OFF \
    -DUSE_UMFPACK=ON \
    -DUSE_MKL=ON -DMKL_ROOT="${MKLROOT:?Load the Intel MKL module}" \
    -DMKL_SDL=OFF \
    -DUSE_MPI="$mpi" \
    -DUSE_MUMPS="$mpi" \
    -DUSE_HYPRE="$mpi"

# Build and install.
cmake --build "$build" --parallel "${SLURM_CPUS_PER_TASK:-1}" --target install

# Register the installed package as a module.
cat > "$module_dir/$name" <<MODULE
#%Module1.0################################################# -*- tcl -*-
#
# GWDG Cluster gwdu10X

proc ModulesHelp { } {
    puts stderr "\tSets up environment for NGSolve"
}

module-whatis "NGSolve $release ($variant)"

$(printf 'prereq        %s\n' "${modules[@]}")
conflict      ngsolve

set           base              {$prefix}
setenv        NETGENDIR         \$base/bin
setenv        NETGEN_DIR        \$base/bin
prepend-path  PATH              \$base/bin
prepend-path  INCLUDE_PATH      \$base/include
prepend-path  CMAKE_PREFIX_PATH \$base
prepend-path  LD_LIBRARY_PATH   \$base/lib
prepend-path  PYTHONPATH        \$base/$python_dir
MODULE

ln -sfn "$name" "$module_dir/$variant"
