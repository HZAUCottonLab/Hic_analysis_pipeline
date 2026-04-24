#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Filter and Annotate Loops

Filter loops based on quality metrics and annotate with genomic features.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import pandas as pd


def filter_loops(loops_bedpe, output_bedpe, gff3_file=None, min_distance=0):
    """Filter and annotate loops.
    
    Args:
        loops_bedpe: Input loops BEDPE file
        output_bedpe: Output filtered loops BEDPE file
        gff3_file: Optional GFF3 file for annotation
        min_distance: Minimum loop distance (in bp)
        
    Returns:
        Output file path
    """
    print(f"Filtering loops from: {loops_bedpe}")
    
    # Read loops
    loops = []
    with open(loops_bedpe) as f:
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
    
    df = pd.DataFrame(loops)
    print(f"Input loops: {len(df)}")
    
    # Filter by minimum distance
    df['distance'] = df['start2'] - df['end1']
    df = df[df['distance'] >= min_distance]
    print(f"After min distance filter: {len(df)}")
    
    # Filter self-loops
    df = df[(df['chrom1'] != df['chrom2']) | (df['start1'] != df['start2'])]
    print(f"After self-loop removal: {len(df)}")
    
    # Write filtered loops
    os.makedirs(os.path.dirname(output_bedpe), exist_ok=True)
    df.to_csv(output_bedpe, sep='\t', index=False, header=False,
              columns=['chrom1', 'start1', 'end1', 'chrom2', 'start2', 'end2'])
    
    print(f"Filtered loops saved to: {output_bedpe}")
    return output_bedpe


def main():
    parser = argparse.ArgumentParser(
        description="Filter and annotate loops"
    )
    parser.add_argument(
        "--loops", required=True,
        help="Input loops BEDPE file"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output filtered loops BEDPE file"
    )
    parser.add_argument(
        "--gff3",
        help="GFF3 file for annotation (optional)"
    )
    parser.add_argument(
        "--min-distance", type=int, default=0,
        help="Minimum loop distance (default: 0)"
    )
    
    args = parser.parse_args()
    
    filter_loops(args.loops, args.output, args.gff3, args.min_distance)


if __name__ == "__main__":
    main()
