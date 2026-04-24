# =============================================================================
# Common Functions for Hi-C Analysis Pipeline
# Author: HiC Analysis Team
# Date: 2026-04-22
# =============================================================================

import pandas as pd
import yaml
from pathlib import Path

# =============================================================================
# Configuration Loading
# =============================================================================

# Load samples
SAMPLES = pd.read_csv(config["samples_file"])

# Results directory
RESULTS = Path(config.get("outdir", "results"))

# Input files root (resolved to absolute path)
INPUT_ROOT = Path(config.get("input_files", {}).get("root", "input_files"))
HIC_DIR = Path(config.get("input_files", {}).get("hic_dir", "input_files/hic"))
GENOME_DIR = Path(config.get("input_files", {}).get("genome_dir", "input_files/genome"))

# =============================================================================
# Helper Functions
# =============================================================================

def get_threads(rule_name):
    """Get thread count for a rule from config.yaml threads section.

    Args:
        rule_name: Name of the rule

    Returns:
        int: Number of threads, defaults to 'default' if not found
    """
    return config["threads"].get(rule_name, config["threads"]["default"])


def get_samples():
    """Get list of sample names from samples.csv."""
    return SAMPLES["sample"].tolist()


def get_sample_info(sample, column):
    """Get specific column value for a sample.

    Args:
        sample: Sample name
        column: Column name in samples.csv

    Returns:
        Value for the specified sample and column
    """
    return SAMPLES.loc[SAMPLES["sample"] == sample, column].values[0]


def hicpro_output(sample):
    """Get HiC-Pro output directory for a sample."""
    return RESULTS / sample / "hicpro"


def cooler_output(sample):
    """Get Cooler output directory for a sample."""
    return RESULTS / sample / "cooler"


def compartment_output(sample):
    """Get Compartment output directory for a sample."""
    return RESULTS / sample / "compartment"


def tad_output(sample):
    """Get TAD output directory for a sample."""
    return RESULTS / sample / "tad"


def loop_output(sample):
    """Get Loop output directory for a sample."""
    return RESULTS / sample / "loop"


def ensure_dir(path):
    """Ensure directory exists (for use in params)."""
    Path(path).mkdir(parents=True, exist_ok=True)
    return str(path)


def format_resolutions(module):
    """Get formatted resolution string for a module.

    Args:
        module: Module name ('hicpro', 'compartment', 'tad', 'loop')

    Returns:
        String of space-separated resolutions
    """
    return " ".join(map(str, config["resolutions"].get(module, [])))


