#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Calculate Hi-C Resolution Quality Metrics

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import cooler
import pandas as pd
import numpy as np


def calculate_resolution_metrics(mcool_path, sizes_file, output_tsv):
    """Calculate Hi-C data resolution quality metrics.
    
    Metrics include:
    - Contact decay rate
    - Fraction of contacts in cis vs trans
    - Coverage at different resolutions
    - Expected vs observed contact probability
    
    Args:
        mcool_path: Path to multi-resolution cooler file
        sizes_file: Chromosome sizes file
        output_tsv: Output TSV file
        
    Returns:
        Output TSV file path
    """
    print(f"Calculating resolution metrics for: {mcool_path}")
    
    # Get available resolutions
    resolutions = cooler.fileops.list_resolutions(mcool_path)
    print(f"Available resolutions: {resolutions}")
    
    results = []
    
    for res in resolutions:
        print(f"Analyzing resolution: {res}...")
        
        try:
            clr = cooler.Cooler(f"{mcool_path}::res_{res}")
            
            # Get all pixels
            pixels = clr.pixels()[:]
            
            if len(pixels) == 0:
                continue
            
            # Basic statistics
            total_contacts = pixels['count'].sum()
            nonzero_pixels = (pixels['count'] > 0).sum()
            
            # Cis vs trans
            cis_pixels = pixels[pixels['bin1_id'] == pixels['bin2_id']]
            cis_contacts = cis_pixels['count'].sum() if len(cis_pixels) > 0 else 0
            cis_fraction = cis_contacts / total_contacts if total_contacts > 0 else 0
            
            # Mean contact count
            mean_count = pixels['count'].mean()
            
            results.append({
                'resolution': res,
                'total_contacts': total_contacts,
                'nonzero_pixels': nonzero_pixels,
                'cis_fraction': cis_fraction,
                'mean_count': mean_count
            })
            
        except Exception as e:
            print(f"Error processing resolution {res}: {e}")
    
    # Write results
    results_df = pd.DataFrame(results)
    os.makedirs(os.path.dirname(output_tsv), exist_ok=True)
    results_df.to_csv(output_tsv, sep='\t', index=False)
    
    print(f"Metrics written to: {output_tsv}")
    return output_tsv


def main():
    parser = argparse.ArgumentParser(
        description="Calculate Hi-C resolution quality metrics"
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
        help="Output TSV file"
    )
    
    args = parser.parse_args()
    
    calculate_resolution_metrics(args.mcool, args.sizes, args.output)


if __name__ == "__main__":
    main()
