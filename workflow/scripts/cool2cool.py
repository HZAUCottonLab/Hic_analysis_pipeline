#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Convert HiC-Pro validPairs to Cooler Format

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import gzip
import cooler
import pandas as pd
from pathlib import Path


def pairs_to_cool(pairs_file, sizes_file, output_cool, resolution):
    """Convert HiC-Pro validPairs to cooler format.
    
    Args:
        pairs_file: Path to allValidPairs.gz file
        sizes_file: Path to chromosome sizes file
        output_cool: Output .cool file path
        resolution: Resolution in bp
        
    Returns:
        Output cool file path
    """
    print(f"Converting {pairs_file} to cooler format at {resolution}bp...")
    
    if not os.path.exists(pairs_file):
        raise FileNotFoundError(f"Pairs file not found: {pairs_file}")
    if not os.path.exists(sizes_file):
        raise FileNotFoundError(f"Sizes file not found: {sizes_file}")
    
    # Read chromosome sizes
    chrom_sizes = {}
    with open(sizes_file) as f:
        for line in f:
            parts = line.strip().split()
            if len(parts) >= 2:
                chrom_sizes[parts[0]] = int(parts[1])
    print(f"Loaded {len(chrom_sizes)} chromosomes")
    
    # Build bins DataFrame with global bin_ids (required by cooler >= 0.9.0)
    print(f"Building bins at {resolution}bp resolution...")
    bins = []
    bin_id = 0
    for chrom in sorted(chrom_sizes.keys()):
        n_bins = chrom_sizes[chrom] // resolution
        for i in range(n_bins):
            bins.append({
                'chrom': chrom,
                'start': i * resolution,
                'end': (i + 1) * resolution,
                'bin_id': bin_id
            })
            bin_id += 1
    bins_df = pd.DataFrame(bins)
    print(f"Created {len(bins_df)} bins")
    
    # Infer column names from pairs file header
    opener = gzip.open if pairs_file.endswith('.gz') else open
    open_mode = 'rt'
    try:
        with opener(pairs_file, open_mode) as f:
            header = f.readline()
            if header.startswith('#'):
                col_names = header[1:].strip().split('\t')
            else:
                col_names = ['chrom1', 'pos1', 'strand1', 'chrom2', 'pos2', 'strand2',
                            'frag1', 'frag2', 'cigar1', 'cigar2']
    except:
        col_names = ['chrom1', 'pos1', 'strand1', 'chrom2', 'pos2', 'strand2',
                    'frag1', 'frag2', 'cigar1', 'cigar2']
    
    print(f"Using columns: {col_names}")
    
    pairs_df = pd.read_csv(
        pairs_file,
        comment='#',
        names=col_names,
        sep='\t'
    )
    print(f"Loaded {len(pairs_df)} pairs")
    
    # Filter to valid chromosomes
    valid_chroms = set(chrom_sizes.keys())
    pairs_df = pairs_df[
        (pairs_df['chrom1'].isin(valid_chroms)) &
        (pairs_df['chrom2'].isin(valid_chroms))
    ]
    print(f"After chromosome filter: {len(pairs_df)} pairs")
    
    # Map local bin numbers (within each chromosome) to global bin_ids
    # pairs_df['bin1'] = local bin index within chrom1
    # pairs_df['bin2'] = local bin index within chrom2
    pairs_df['bin1'] = pairs_df['pos1'] // resolution
    pairs_df['bin2'] = pairs_df['pos2'] // resolution
    
    # Merge to get global bin_ids for chrom1
    chrom1_bins = bins_df[['chrom', 'start', 'bin_id']].rename(
        columns={'chrom': 'chrom1', 'start': 'bin1_start', 'bin_id': 'bin1_id'}
    )
    pairs_df = pairs_df.merge(chrom1_bins, on='chrom1', how='left')
    pairs_df = pairs_df[
        (pairs_df['pos1'] >= pairs_df['bin1_start']) &
        (pairs_df['pos1'] < pairs_df['bin1_start'] + resolution)
    ].drop(columns=['bin1_start'])
    
    # Merge to get global bin_ids for chrom2
    chrom2_bins = bins_df[['chrom', 'start', 'bin_id']].rename(
        columns={'chrom': 'chrom2', 'start': 'bin2_start', 'bin_id': 'bin2_id'}
    )
    pairs_df = pairs_df.merge(chrom2_bins, on='chrom2', how='left')
    pairs_df = pairs_df[
        (pairs_df['pos2'] >= pairs_df['bin2_start']) &
        (pairs_df['pos2'] < pairs_df['bin2_start'] + resolution)
    ].drop(columns=['bin2_start'])
    
    # Aggregate pixel counts
    pixels = (pairs_df[['bin1_id', 'bin2_id']]
              .groupby(['bin1_id', 'bin2_id'], as_index=False)
              .size()
              .rename(columns={'size': 'count'}))
    print(f"Aggregated to {len(pixels)} unique pixel pairs")
    
    os.makedirs(os.path.dirname(output_cool), exist_ok=True)
    
    cooler.create_cooler(
        output_cool,
        bins=bins_df,
        pixels=pixels,
        symmetric_upper=True,
        ordered=False
    )
    
    print(f"Created cooler: {output_cool}")
    return output_cool


def main():
    parser = argparse.ArgumentParser(
        description="Convert HiC-Pro validPairs to cooler format"
    )
    parser.add_argument(
        "--pairs", required=True,
        help="HiC-Pro allValidPairs.gz file"
    )
    parser.add_argument(
        "--sizes", required=True,
        help="Chromosome sizes file"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output .cool file"
    )
    parser.add_argument(
        "--resolution", type=int, required=True,
        help="Resolution in bp"
    )
    
    args = parser.parse_args()
    
    pairs_to_cool(args.pairs, args.sizes, args.output, args.resolution)


if __name__ == "__main__":
    main()
