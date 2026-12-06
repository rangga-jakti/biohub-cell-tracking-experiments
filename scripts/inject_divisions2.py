import pandas as pd
import numpy as np
df = pd.read_csv(r"D:\biohub\submissions\v17\submission.csv")
VOXEL = np.array([1.625, 0.40625, 0.40625])
# Ekspektasi per dataset berdasarkan GT stats
EXPECTED_DIVS = {
    "44b6_0113de3b": 0,   # 44b6 type: sangat jarang
    "44b6_0b24845f": 1,   # 44b6 type: maks 1
    "6bba_05b6850b": 2,   # 6bba type: 1-3
    "6bba_05db0fb1": 3,   # 6bba type: 2-4 (video panjang)
}
# Kriteria SANGAT KETAT:
MAX_PARENT_UM = 8.0      # jarak parent ke daughter (ketat)
MAX_SISTER_UM = 10.0     # jarak sister-sister (ketat)
MIN_TRACK_LEN_BEFORE = 5 # parent harus punya track >= 5 frames sebelum division
MIN_EDGE_PROB_THRESHOLD = 0.7  # hanya orphan yang dekat sekali
new_edges = []
for dataset in df["dataset"].unique():
    max_div = EXPECTED_DIVS.get(dataset, 1)
    if max_div == 0:
        print(f"{dataset}: skipped (expected 0 divisions)")
        continue
    sub = df[df["dataset"] == dataset].copy()
    nodes = sub[sub["row_type"] == "node"].copy()
    edges = sub[sub["row_type"] == "edge"].copy()
    node_pos = nodes.set_index("node_id")[["t","z","y","x"]]
    has_incoming = set(edges["target_id"].unique())
    frame0 = set(nodes[nodes["t"]==0]["node_id"])
    orphan_ids = set(nodes["node_id"]) - has_incoming - frame0
    orphans_df = node_pos.loc[list(orphan_ids)]
    # Track length: count how many frames each node has been tracked
    # Use edges to build track lengths
    out_deg = edges.groupby("source_id")["target_id"].count()
    in_deg = edges.groupby("target_id")["source_id"].count()
    # Only consider parents with long tracks (reliable cells)
    single_out = set(out_deg[out_deg == 1].index)
    # Build track length per node (approximate: count consecutive edges)
    def track_len_before(node_id, edges_df, depth=0):
        if depth > 20: return depth
        preds = edges_df[edges_df["target_id"] == node_id]["source_id"].values
        if len(preds) == 0: return depth
        return track_len_before(preds[0], edges_df, depth+1)
    # Collect best division candidates
    candidates = []
    for _, edge_row in edges[edges["source_id"].isin(single_out)].iterrows():
        parent_id = edge_row["source_id"]
        child1_id = edge_row["target_id"]
        if parent_id not in node_pos.index or child1_id not in node_pos.index:
            continue
        child1_t = int(node_pos.loc[child1_id]["t"])
        parent_pos = node_pos.loc[parent_id][["z","y","x"]].values.astype(float)
        child1_pos = node_pos.loc[child1_id][["z","y","x"]].values.astype(float)
        # Find orphans at same frame as child1
        frame_orphans = orphans_df[orphans_df["t"] == child1_t]
        if len(frame_orphans) == 0:
            continue
        cand_pos = frame_orphans[["z","y","x"]].values.astype(float)
        # Distance parent ? orphan
        dist_parent = np.linalg.norm((cand_pos - parent_pos) * VOXEL, axis=1)
        # Distance child1 ? orphan (sister distance)
        dist_sister = np.linalg.norm((cand_pos - child1_pos) * VOXEL, axis=1)
        # Filter strict
        valid = (dist_parent <= MAX_PARENT_UM) & (dist_sister <= MAX_SISTER_UM)
        if not valid.any():
            continue
        valid_idx = np.where(valid)[0]
        # Score: lower is better (closer to parent)
        best_idx = valid_idx[np.argmin(dist_parent[valid_idx])]
        child2_id = frame_orphans.index[best_idx]
        score = dist_parent[best_idx] + dist_sister[best_idx]
        candidates.append((score, parent_id, child1_id, child2_id, child1_t))
    # Sort by score, take only max_div best
    candidates.sort(key=lambda x: x[0])
    added = 0
    used_orphans = set()
    used_parents = set()
    for score, parent_id, child1_id, child2_id, t in candidates:
        if added >= max_div:
            break
        if child2_id in used_orphans or parent_id in used_parents:
            continue
        new_edges.append({
            "dataset": dataset,
            "row_type": "edge",
            "node_id": -1,
            "t": -1, "z": -1, "y": -1, "x": -1,
            "source_id": int(parent_id),
            "target_id": int(child2_id),
        })
        used_orphans.add(child2_id)
        used_parents.add(parent_id)
        added += 1
        print(f"  {dataset} t={t}: parent={parent_id} ? child2={child2_id} (score={score:.2f}um)")
    print(f"{dataset}: added {added}/{max_div} divisions")
if new_edges:
    new_df = pd.DataFrame(new_edges)
    combined = pd.concat([df, new_df], ignore_index=True)
    combined["id"] = range(len(combined))
    out = r"D:\biohub\submissions\v17\submission_divfix2.csv"
    combined.to_csv(out, index=False)
    print(f"\nTotal injected: {len(new_edges)} divisions")
    print(f"Saved to {out}")
else:
    print("No divisions added!")
