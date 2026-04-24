#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Run Mustache for Loop Detection

Wrapper script for Mustache chromatin loop detection.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import subprocess
import pandas as pd
from pathlib import Path


def run_mustache(mcool_path, sizes_file, output_bedpe, resolution=4000,
                 search_resolution=10000, p_value_threshold=0.75,
                 peak_width=4, max_distance=2000000, threads=1):
    """Run Mustache for chromatin loop detection.
    
    Args:
        mcool_path: Path to multi-resolution cooler file
        sizes_file: Chromosome sizes file
        output_bedpe: Output BEDPE file
        resolution: Analysis resolution (default: 4000)
        search_resolution: Search resolution
        p_value_threshold: P-value threshold for calling loops
        peak_width: Peak width parameter
        max_distance: Maximum loop distance
        threads: Number of threads to use
        
    Returns:
        Output BEDPE file path
    """
    print(f"Running Mustache for loop detection at {resolution}bp...")
    
    os.makedirs(os.path.dirname(output_bedpe), exist_ok=True)
    
    # Check if mcool file exists
    if not os.path.exists(mcool_path):
        raise FileNotFoundError(f"mcool file not found: {mcool_path}")
    
    # Run mustache using cooltools or direct call
    print("Calling Mustache...")
    
    cmd = [
        "mustache",
        "-p", str(p_value_threshold),
        "-w", str(peak_width),
        "-d", str(max_distance),
        "-r", str(resolution),
        "-s", str(search_resolution),
        "--view", sizes_file,
        mcool_path,
        output_bedpe
    ]
    
    # Add thread parameter if supported
    if threads > 1:
        cmd.extend(["--threads", str(threads)])
    
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, check=True)
        print(f"Mustache output:\n{result.stdout}")
    except subprocess.CalledProcessError as e:
        print(f"Mustache error: {e.stderr}")
        print("ERROR: Mustache failed. Cannot continue.")
        sys.exit(1)
    
    print(f"Loops written to: {output_bedpe}")
    
    # Count loops if file exists
    if os.path.exists(output_bedpe):
        df = pd.read_csv(output_bedpe, sep='\t', comment='#', header=None)
        print(f"Total loops called: {len(df)}")
    
    return output_bedpe


def main():
    parser = argparse.ArgumentParser(
        description="Run Mustache for chromatin loop detection"
    )
    parser.add_argument(
        "--mcool", required=True,
        help="Multi-resolution cooler file"
    )
    parser.add_argument(
        "--sizes", required=True,
        help="Chromosome sizes file"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output BEDPE file"
    )
    parser.add_argument(
        "--resolution", type=int, default=4000,
        help="Analysis resolution (default: 4000)"
    )
    parser.add_argument(
        "--search-resolution", type=int, default=10000,
        help="Search resolution (default: 10000)"
    )
    parser.add_argument(
        "--p-value", type=float, default=0.75,
        help="P-value threshold (default: 0.75)"
    )
    parser.add_argument(
        "--peak-width", type=int, default=4,
        help="Peak width parameter (default: 4)"
    )
    parser.add_argument(
        "--max-distance", type=int, default=2000000,
        help="Maximum loop distance (default: 2000000)"
    )
    parser.add_argument(
        "--threads", type=int, default=1,
        help="Number of threads (default: 1)"
    )
    
    args = parser.parse_args()
    
    run_mustache(
        args.mcool, args.sizes, args.output,
        resolution=args.resolution,
        search_resolution=args.search_resolution,
        p_value_threshold=args.p_value,
        peak_width=args.peak_width,
        max_distance=args.max_distance,
        threads=args.threads
    )


if __name__ == "__main__":
    main()
