#!/usr/bin/env bash
# =============================================================================
# Hi-C Analysis Pipeline - Environment Setup
# Separates environment preparation from Snakemake pipeline execution
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Default values
ACTION_ENV=false
ACTION_HICPRO=false
ACTION_CWORLD=false
ACTION_CHECK=false
ACTION_FORCE=false
OUTPUT_PREFIX=""

# Parse arguments
usage() {
    cat << 'EOF'
Usage: setup.sh [OPTIONS]

Environment setup for Hi-C Analysis Pipeline.
Separates environment preparation from Snakemake pipeline execution.

OPTIONS:
  --env           Create conda environment (hic_env) and install cluster-generic plugin to base
  --hicpro        Download and compile HiC-Pro
  --cworld        Clone and install cworld-dekker (A/B compartment analysis)
  --all           Run all setup steps (equivalent to --env --hicpro --cworld)
  --check         Pre-flight check only (conda/wget/make availability)
  --force         Re-run even if markers exist (overwrite)
  --prefix PATH   Install software to a custom location (default: ./biosoft/)
  -h, --help      Show this help message

EXAMPLES:
  ./setup.sh --check              # Check prerequisites only
  ./setup.sh --all                # Full setup (conda env + software to ./biosoft/)
  ./setup.sh --env                # Only create conda environments
  ./setup.sh --all --prefix /data/hic_work  # Install to /data/hic_work/biosoft/

NOTE: Default install location is ./biosoft/ (relative to pipeline directory).
      All paths in config.yaml are relative to the Snakefile directory.

EOF
    exit 0
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --env)       ACTION_ENV=true; shift ;;
        --hicpro)    ACTION_HICPRO=true; shift ;;
        --cworld)    ACTION_CWORLD=true; shift ;;
        --all)       ACTION_ENV=true; ACTION_HICPRO=true; ACTION_CWORLD=true; shift ;;
        --check)     ACTION_CHECK=true; shift ;;
        --force)     ACTION_FORCE=true; shift ;;
        --prefix)    OUTPUT_PREFIX="${2:?ERROR: --prefix requires a path argument}"; shift 2 ;;
        -h|--help)   usage ;;
        *)           echo "Unknown option: $1" >&2; usage ;;
    esac
done

# =============================================================================
# Pre-flight check
# =============================================================================

check_prerequisites() {
    echo "[setup] Running pre-flight checks..."

    local missing=0

    # Use centralized conda activation (arch-validated)
    local SCRIPT_DIR_CHECK
    SCRIPT_DIR_CHECK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    # shellcheck source=lib/conda_utils.sh
    source "$SCRIPT_DIR_CHECK/lib/conda_utils.sh" || true
    if ! activate_conda 2>/dev/null; then
        # Fall back to PATH-based conda detection
        if ! command -v conda &>/dev/null; then
            echo "[setup] ERROR: conda not found" >&2
            missing=1
        fi
    fi

    # Check wget
    if ! command -v wget &>/dev/null; then
        echo "[setup] ERROR: wget not found" >&2
        missing=1
    fi

    # Check make
    if ! command -v make &>/dev/null; then
        echo "[setup] ERROR: make not found" >&2
        missing=1
    fi

    if [ $missing -eq 1 ]; then
        echo "[setup] Pre-flight check FAILED" >&2
        return 1
    fi

    echo "[setup] Pre-flight check PASSED"
    return 0
}

# =============================================================================
# Step: Create conda environments
# =============================================================================

