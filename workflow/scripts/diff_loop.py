#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Differential Loop Analysis

Find differential chromatin loops between two conditions.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import pandas as pd
import numpy as np


def find_differential_loops(loops1_file, loops2_file, output_file,
                           p_threshold=0.05, fc_threshold=1.0):
    """Find differential loops between two samples.
    
    Args:
        loops1_file: Loops BEDPE file for condition 1
        loops2_file: Loops BEDPE file for condition 2
        output_file: Output differential loops file
        p_threshold: P-value threshold
        fc_threshold: Fold change threshold (log2)
        
    Returns:
        Output file path
    """
    print(f"Finding differential loops:")
    print(f"  Condition 1: {loops1_file}")
    print(f"  Condition 2: {loops2_file}")
    
    # Read loops
    def read_bedpe(filepath):
        loops = []
        with open(filepath) as f:
            for line in f:
                if line.startswith('#'):
                    continue
                parts = line.strip().split()
                if len(parts) >= 6:
                    loops.append({
                        'chrom1': parts[0],
                        'start1': int(parts[1]),
                        'end1': int(parts[2]),
                        'chrom2': parts[3],
                        'start2': int(parts[4]),
                        'end2': int(parts[5])
                    })
        return pd.DataFrame(loops)
    
    loops1 = read_bedpe(loops1_file)
    loops2 = read_bedpe(loops2_file)
    
    print(f"Loops in condition 1: {len(loops1)}")
    print(f"Loops in condition 2: {len(loops2)}")
    
    if len(loops1) == 0 or len(loops2) == 0:
        print("One or both loop files are empty")
        return None
    
    # Create loop keys for matching
    loops1['key'] = loops1['chrom1'] + '_' + loops1['start1'].astype(str) + '_' + loops1['start2'].astype(str)
    loops2['key'] = loops2['chrom1'] + '_' + loops2['start1'].astype(str) + '_' + loops2['start2'].astype(str)
    
    # Find common and unique loops
    common_keys = set(loops1['key']) & set(loops2['key'])
    unique_to_1 = set(loops1['key']) - set(loops2['key'])
    unique_to_2 = set(loops2['key']) - set(loops1['key'])
    
    # Create differential output
    results = []
    
    # Add unique loops from condition 1
    for _, row in loops1[loops1['key'].isin(unique_to_1)].iterrows():
        results.append({
            'chrom1': row['chrom1'],
            'start1': row['start1'],
            'end1': row['end1'],
            'chrom2': row['chrom2'],
            'start2': row['start2'],
            'end2': row['end2'],
            'category': 'unique_cond1'
        })
    
    # Add unique loops from condition 2
    for _, row in loops2[loops2['key'].isin(unique_to_2)].iterrows():
        results.append({
            'chrom1': row['chrom1'],
            'start1': row['start1'],
            'end1': row['end1'],
            'chrom2': row['chrom2'],
            'start2': row['start2'],
            'end2': row['end2'],
            'category': 'unique_cond2'
        })
    
    # Write results
    if results:
        results_df = pd.DataFrame(results)
        os.makedirs(os.path.dirname(output_file), exist_ok=True)
        results_df.to_csv(output_file, sep='\t', index=False)
        
        print(f"\nDifferential loop summary:")
        print(f"  Unique to condition 1: {len(unique_to_1)}")
        print(f"  Unique to condition 2: {len(unique_to_2)}")
        print(f"  Results saved to: {output_file}")
    else:
        print("No differential loops found")
    
    return output_file


def main():
    parser = argparse.ArgumentParser(
        description="Find differential chromatin loops"
    )
    parser.add_argument(
        "--loops1", required=True,
        help="Loops BEDPE for condition 1"
    )
    parser.add_argument(
        "--loops2", required=True,
        help="Loops BEDPE for condition 2"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output differential loops file"
    )
    parser.add_argument(
        "--p-threshold", type=float, default=0.05,
        help="P-value threshold (default: 0.05)"
    )
    parser.add_argument(
        "--fc-threshold", type=float, default=1.0,
        help="Log2 fold change threshold (default: 1.0)"
    )
    
    args = parser.parse_args()
    
    find_differential_loops(
        args.loops1, args.loops2, args.output,
        args.p_threshold, args.fc_threshold
    )


if __name__ == "__main__":
    main()
