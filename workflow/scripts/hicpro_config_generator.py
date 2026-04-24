#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
HiC-Pro Configuration Generator

Generate HiC-Pro configuration file from main pipeline config.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import yaml
import pandas as pd
from pathlib import Path


def generate_hicpro_config(config, samples_df, output_path):
    """Generate HiC-Pro configuration file.
    
    Args:
        config: Main configuration dictionary
        samples_df: Samples DataFrame
        output_path: Output configuration file path
    """
    genome_cfg = config["genome"]
    hicpro_cfg = config["hicpro"]
    
    config_lines = [
        "[general]",
        f"PROJECT_NAME = {config['project_name']}",
        f"BOWTIE2_IDX_PATH = {os.path.dirname(genome_cfg['bowtie2_index'])}",
        f"REFERENCE_GENOME = {genome_cfg['name']}",
        f"GENOME_SIZE = {genome_cfg['sizes']}",
        f"GENOME_FRAGMENT = {genome_cfg.get('digest_bed', '')}",
        f"LIGATION_SITE = {genome_cfg['ligation_site']}",
        "",
        "[reads]",
        f"FASTQ_FILES = ",
        f"FASTQ_DIRS = ",
        "",
        "[alignment]",
        f"BOWTIE2_OPTIONS = {hicpro_cfg['bowtie2_options']}",
        f"BOWTIE2_IDX_PATH = {os.path.dirname(genome_cfg['bowtie2_index'])}",
        "",
        "[filtering]",
        "FILTER_DUPLICATES = true",
        "FILTER_MULTIMAPPERS = true",
        "FILTER_UNIQUE_PAIRS = true",
        "MIN_MAPQ = 10",
        f"MIN_INSERT_SIZE = {hicpro_cfg['min_insert_size']}",
        f"MAX_INSERT_SIZE = {hicpro_cfg['max_insert_size']}",
        "",
        "[fragmentation]",
        f"MIN_FRAGMENT_SIZE = {hicpro_cfg['min_restriction_fragment_size']}",
        f"MAX_FRAGMENT_SIZE = {hicpro_cfg['max_restriction_fragment_size']}",
        "MIN_RESTRICTION_SIZE = 0",
        "MAX_RESTRICTION_SIZE = 10000",
        "",
        "[binning]",
        f"BIN_SIZE = {' '.join(map(str, config['resolutions']['hicpro']))}",
        "",
        "[ice]",
        f"MATRIX_FORMAT =hicpro",
        f"MAX_ITER = {hicpro_cfg['ice_options']['--max_iter']}",
        f"EPS = {hicpro_cfg['ice_options']['--eps']}",
        f"MIN_NNZ = {hicpro_cfg['ice_options']['--min_nnz']}",
        "REMOVE_ALL_ZEROS = true",
        "LOW_COUNT_MIN = 0",
    ]
    
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    with open(output_path, 'w') as f:
        f.write('\n'.join(config_lines))
    
    print(f"Generated HiC-Pro config: {output_path}")
    return output_path


def main():
    parser = argparse.ArgumentParser(
        description="Generate HiC-Pro configuration file"
    )
    parser.add_argument(
        "--config", required=True,
        help="Main pipeline config YAML file"
    )
    parser.add_argument(
        "--samples", required=True,
        help="Samples CSV file"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output HiC-Pro configuration file"
    )
    
    args = parser.parse_args()
    
    # Load configurations
    with open(args.config) as f:
        config = yaml.safe_load(f)
    
    samples_df = pd.read_csv(args.samples)
    
    # Generate configuration
    generate_hicpro_config(config, samples_df, args.output)


if __name__ == "__main__":
    main()
