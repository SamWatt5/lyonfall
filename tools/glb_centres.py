"""Print world-space bbox centres (glTF coords, Y up, metres) of each mesh node in a GLB."""
import json, struct, sys
import numpy as np

def load(path):
    b = open(path, "rb").read()
    n = struct.unpack_from("<I", b, 12)[0]
    return json.loads(b[20:20 + n])

def mat(node):
    if "matrix" in node:
        return np.array(node["matrix"]).reshape(4, 4).T
    t = node.get("translation", [0, 0, 0]); r = node.get("rotation", [0, 0, 0, 1]); s = node.get("scale", [1, 1, 1])
    x, y, z, w = r
    R = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
    M = np.eye(4); M[:3, :3] = R * s; M[:3, 3] = t
    return M

g = load(sys.argv[1])
out = {}
def walk(i, parent):
    node = g["nodes"][i]; M = parent @ mat(node)
    if "mesh" in node:
        acc = g["accessors"][g["meshes"][node["mesh"]]["primitives"][0]["attributes"]["POSITION"]]
        lo, hi = np.array(acc["min"]), np.array(acc["max"])
        corners = np.array([[a, b, c, 1] for a in (lo[0], hi[0]) for b in (lo[1], hi[1]) for c in (lo[2], hi[2])])
        w = (M @ corners.T).T[:, :3]
        out[node.get("name", g["meshes"][node["mesh"]].get("name"))] = [round(v, 4) for v in (w.min(0) + w.max(0)) / 2]
    for c in node.get("children", []): walk(c, M)
for r in g["scenes"][g.get("scene", 0)]["nodes"]: walk(r, np.eye(4))
print(json.dumps(out))
