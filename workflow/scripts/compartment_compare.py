#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Compartment Comparison Script

Compare A/B compartments between two samples.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import pandas as pd
import numpy as np


def compare_compartments(eigen1_file, eigen2_file, output_file, resolution):
    """Compare compartments between two samples.
    
    Args:
        eigen1_file: Eigenvector file for sample 1
        eigen2_file: Eigenvector file for sample 2
        output_file: Output comparison file
        resolution: Resolution in bp
        
    Returns:
        Output file path
    """
    print(f"Comparing compartments:")
    print(f"  Sample 1: {eigen1_file}")
    print(f"  Sample 2: {eigen2_file}")
    
    # Read eigenvector files
    eigen1 = pd.read_csv(eigen1_file, sep='\t', header=None)
    eigen1.columns = ['chrom', 'start', 'end', 'eigenvalue1', 'strand1']
    
    eigen2 = pd.read_csv(eigen2_file, sep='\t', header=None)
    eigen2.columns = ['chrom', 'start', 'end', 'eigenvalue2', 'strand2']
    
    # Merge on genomic coordinates
    merged = pd.merge(
        eigen1[['chrom', 'start', 'end', 'eigenvalue1']],
        eigen2[['chrom', 'start', 'end', 'eigenvalue2']],
        on=['chrom', 'start', 'end'],
        how='inner'
    )
    
    # Calculate compartment changes
    # A->A: both positive
    # B->B: both negative  
    # A->B: sample1 positive, sample2 negative
    # B->A: sample1 negative, sample2 positive
    
    merged['comp1'] = merged['eigenvalue1'].apply(lambda x: 'A' if x > 0 else 'B')
    merged['comp2'] = merged['eigenvalue2'].apply(lambda x: 'A' if x > 0 else 'B')
    
    # Calculate compartment switch
    merged['switch'] = merged['comp1'] + '_to_' + merged['comp2']
    
    # Calculate eigenvector difference
    merged['eigenvalue_diff'] = merged['eigenvalue1'] - merged['eigenvalue2']
    
    # Create output directory
    os.makedirs(os.path.dirname(output_file), exist_ok=True)
    
    # Write output
    merged.to_csv(output_file, sep='\t', index=False)
    
    # Summary statistics
    switch_counts = merged['switch'].value_counts()
    print("\nCompartment comparison summary:")
    for switch_type, count in switch_counts.items():
        print(f"  {switch_type}: {count}")
    
    print(f"\nComparison results saved to: {output_file}")
    return output_file


def main():
    parser = argparse.ArgumentParser(
        description="Compare A/B compartments between samples"
    )
    parser.add_argument(
        "--eigen1", required=True,
        help="Eigenvector file for sample 1"
    )
    parser.add_argument(
        "--eigen2", required=True,
        help="Eigenvector file for sample 2"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output comparison file"
    )
    parser.add_argument(
        "--resolution", type=int,
        help="Resolution in bp"
    )
    
    args = parser.parse_args()
    
    compare_compartments(args.eigen1, args.eigen2, args.output, args.resolution)


if __name__ == "__main__":
    main()
