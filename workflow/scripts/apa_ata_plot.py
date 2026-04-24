#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
APA (Aggregate Peak Analysis) Plotting

Aggregate Hi-C contacts around loop anchors.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import cooler


def apa_plot(loops_bedpe, mcool_path, output_pdf, resolution=4000, window_size=20):
    """Generate APA plot around loop anchors.
    
    Args:
        loops_bedpe: BEDPE file with loop coordinates
        mcool_path: Multi-resolution cooler file
        output_pdf: Output PDF file
        resolution: Analysis resolution
        window_size: Window size for aggregation (in bins)
        
    Returns:
        Output PDF file path
    """
    print(f"Generating APA plot for: {loops_bedpe}")
    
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
    
    if len(loops) == 0:
        print("No loops found in BEDPE file")
        return None
    
    print(f"Processing {len(loops)} loops...")
    
    # Open cooler
    clr = cooler.Cooler(f"{mcool_path}::res_{resolution}")
    
    # Aggregate matrices
    matrices = []
    
    for i, loop in enumerate(loops[:100]):  # Limit to 100 loops for speed
        try:
            chrom1, start1 = loop['chrom1'], loop['start1']
            chrom2, start2 = loop['chrom2'], loop['start2']
            
            # Get bin IDs
            bins1 = clr.bins().fetch(chrom1, start1 - window_size * resolution, 
                                      start1 + window_size * resolution)
            bins2 = clr.bins().fetch(chrom2, start2 - window_size * resolution,
                                      start2 + window_size * resolution)
            
            if len(bins1) < 2 or len(bins2) < 2:
                continue
            
            # Get submatrix
            matrix = clr.matrix(sparse=True).fetch(
                (chrom1, start1 - window_size * resolution, start1 + window_size * resolution),
                (chrom2, start2 - window_size * resolution, start2 + window_size * resolution)
            )
            
            if matrix.shape[0] > 0 and matrix.shape[1] > 0:
                matrices.append(matrix.toarray())
                
        except Exception as e:
            continue
    
    if len(matrices) == 0:
        print("Failed to extract matrices for loops")
        return None
    
    # Aggregate
    avg_matrix = np.mean(matrices, axis=0)
    
    # Plot
    fig, ax = plt.subplots(figsize=(8, 8))
    
    im = ax.imshow(np.log1p(avg_matrix), cmap='YlOrRd', 
                   extent=[-window_size, window_size, window_size, -window_size])
    ax.set_xlabel('Distance from anchor (bins)')
    ax.set_ylabel('Distance from anchor (bins)')
    ax.set_title(f'APA (n={len(matrices)} loops)')
    plt.colorbar(im, ax=ax, label='log(contact + 1)')
    
    plt.tight_layout()
    os.makedirs(os.path.dirname(output_pdf), exist_ok=True)
    plt.savefig(output_pdf, dpi=300)
    plt.close()
    
    print(f"APA plot saved to: {output_pdf}")
    return output_pdf


def main():
    parser = argparse.ArgumentParser(
        description="Generate APA (Aggregate Peak Analysis) plot"
    )
    parser.add_argument(
        "--loops", required=True,
        help="Loop BEDPE file"
    )
    parser.add_argument(
        "--mcool", required=True,
        help="Multi-resolution cooler file"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output PDF file"
    )
    parser.add_argument(
        "--resolution", type=int, default=4000,
        help="Resolution (default: 4000)"
    )
    parser.add_argument(
        "--window", type=int, default=20,
        help="Window size in bins (default: 20)"
    )
    
    args = parser.parse_args()
    
    apa_plot(args.loops, args.mcool, args.output, args.resolution, args.window)


if __name__ == "__main__":
    main()
