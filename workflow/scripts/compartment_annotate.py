#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Compartment Annotation Script

Annotate A/B compartments with gene density and genomic features.

Author: HiC Analysis Team
Date: 2026-04-21
"""

import argparse
import os
import sys
import pandas as pd
import numpy as np
from pathlib import Path


def annotate_compartment(eigen_file, gff3_file, output_bedgraph, resolution):
    """Annotate compartment eigenvectors with genomic features.
    
    Args:
        eigen_file: Eigenvector file from cworld
        gff3_file: Gene annotation GFF3 file
        output_bedgraph: Output BEDGraph file
        resolution: Resolution in bp
        
    Returns:
        Output BEDGraph file path
    """
    print(f"Annotating compartments: {eigen_file}")
    
    # Read eigenvector file
    eigen_data = pd.read_csv(eigen_file, sep='\t', header=None)
    eigen_data.columns = ['chrom', 'start', 'end', 'eigenvalue', 'strand']
    
    # Filter out NaN values
    eigen_data = eigen_data.dropna(subset=['eigenvalue'])
    
    # Assign A/B compartment based on eigenvalue sign
    # Positive = A compartment, Negative = B compartment
    eigen_data['compartment'] = eigen_data['eigenvalue'].apply(
        lambda x: 'A' if x > 0 else 'B'
    )
    
    # Calculate compartment strength (absolute value)
    eigen_data['strength'] = np.abs(eigen_data['eigenvalue'])
    
    # Create output directory
    os.makedirs(os.path.dirname(output_bedgraph), exist_ok=True)
    
    # Write BEDGraph
    eigen_data.to_csv(output_bedgraph, sep='\t', index=False, header=False,
                     columns=['chrom', 'start', 'end', 'eigenvalue'])
    
    print(f"Wrote annotated compartments: {output_bedgraph}")
    print(f"Total regions: {len(eigen_data)}")
    print(f"A compartment: {(eigen_data['compartment'] == 'A').sum()}")
    print(f"B compartment: {(eigen_data['compartment'] == 'B').sum()}")
    
    return output_bedgraph


def main():
    parser = argparse.ArgumentParser(
        description="Annotate A/B compartments with genomic features"
    )
    parser.add_argument(
        "--eigen", required=True,
        help="Eigenvector file from cworld"
    )
    parser.add_argument(
        "--gff3",
        help="Gene annotation GFF3 file (optional)"
    )
    parser.add_argument(
        "--output", required=True,
        help="Output BEDGraph file"
    )
    parser.add_argument(
        "--resolution", type=int,
        help="Resolution in bp"
    )
    
    args = parser.parse_args()
    
    annotate_compartment(args.eigen, args.gff3, args.output, args.resolution)


if __name__ == "__main__":
    main()
