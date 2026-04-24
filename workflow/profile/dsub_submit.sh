#!/usr/bin/env bash
# =============================================================================
# dsub Submit Wrapper for Snakemake --executor cluster-generic
# Author: HiC Analysis Team
# Date: 2026-04-22
#
# Purpose: dsub submit wrapper for Snakemake --executor cluster-generic
#
# Snakemake 8.x cluster-generic passes 3 args:
#   {threads}  {rulename}  {jobscript}
# =============================================================================

set -euo pipefail

# =============================================================================
# Parse arguments
# =============================================================================

_threads="${1:?missing threads}"
_rulename="${2:?missing rulename}"
_jobscript="${3:?missing jobscript}"

# =============================================================================
# Setup environment
# =============================================================================

# Activate conda environment
if [ -f "${HOME}/miniconda3/etc/profile.d/conda.sh" ]; then
    . "${HOME}/miniconda3/etc/profile.d/conda.sh"
    conda activate hic_env
elif [ -f "/share/home/yjwang25/miniconda3/etc/profile.d/conda.sh" ]; then
    . "/share/home/yjwang25/miniconda3/etc/profile.d/conda.sh"
    conda activate hic_env
fi

# Create dsub log directory
mkdir -p logs/dsub

# =============================================================================
# Submit job via dsub
# =============================================================================

# Get project from environment or use default
DSUB_PROJECT="${DSUB_PROJECT:-myproject}"
DSUB_QUEUE="${DSUB_QUEUE:-arm}"

msg=$(
    dsub \
        --project "${DSUB_PROJECT}" \
        --name "smk_${_rulename}" \
        --dry-run false \
        --queue "${DSUB_QUEUE}" \
        -R "cpu=${_threads}" \
        -o "logs/dsub/%J.out" \
        -e "logs/dsub/%J.err" \
        --command "bash ${_jobscript}"
)

# Parse job ID from dsub output (format: <job_id>)
if [[ "$msg" =~ \<([0-9]+)\> ]]; then
    echo "${BASH_REMATCH[1]}"
else
    echo "dsub_submit: Submitted job for ${_rulename} (threads=${_threads})" >&2
    echo "${msg}"
fi
