#!/usr/bin/env bash
# =============================================================================
# cworld-dekker Installation Script
# Fetches from GitHub (via git archive), falls back to copying from xhhuang24
# if network is unavailable, then builds the Perl module locally.
# Sets PERL5LIB so perl scripts can find the cworld::dekker module.
# Called by setup.sh --cworld.
#
# NOTE: Python dependencies (numpy, scipy, etc.) come from hic_env.
# This script only handles the cworld-dekker source and Perl module.
# =============================================================================

set -euo pipefail

CWORLD_VERSION="${1:?ERROR: version is required}"
CWORLD_INSTALL_PATH="${2:?ERROR: install_path is required}"
MARKER_FILE="${3:-.markers/.cworld.installed}"

# Resolve marker to absolute path early (before any cd inside the script)
if [[ "$MARKER_FILE" != /* ]]; then
    MARKER_FILE="$(pwd)/$MARKER_FILE"
fi

CWORLD_DIR="$CWORLD_INSTALL_PATH/cworld-dekker"
PERL5LIB_DIR="$CWORLD_INSTALL_PATH"

echo "[cworld_install] Version: $CWORLD_VERSION"
echo "[cworld_install] Install path: $CWORLD_DIR"

# Skip if already installed (source + built perl module)
if [ -f "$CWORLD_DIR/scripts/perl/matrix2loess.pl" ] && \
   [ -d "$CWORLD_DIR/blib/lib/cworld" ]; then
    echo "[cworld_install] cworld-dekker already fully installed. Skipping."
    touch "$MARKER_FILE"
    exit 0
fi

mkdir -p "$CWORLD_INSTALL_PATH"
cd "$CWORLD_INSTALL_PATH"

# ---- Try to fetch from GitHub first ----
fetch_from_github() {
    echo "[cworld_install] Fetching cworld-dekker from GitHub..."
    if [ -d "cworld-dekker" ]; then
        echo "[cworld_install] cworld-dekker directory exists. Pulling latest..."
        cd cworld-dekker
        if git rev-parse --git-dir &>/dev/null; then
            if ! git pull origin master 2>/dev/null; then
                echo "[cworld_install] git pull failed. Keeping existing files."
            fi
        fi
        cd ..
    else
        # Try git clone (git protocol)
        if command -v git &>/dev/null; then
            echo "[cworld_install] Attempting git clone..."
            if git clone --depth 1 https://github.com/dekkerlab/cworld-dekker.git cworld-dekker 2>&1; then
                echo "[cworld_install] Git clone succeeded."
                return 0
            fi
            echo "[cworld_install] Git clone failed. Trying GitHub API tarball..."
        fi

        # Try GitHub API tarball (authenticated/unauthenticated)
        local tarball_url="https://api.github.com/repos/dekkerlab/cworld-dekker/tarball/${CWORLD_VERSION}"
        echo "[cworld_install] Downloading tarball from: $tarball_url"
        if curl -s --connect-timeout 15 --max-time 120 \
            -L "$tarball_url" -o cworld-dekker.tar.gz 2>/dev/null && \
            [ -s cworld-dekker.tar.gz ]; then
            echo "[cworld_install] Extracting tarball..."
            tar -xzf cworld-dekker.tar.gz
            local extracted_dir
            extracted_dir=$(tar -tzf cworld-dekker.tar.gz 2>/dev/null | head -1 | cut -d'/' -f1)
            if [ -n "$extracted_dir" ] && [ -d "$extracted_dir" ]; then
                rm -rf cworld-dekker
                mv "$extracted_dir" cworld-dekker
                rm -f cworld-dekker.tar.gz
                echo "[cworld_install] GitHub API tarball succeeded."
                return 0
            fi
            rm -f cworld-dekker.tar.gz
        fi
        echo "[cworld_install] GitHub API tarball failed or empty."
        return 1
    fi
}

# ---- Fetch strategy: GitHub only (no xhhuang24 fallback) ----
if ! fetch_from_github; then
    echo "[cworld_install] ERROR: GitHub unreachable. Cannot install cworld-dekker." >&2
    echo "[cworld_install] Please check your network connection, or:" >&2
    echo "[cworld_install]   1. Manually clone: git clone https://github.com/dekkerlab/cworld-dekker.git $CWORLD_DIR" >&2
    echo "[cworld_install]   2. Set install_path to a directory that already contains cworld-dekker" >&2
    exit 1
fi

cd "$CWORLD_DIR"

# Verify scripts exist
if [ ! -f "scripts/perl/matrix2loess.pl" ]; then
    echo "[cworld_install] ERROR: cworld-dekker scripts not found at $CWORLD_DIR/scripts/perl/" >&2
    exit 1
fi

# ---- Build Perl module locally (no root required) ----
# Skip if already built
if [ -d "blib/lib/cworld" ]; then
    echo "[cworld_install] Perl module already built. Skipping Build."
else
    echo "[cworld_install] Building cworld Perl module..."
    if ! command -v perl &>/dev/null; then
        echo "[cworld_install] ERROR: perl is not installed. Please install perl first." >&2
        exit 1
    fi

    # Build Perl module using hic_env's perl (which has Module::Build)
    echo "[cworld_install] Building cworld Perl module..."

    conda run -n hic_env perl Build.PL --install_base "$CWORLD_INSTALL_PATH"
    conda run -n hic_env perl Build
    conda run -n hic_env perl Build install --install_base "$CWORLD_INSTALL_PATH"
fi

# Verify PERL5LIB path
if [ -d "$PERL5LIB_DIR/lib/perl5" ]; then
    echo "[cworld_install] Perl module installed at: $PERL5LIB_DIR/lib/perl5"
    echo "[cworld_install] Add to your environment:"
    echo "[cworld_install]   export PERL5LIB=$PERL5LIB_DIR/lib/perl5:\$PERL5LIB"
else
    echo "[cworld_install] WARNING: Expected PERL5LIB path not found at $PERL5LIB_DIR/lib/perl5"
fi

# Create marker
mkdir -p "$(dirname "$MARKER_FILE")"
cat > "$MARKER_FILE" << EOF
# setup.sh | $(date -Iseconds) | cworld
CWORLD_VERSION=$CWORLD_VERSION
CWORLD_INSTALL_PATH=$CWORLD_INSTALL_PATH
CWORLD_DIR=$CWORLD_DIR
PERL5LIB_DIR=$PERL5LIB_DIR
CREATED=$(date -Iseconds)
EOF

echo "[cworld_install] SUCCESS: cworld-dekker installed at $CWORLD_DIR"

