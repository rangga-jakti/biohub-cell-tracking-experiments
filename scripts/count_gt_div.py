import pandas as pd
import numpy as np
df = pd.read_csv(r"D:\biohub\submissions\v17\submission.csv")
VOXEL = np.array([1.625, 0.40625, 0.40625])
# Hitung berapa banyak division GT di train set
import glob, os
gt_dir = r"D:\biohub\data\train"
total_div = 0
for geff in glob.glob(f"{gt_dir}/*.geff"):
    stem = os.path.basename(geff).replace(".geff","")
    # Count division nodes in GT
    try:
        import tracksdata as td
        g = td.graph.IndexedRXGraph.from_geff(geff)
        graph = g[0] if isinstance(g, tuple) else g
        divs = [n for n in graph.node_ids() if graph.out_degree(n) == 2]
        print(f"{stem}: {len(divs)} divisions")
        total_div += len(divs)
    except Exception as e:
        print(f"{stem}: error {e}")
print(f"\nTotal GT divisions in train: {total_div}")
print(f"Rate: {total_div}/{199} videos = {total_div/199:.1f} per video")