setup_conda_envs() {
    echo "[setup] Setting up conda environments..."

    # Use centralized conda activation (arch-validated)
    source "$(dirname "$0")/lib/conda_utils.sh"
    activate_conda

    # Prefer mamba if available (faster and more reliable for complex environments)
    if command -v mamba &>/dev/null; then
        CONDA_CMD="mamba"
        echo "[setup] Using mamba for faster dependency resolution."
    else
        CONDA_CMD="conda"
        echo "[setup] Using conda (install mamba for faster setup)."
    fi

    mkdir -p .markers

    # hic_env
    HIC_ENV_MARKER=".markers/.hic_env.created"
    if [ -f "$HIC_ENV_MARKER" ] && [ "$ACTION_FORCE" = false ]; then
        # Detect Python version changes in hic_env.yaml → force recreate if needed
        EXPECTED_PYTHON=$(grep -m1 '^  - python=' environments/hic_env.yaml | awk '{print $3}')
        MARKER_PYTHON=$(grep '^EXPECTED_PYTHON=' "$HIC_ENV_MARKER" 2>/dev/null | cut -d= -f2)
        if [ -n "$EXPECTED_PYTHON" ] && [ "$MARKER_PYTHON" != "$EXPECTED_PYTHON" ]; then
            echo "[setup] Python version changed in hic_env.yaml ($MARKER_PYTHON → $EXPECTED_PYTHON)."
            echo "[setup] Force recreating conda environment..."
            ACTION_FORCE=true
        else
            echo "[setup] Conda environment 'hic_env' already created (marker exists). Skipping."
        fi
    fi
    if [ "$ACTION_FORCE" = true ]; then
        if conda env list | grep -q "^hic_env "; then
            echo "[setup] Removing existing 'hic_env' environment..."
            conda env remove -n hic_env -y
        fi
    fi
    if ! conda env list | grep -q "^hic_env "; then
        echo "[setup] Creating conda environment: hic_env..."
        $CONDA_CMD env create -f environments/hic_env.yaml -y
    else
        echo "[setup] Conda environment 'hic_env' already exists. Updating..."
        $CONDA_CMD env update -f environments/hic_env.yaml
    fi
    EXPECTED_PYTHON=$(grep -m1 '^  - python=' environments/hic_env.yaml | awk '{print $3}')
    cat > "$HIC_ENV_MARKER" << EOF
# setup.sh | $(date -Iseconds) | hic_env
ENV_NAME=hic_env
EXPECTED_PYTHON=${EXPECTED_PYTHON:-unknown}
CREATED=$(date -Iseconds)
EOF
    echo "[setup] 'hic_env' conda environment ready (Python $EXPECTED_PYTHON)."

    # cworld-dekker Python dependencies are provided by hic_env (numpy, scipy, h5py).
    # No separate cworld_py2 conda env is needed — cworld's Perl module is built
    # locally via cworld_install.sh (system perl), and Python scripts run under
    # hic_env. The environments/cworld_py2.yaml is kept as historical reference only.
    echo "[setup] NOTE: cworld Python deps are satisfied by 'hic_env'. Skipping cworld_py2."

    echo "[setup] Conda environments ready."
}

# =============================================================================
# Step: Install snakemake and cluster-generic plugin to base environment
# =============================================================================

