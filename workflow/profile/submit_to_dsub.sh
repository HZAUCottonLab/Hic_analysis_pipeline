#!/usr/bin/env bash
# HiC Analysis Pipeline
# Time: 2026-04-24
# Purpose: Master submission script for Snakemake HPC via dsub
#
# Architecture:
# - conda hic_env: bowtie2, perl, bio tools (HiC-Pro dependencies)
# - /share/home/yjwang25/miniconda3/bin/snakemake: snakemake 8.30.0
#
# This submits the entire snakemake workflow as ONE dsub job.
# Snakemake runs on the compute node and manages individual rules.

set -euo pipefail

WORKDIR="/share/home/yjwang25/HiC_analysis_pipeline"
CONDA_ROOT="/share/home/yjwang25/miniconda3"

cd "${WORKDIR}"

# Create log directories
mkdir -p logs/dsub logs/hicpro logs/cooler logs/genome logs/compartment logs/tad logs/loop logs/apa

echo "[$(date)] Submitting snakemake pipeline to dsub..."

# Build the command to run on the compute node
# Strategy: activate hic_env (for bowtie2, perl) + use snakemake from miniconda3/bin
SNAKEMAKE_BIN="${CONDA_ROOT}/bin/snakemake"
SNAKEMAKE_CMD="\
source '${CONDA_ROOT}/etc/profile.d/conda.sh' && \
conda activate hic_env && \
${SNAKEMAKE_BIN} \
    --mode default \
    -s Snakefile \
    --configfile config/config.yaml \
    --rerun-incomplete \
    --keep-going \
    --latency-wait 600"

# Submit to dsub
# -T 7200: 2 hour timeout (bowtie2-build on 2.3GB genome takes ~10-30 min)
JOB_MSG=$(dsub \
    -n "hic_snakemake_master" \
    -aa \
    -q x86 \
    -R "cpu=36" \
    -T 7200 \
    -o "logs/dsub/master.%J.out" \
    -e "logs/dsub/master.%J.err" \
    bash -c "${SNAKEMAKE_CMD}"
)

# Parse job ID
if [[ "$JOB_MSG" =~ \<([0-9]+)\> ]]; then
    JOB_ID="${BASH_REMATCH[1]}"
else
    echo "WARNING: Could not parse job ID from: ${JOB_MSG}"
    JOB_ID="${JOB_MSG}"
fi

echo "[$(date)] Submitted successfully."
echo "Job ID: ${JOB_ID}"
echo ""
echo "Monitor with: dsub --watch ${JOB_ID}"
echo "Check logs in: logs/dsub/master.*.out"
