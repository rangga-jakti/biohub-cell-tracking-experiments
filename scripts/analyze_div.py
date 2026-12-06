import pandas as pd
import numpy as np
# Load submission v17
df = pd.read_csv(r"D:\biohub\submissions\v17\submission.csv")
print(f"Original rows: {len(df)}")
print(f"Datasets: {df['dataset'].unique()}")
# Analisis struktur: cari node yang berpotensi jadi division parent
# Division = node di frame T yang punya 1 child di T+1,
# tapi ada orphan node dekat di T+1 yang bisa jadi second child
for dataset in df['dataset'].unique():
    sub = df[df['dataset'] == dataset]
    nodes = sub[sub['row_type'] == 'node'].copy()
    edges = sub[sub['row_type'] == 'edge'].copy()
    print(f"\n{dataset}:")
    print(f"  nodes: {len(nodes)}, edges: {len(edges)}")
    # Cek out_degree per node
    out_deg = edges.groupby('source_id')['target_id'].count()
    div_parents = out_deg[out_deg >= 2]
    print(f"  nodes with out_degree>=2: {len(div_parents)}")
    # Cek orphan nodes (tidak punya incoming edge)  
    has_incoming = set(edges['target_id'].unique())
    all_nodes = set(nodes['node_id'].unique())
    orphans = all_nodes - has_incoming
    # Remove frame 0 nodes (mereka memang tidak punya incoming)
    frame0_nodes = set(nodes[nodes['t'] == 0]['node_id'].unique())
    true_orphans = orphans - frame0_nodes
    print(f"  orphan nodes (not frame 0): {len(true_orphans)}")