setup_cluster_plugin() {
    echo "[setup] Setting up snakemake and cluster-generic plugin..."

    # Use centralized conda activation (arch-validated)
    source "$(dirname "$0")/lib/conda_utils.sh"
    activate_conda
    conda activate base

    local MARKER=".markers/.cluster_plugin.installed"
    if [ -f "$MARKER" ] && [ "$ACTION_FORCE" = false ]; then
        echo "[setup] snakemake cluster-generic plugin already installed (marker exists). Skipping."
        return 0
    fi

    # Check existing snakemake version
    local SMK_VERSION
    SMK_VERSION=$(snakemake --version 2>/dev/null || echo "0")
    echo "[setup] Detected snakemake version: $SMK_VERSION"

    # Require Snakemake >= 8.0
    if [[ "$SMK_VERSION" == "0" ]]; then
        echo "[setup] snakemake not found in base. Installing snakemake..."
        pip install "snakemake>=8.0"
    else
        local major minor
        major=$(echo "$SMK_VERSION" | cut -d. -f1)
        minor=$(echo "$SMK_VERSION" | cut -d. -f2)
        if [ "$major" -lt 8 ] || { [ "$major" -eq 8 ] && [ "$minor" -lt 30 ]; }; then
            echo "[setup] snakemake version $SMK_VERSION is older than required 8.30.0. Upgrading..."
            pip install "snakemake>=8.30"
        else
            echo "[setup] snakemake $SMK_VERSION is already >= 8.30. Skipping."
        fi
    fi

    echo "[setup] Installing snakemake-executor-plugin-cluster-generic to base..."
    pip install snakemake-executor-plugin-cluster-generic

    # Verify plugin is loadable
    if snakemake --help 2>&1 | grep -q "cluster-generic"; then
        echo "[setup] cluster-generic executor confirmed in snakemake --help."
    else
        echo "[setup] WARNING: cluster-generic not confirmed. Verify plugin installation manually." >&2
    fi

    cat > "$MARKER" << EOF
# setup.sh | $(date -Iseconds) | cluster-generic plugin
PLUGIN=snakemake-executor-plugin-cluster-generic
SNK_VERSION=$(snakemake --version 2>/dev/null)
INSTALLED=$(date -Iseconds)
EOF
    echo "[setup] snakemake and cluster-generic plugin ready."
}

