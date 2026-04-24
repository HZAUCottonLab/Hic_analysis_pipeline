#!/usr/bin/env bash
# properties = {properties}
#
# Jobscript for cluster-generic executor on HZAU HPC.
# Snakemake replaces {properties} and {exec_job} at submit time.

set -euo pipefail

# Activate conda environment on compute node
if [ -f /share/home/yjwang25/miniconda3/etc/profile.d/conda.sh ]; then
    . /share/home/yjwang25/miniconda3/etc/profile.d/conda.sh
    conda activate hic_env
fi

# Execute the rule's shell command
{exec_job}
