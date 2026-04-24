#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Run 3DNetMod for TAD Detection

Wrapper script for 3DNetMod TAD boundary detection.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import subprocess
import pandas as pd
from pathlib import Path


def run_3dnetmod(mcool_path, sizes_file, output_dir, resolution, 
                  script_path, distance_threshold=1500000, detect_resolution=5000):
    """Run 3DNetMod for TAD detection.
    
    Args:
        mcool_path: Path to multi-resolution cooler file
        sizes_file: Chromosome sizes file
        output_dir: Output directory
        resolution: Analysis resolution in bp
        script_path: Path to 3DNetMod script
        distance_threshold: Maximum distance for TAD detection
        detect_resolution: Detection resolution
        
    Returns:
        Dictionary with output file paths
    """
    print(f"Running 3DNetMod for TAD detection at {resolution}bp...")
    
    os.makedirs(output_dir, exist_ok=True)
    
    # Extract matrix from mcool
    matrix_file = os.path.join(output_dir, f"matrix_{resolution}.txt")
    print(f"Extracting matrix from mcool...")
    
    cmd = f"cooler dump --balanced {mcool_path}::res_{resolution} --matrix --format tab > {matrix_file}"
    subprocess.run(cmd, shell=True, check=True)
    
    print(f"Matrix extracted: {matrix_file}")
    
    # Prepare chromosome list
    chrom_list = os.path.join(output_dir, "chrom_list.txt")
    with open(sizes_file) as f, open(chrom_list, 'w') as out:
        for line in f:
            parts = line.strip().split()
            if len(parts) >= 2:
                out.write(f"{parts[0]}\n")
    
    # Run 3DNetMod
    print("Running 3DNetMod algorithm...")
    
    output_prefix = os.path.join(output_dir, f"tad_{resolution}")
    
    cmd = [
        "python", script_path,
        "--matrix", matrix_file,
        "--outprefix", output_prefix,
        "--chrfile", chrom_list,
        "--dthresh", str(distance_threshold),
        "--detect-res", str(detect_resolution)
    ]
    
    result = subprocess.run(cmd, capture_output=True, text=True)
    
    if result.returncode != 0:
        print(f"ERROR: 3DNetMod failed with return code {result.returncode}")
        print(f"stderr: {result.stderr}")
        sys.exit(1)

    results = {
        'tad_bed': f"{output_prefix}_TADs.bed",
        'boundaries': f"{output_prefix}_boundaries.bed",
        'domains': f"{output_prefix}_domains.bed"
    }
    return results


def main():
    parser = argparse.ArgumentParser(
        description="Run 3DNetMod for TAD detection"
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
        "--output-dir", required=True,
        help="Output directory"
    )
    parser.add_argument(
        "--resolution", type=int, required=True,
        help="Analysis resolution in bp"
    )
    parser.add_argument(
        "--script", required=True,
        help="Path to 3DNetMod script"
    )
    parser.add_argument(
        "--distance-threshold", type=int, default=1500000,
        help="Maximum distance for TAD detection"
    )
    parser.add_argument(
        "--detect-resolution", type=int, default=5000,
        help="Detection resolution"
    )
    
    args = parser.parse_args()
    
    run_3dnetmod(
        args.mcool, args.sizes, args.output_dir, args.resolution,
        args.script, args.distance_threshold, args.detect_resolution
    )


if __name__ == "__main__":
    main()
