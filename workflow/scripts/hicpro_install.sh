#!/usr/bin/env bash
# =============================================================================
# HiC-Pro Download and Compile Script
# Called by setup.sh --hicpro
# Must be run inside activated hic_env conda environment
# =============================================================================

set -euo pipefail

HICPRO_VERSION="${1:?ERROR: version is required}"
HICPRO_INSTALL_PATH="${2:?ERROR: install_path is required}"
MARKER_FILE="${3:-.markers/.hicpro.installed}"

VERSION_NUM="${HICPRO_VERSION#v}"
TARBALL="HiC-Pro-$VERSION_NUM.tar.gz"
# make install copies source dir into INSTALL_DIR, so binary ends up at:
#   INSTALL_DIR/HiC-Pro-VERSION_NUM/bin/HiC-Pro
INSTALL_DIR="$HICPRO_INSTALL_PATH/HiC-Pro-$HICPRO_VERSION"

echo "[hicpro_install] Version: $HICPRO_VERSION"
echo "[hicpro_install] Install path: $INSTALL_DIR"

# Skip if already installed
INSTALLED_HICPRO="$INSTALL_DIR/HiC-Pro-$VERSION_NUM/bin/HiC-Pro"
if [ -f "$INSTALLED_HICPRO" ]; then
    echo "[hicpro_install] HiC-Pro already installed. Skipping."

    # Still ensure symlink exists in hic_env bin
    ENV_BIN="$(dirname "$(dirname "$(which python3)")")/bin/HiC-Pro"
    if [ ! -e "$ENV_BIN" ]; then
        ln -s "$(realpath "$INSTALLED_HICPRO")" "$ENV_BIN"
        echo "[hicpro_install] Created symlink: $ENV_BIN"
    fi

    touch "$MARKER_FILE"
    exit 0
fi

mkdir -p "$HICPRO_INSTALL_PATH"
cd "$HICPRO_INSTALL_PATH"

# Download source tarball if not present
if [ ! -f "$TARBALL" ]; then
    echo "[hicpro_install] Downloading HiC-Pro $HICPRO_VERSION from GitHub..."
    wget -q "https://github.com/nservant/HiC-Pro/archive/refs/tags/$HICPRO_VERSION.tar.gz" \
        -O "$TARBALL" \
        || { echo "[hicpro_install] Download failed!" >&2; exit 1; }
else
    echo "[hicpro_install] Using existing tarball: $TARBALL"
fi

# Extract
echo "[hicpro_install] Extracting source..."
rm -rf "HiC-Pro-$VERSION_NUM"
tar -xzf "$TARBALL"

# Configure and install
echo "[hicpro_install] Compiling HiC-Pro..."
cd "HiC-Pro-$VERSION_NUM"

BOWTIE2_PATH=$(dirname "$(which bowtie2)")
SAMTOOLS_PATH=$(dirname "$(which samtools)")
R_PATH=$(dirname "$(dirname "$(which R)")")
PYTHON_BIN=$(dirname "$(dirname "$(which python3)")")

echo "[hicpro_install] Detected paths:"
echo "  BOWTIE2_PATH: $BOWTIE2_PATH"
echo "  SAMTOOLS_PATH: $SAMTOOLS_PATH"
echo "  R_PATH: $R_PATH"
echo "  PYTHON_BIN: $PYTHON_BIN"

# Write config-install.txt (must use actual tabs for Makefile syntax)
printf 'PREFIX\t\t%s\nBOWTIE2_PATH\t%s\nSAMTOOLS_PATH\t%s\nR_PATH\t\t%s\nPYTHON_PATH\t%s\n' \
    "$INSTALL_DIR" "$BOWTIE2_PATH" "$SAMTOOLS_PATH" "$R_PATH" "$PYTHON_BIN" \
    > config-install.txt

# Generate config-system.txt directly (install_dependencies.sh fails under conda run)
# because it uses conda-unaware python checks. We replicate its logic here.
mkdir -p "$INSTALL_DIR"
cat > config-system.txt << EOF
#######################################################################
## HiC-Pro - System settings
#######################################################################
#######################################################################
## Required Software - Specified the DIRECTORY name of the executables
#######################################################################
R_PATH = $(which R | xargs dirname)
BOWTIE2_PATH = $BOWTIE2_PATH
SAMTOOLS_PATH = $SAMTOOLS_PATH
PYTHON_PATH = $PYTHON_BIN
INSTALL_PATH = $INSTALL_DIR
SCRIPTS = $INSTALL_DIR/scripts
SOURCES = $INSTALL_DIR/scripts/src
ANNOT_DIR = $INSTALL_DIR/annotation
CLUSTER_SCRIPT = $INSTALL_DIR/scripts/make_torque_script.sh
EOF

# Compile and install
make install

# Verify installation (binary is at HiC-Pro-VERSION_NUM/bin/, not HiC-Pro-v3.1.0/bin/)
INSTALLED_HICPRO="$INSTALL_DIR/HiC-Pro-$VERSION_NUM/bin/HiC-Pro"

# Verify installation
if [ ! -f "$INSTALLED_HICPRO" ]; then
    echo "[hicpro_install] ERROR: HiC-Pro binary not found at $INSTALLED_HICPRO" >&2
    exit 1
fi

# Create marker
mkdir -p "$(dirname "$MARKER_FILE")"
cat > "$MARKER_FILE" << EOF
# setup.sh | $(date -Iseconds) | hicpro
HICPRO_VERSION=$HICPRO_VERSION
HICPRO_INSTALL_PATH=$HICPRO_INSTALL_PATH
INSTALL_DIR=$INSTALL_DIR
CREATED=$(date -Iseconds)
EOF

# Create symlink in hic_env bin so 'HiC-Pro' is callable after 'conda activate hic_env'
ENV_BIN="$(dirname "$(dirname "$(which python3)")")/bin/HiC-Pro"
if [ -f "$INSTALLED_HICPRO" ]; then
    if [ -L "$ENV_BIN" ]; then
        # Fix broken symlink if it points to wrong path
        CURRENT_TARGET="$(readlink "$ENV_BIN")"
        if [ "$CURRENT_TARGET" != "$INSTALLED_HICPRO" ]; then
            rm "$ENV_BIN"
            ln -s "$(realpath "$INSTALLED_HICPRO")" "$ENV_BIN"
            echo "[hicpro_install] Fixed symlink: $ENV_BIN -> $(realpath "$INSTALLED_HICPRO")"
        fi
    elif [ ! -e "$ENV_BIN" ]; then
        ln -s "$(realpath "$INSTALLED_HICPRO")" "$ENV_BIN"
        echo "[hicpro_install] Created symlink: $ENV_BIN"
    fi
fi

echo "[hicpro_install] SUCCESS: HiC-Pro installed at $INSTALLED_HICPRO"