setup_hicpro() {
    echo "[setup] Setting up HiC-Pro..."

    # Use centralized conda activation (arch-validated)
    source "$(dirname "$0")/lib/conda_utils.sh"
    activate_conda

    MARKER=".markers/.hicpro.installed"
    if [ -f "$MARKER" ] && [ "$ACTION_FORCE" = false ]; then
        echo "[setup] HiC-Pro already installed (marker exists). Skipping."
        return 0
    fi

    # Require hic_env conda environment first
    if ! conda env list | grep -q "^hic_env "; then
        echo "[setup] ERROR: conda environment 'hic_env' not found. Run './setup.sh --env' first." >&2
        return 1
    fi

    # Install path: default to pipeline-relative biosoft/, resolved absolutely.
    # This matches Snakefile's path resolution (workflowdir / install_path).
    local DEFAULT_INSTALL="$SCRIPT_DIR/biosoft"
    local HICPRO_VERSION
    local HICPRO_INSTALL_PATH

    # Try to read from config.yaml (for version override)
    if [ -f "config/config.yaml" ]; then
        HICPRO_VERSION=$(grep "^  version:" config/config.yaml | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'")
        # If install_path in config is relative, resolve to pipeline directory
        local cfg_path=$(grep "^  install_path:" config/config.yaml | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'")
        if [[ "$cfg_path" == /* ]]; then
            HICPRO_INSTALL_PATH="$cfg_path"
        else
            HICPRO_INSTALL_PATH="$SCRIPT_DIR/$cfg_path"
        fi
    fi
    HICPRO_VERSION="${HICPRO_VERSION:-v3.1.0}"
    HICPRO_INSTALL_PATH="${HICPRO_INSTALL_PATH:-$DEFAULT_INSTALL}"

    echo "[setup] HiC-Pro version: $HICPRO_VERSION"
    echo "[setup] Install path: $HICPRO_INSTALL_PATH"

    # Run HiC-Pro install script inside hic_env
    conda run -n hic_env bash "$SCRIPT_DIR/workflow/scripts/hicpro_install.sh" \
        "$HICPRO_VERSION" \
        "$HICPRO_INSTALL_PATH" \
        "$MARKER"

    # Create symlink in hic_env bin so 'HiC-Pro' is available after 'conda activate hic_env'
    # Actual binary lives at: INSTALL_DIR/HiC-Pro-VERSION_NUM/bin/HiC-Pro
    # INSTALL_DIR = HICPRO_INSTALL_PATH/HiC-Pro-$HICPRO_VERSION
    VERSION_NUM="${HICPRO_VERSION#v}"
    INSTALLED_HICPRO="$HICPRO_INSTALL_PATH/HiC-Pro-$HICPRO_VERSION/HiC-Pro-$VERSION_NUM/bin/HiC-Pro"
    ENV_BIN="$SCRIPT_DIR/../miniconda3/envs/hic_env/bin/HiC-Pro"
    if [ -f "$INSTALLED_HICPRO" ] && [ ! -e "$ENV_BIN" ]; then
        ln -s "$INSTALLED_HICPRO" "$ENV_BIN"
        echo "[setup] Created symlink: $ENV_BIN -> $INSTALLED_HICPRO"
    elif [ -f "$INSTALLED_HICPRO" ] && [ -L "$ENV_BIN" ]; then
        # Fix broken symlink if it points to wrong path
        CURRENT_TARGET="$(readlink "$ENV_BIN")"
        if [ "$CURRENT_TARGET" != "$INSTALLED_HICPRO" ]; then
            rm "$ENV_BIN"
            ln -s "$INSTALLED_HICPRO" "$ENV_BIN"
            echo "[setup] Fixed broken symlink: $ENV_BIN -> $INSTALLED_HICPRO"
        fi
    fi

    echo "[setup] HiC-Pro ready."
}

# =============================================================================
# Step: Install cworld-dekker
# =============================================================================

setup_cworld() {
    echo "[setup] Setting up cworld-dekker..."

    # Use centralized conda activation (arch-validated)
    source "$(dirname "$0")/lib/conda_utils.sh"
    activate_conda

    MARKER="$SCRIPT_DIR/.markers/.cworld.installed"
    if [ -f "$MARKER" ] && [ "$ACTION_FORCE" = false ]; then
        echo "[setup] cworld-dekker already installed (marker exists). Skipping."
        return 0
    fi

    # Install path: default to pipeline-relative biosoft/, resolved absolutely.
    # This matches Snakefile's path resolution (workflowdir / install_path).
    local DEFAULT_INSTALL="$SCRIPT_DIR/biosoft"
    local CWORLD_INSTALL_PATH

    # Try to read from config.yaml (for path override)
    if [ -f "config/config.yaml" ]; then
        local cfg_path=$(grep "^  install_path:" config/config.yaml | grep -v "^#.*install_path:" | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'")
        if [[ -n "$cfg_path" ]]; then
            if [[ "$cfg_path" == /* ]]; then
                CWORLD_INSTALL_PATH="$cfg_path"
            else
                CWORLD_INSTALL_PATH="$SCRIPT_DIR/$cfg_path"
            fi
        fi
    fi
    CWORLD_INSTALL_PATH="${CWORLD_INSTALL_PATH:-$DEFAULT_INSTALL}"

    echo "[setup] cworld install path: $CWORLD_INSTALL_PATH"

    # Run cworld install script (uses system perl, Python deps come from hic_env)
    bash "$SCRIPT_DIR/workflow/scripts/cworld_install.sh" \
        "master" \
        "$CWORLD_INSTALL_PATH" \
        "$MARKER"

    echo "[setup] cworld-dekker ready."
}

# =============================================================================
# Step: Update config.yaml with output_prefix
# =============================================================================

setup_update_config() {
    if [ -z "$OUTPUT_PREFIX" ]; then
        echo "[setup] Using default paths (relative to pipeline directory)."
        return 0
    fi

    echo "[setup] Updating config paths with prefix: $OUTPUT_PREFIX"

    # Replace relative paths in config.yaml with user-specified prefix.
    # This enables a completely custom installation location.
    local PREFIX="$OUTPUT_PREFIX"
    local SED_SAFE_PREFIX
    SED_SAFE_PREFIX=$(printf '%s' "$PREFIX" | sed 's/[[\.*^$()+?{|\\]/\\&/g')

    # Update install_path values (hicpro, cworld)
    sed -i "s|^  install_path: \".*\"|  install_path: \"$PREFIX/biosoft\"|" config/config.yaml
    # Update cworld derived paths
    sed -i "s|perl_path: \".*\"|perl_path: \"$PREFIX/biosoft/cworld-dekker/scripts/perl\"|" config/config.yaml
    sed -i "s|python_path: \".*\"|python_path: \"$PREFIX/biosoft/cworld-dekker/scripts/python\"|" config/config.yaml
    # Update tdnetmod
    sed -i "s|script_path: \".*\"|script_path: \"$PREFIX/biosoft/3DNetMod/3dnetmod_method_v1.0_10_06_17/python3_3dnetmod\"|" config/config.yaml
    # Update genome paths
    sed -i "s|fasta: \".*\"|fasta: \"$PREFIX/genome/L128/L128.chr.fa\"|" config/config.yaml
    sed -i "s|fai: \".*\"|fai: \"$PREFIX/genome/L128/L128.chr.fa.fai\"|" config/config.yaml
    sed -i "s|sizes: \".*\"|sizes: \"$PREFIX/genome/L128/L128.chr.size\"|" config/config.yaml
    sed -i "s|gff3: \".*\"|gff3: \"$PREFIX/genome/L128/L128.final.gene.gff3\"|" config/config.yaml
    sed -i "s|bowtie2_index: \".*\"|bowtie2_index: \"$PREFIX/genome/L128/bowtie2/L128\"|" config/config.yaml
    sed -i "s|digest_bed: \".*\"|digest_bed: \"$PREFIX/genome/L128/L128_dpnii.bed\"|" config/config.yaml

    echo "[setup] config.yaml updated with prefix: $PREFIX"
    echo "[setup]   install_path: $PREFIX/biosoft"
    echo "[setup]   genome: $PREFIX/genome/L128/"
}

# =============================================================================
# Main
# =============================================================================

main() {
    echo "[setup] ============================================"
    echo "[setup] Hi-C Analysis Pipeline - Environment Setup"
    echo "[setup] ============================================"

    # Show current working directory — this is where snakemake will run
    echo "[setup] Current directory: $(pwd)"
    echo "[setup] Pipeline directory: $SCRIPT_DIR"
    echo "[setup] Default install path: $SCRIPT_DIR/biosoft"
    echo "[setup] Default output: $(pwd)/results"

    # Always run pre-flight check first
    if ! check_prerequisites; then
        echo "[setup] Aborted due to missing prerequisites." >&2
        exit 1
    fi

    # Check-only mode
    if [ "$ACTION_CHECK" = true ]; then
        echo "[setup] Check-only mode. Prerequisites are satisfied."
        exit 0
    fi

    # Update config.yaml with output_prefix (before any install steps)
    if ! setup_update_config; then
        echo "[setup] Aborted due to config update failure." >&2
        exit 1
    fi

    # Enforce order: env before hicpro
    if [ "$ACTION_HICPRO" = true ] && [ "$ACTION_ENV" = false ]; then
        echo "[setup] NOTE: --hicpro requires --env. Automatically enabling --env."
        ACTION_ENV=true
    fi
    # Enforce order: env before cworld
    if [ "$ACTION_CWORLD" = true ] && [ "$ACTION_ENV" = false ]; then
        echo "[setup] NOTE: --cworld requires --env. Automatically enabling --env."
        ACTION_ENV=true
    fi

    # Run steps
    if [ "$ACTION_ENV" = true ]; then
        setup_conda_envs
        setup_cluster_plugin
    fi

    if [ "$ACTION_HICPRO" = true ]; then
        setup_hicpro
    fi

    if [ "$ACTION_CWORLD" = true ]; then
        setup_cworld
    fi

    # Summary
    echo "[setup] ============================================"
    echo "[setup] Setup complete. Marker files:"
    ls -la .markers/ 2>/dev/null || echo "[setup] (no markers created)"
    echo "[setup] ============================================"
    echo "[setup] You can now run the Snakemake pipeline from: $(pwd)"
    echo "[setup]   snakemake -s Snakefile --configfile config/config.yaml"
}

main
