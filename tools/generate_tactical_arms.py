import struct
import json
import math
import os

def build_tactical_arms_glb():
    tex_dir = 'assets/characters/first_person_arms'
    camo_png_path = os.path.join(tex_dir, 'tactical_arms_TacticalCamoUniform_tex.png')
    glove_png_path = os.path.join(tex_dir, 'tactical_arms_TacticalShootingGlove_tex.png')
    knuckle_png_path = os.path.join(tex_dir, 'tactical_arms_KnuckleArmorTPR_tex.png')

    with open(camo_png_path, 'rb') as f:
        camo_png = f.read()
    with open(glove_png_path, 'rb') as f:
        glove_png = f.read()
    with open(knuckle_png_path, 'rb') as f:
        knuckle_png = f.read()

    materials = [
        {
            "name": "TacticalCamoUniform",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 0},
                "roughnessFactor": 0.88,
                "metallicFactor": 0.0
            }
        },
        {
            "name": "TacticalShootingGlove",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 1},
                "roughnessFactor": 0.62,
                "metallicFactor": 0.08
            }
        },
        {
            "name": "KnuckleArmorTPR",
            "pbrMetallicRoughness": {
                "baseColorTexture": {"index": 2},
                "roughnessFactor": 0.35,
                "metallicFactor": 0.25
            }
        },
        {
            "name": "VelcroStrap",
            "pbrMetallicRoughness": {
                "baseColorFactor": [0.12, 0.13, 0.14, 1.0],
                "roughnessFactor": 0.92,
                "metallicFactor": 0.02
            }
        }
    ]

    textures = [
        {"source": 0},
        {"source": 1},
        {"source": 2}
    ]

    def create_tube(path_points, radii, num_radial=18):
        positions, normals, uvs, indices = [], [], [], []
        n_pts = len(path_points)
        for i, pt in enumerate(path_points):
            t = i / float(n_pts - 1)
            if i == 0:
                tangent = [path_points[1][k] - path_points[0][k] for k in range(3)]
            elif i == n_pts - 1:
                tangent = [path_points[-1][k] - path_points[-2][k] for k in range(3)]
            else:
                tangent = [path_points[i+1][k] - path_points[i-1][k] for k in range(3)]
            t_len = math.sqrt(sum(k*k for k in tangent)) or 1.0
            tangent = [k/t_len for k in tangent]

            up = [0, 1, 0] if abs(tangent[1]) < 0.9 else [1, 0, 0]
            binormal = [tangent[1]*up[2] - tangent[2]*up[1], tangent[2]*up[0] - tangent[0]*up[2], tangent[0]*up[1] - tangent[1]*up[0]]
            b_len = math.sqrt(sum(k*k for k in binormal)) or 1.0
            binormal = [k/b_len for k in binormal]
            normal = [binormal[1]*tangent[2] - binormal[2]*tangent[1], binormal[2]*tangent[0] - binormal[0]*tangent[2], binormal[0]*tangent[1] - binormal[1]*tangent[0]]

            rx, ry = radii[i]
            for j in range(num_radial):
                angle = 2.0 * math.pi * (j / float(num_radial))
                cos_a = math.cos(angle)
                sin_a = math.sin(angle)
                px = pt[0] + binormal[0]*rx*cos_a + normal[0]*ry*sin_a
                py = pt[1] + binormal[1]*rx*cos_a + normal[1]*ry*sin_a
                pz = pt[2] + binormal[2]*rx*cos_a + normal[2]*ry*sin_a
                positions.append([px, py, pz])
                nx = binormal[0]*cos_a + normal[0]*sin_a
                ny = binormal[1]*cos_a + normal[1]*sin_a
                nz = binormal[2]*cos_a + normal[2]*sin_a
                normals.append([nx, ny, nz])
                uvs.append([j / float(num_radial), t * 2.0])

        for i in range(n_pts - 1):
            for j in range(num_radial):
                jn = (j + 1) % num_radial
                v0 = i * num_radial + j
                v1 = i * num_radial + jn
                v2 = (i + 1) * num_radial + j
                v3 = (i + 1) * num_radial + jn
                indices.extend([v0, v2, v1, v1, v2, v3])

        return positions, normals, uvs, indices

    def create_capsule(p1, p2, r1, r2, num_radial=14, close_tip=False):
        positions, normals, uvs, indices = [], [], [], []
        d = [p2[k] - p1[k] for k in range(3)]
        dist = math.sqrt(sum(k*k for k in d)) or 1e-5
        d = [k/dist for k in d]
        up = [0, 1, 0] if abs(d[1]) < 0.9 else [1, 0, 0]
        side = [d[1]*up[2] - d[2]*up[1], d[2]*up[0] - d[0]*up[2], d[0]*up[1] - d[1]*up[0]]
        s_len = math.sqrt(sum(k*k for k in side)) or 1.0
        side = [k/s_len for k in side]
        up = [side[1]*d[2] - side[2]*d[1], side[2]*d[0] - side[0]*d[2], side[0]*d[1] - side[1]*d[0]]

        for i, (pt, r) in enumerate([(p1, r1), (p2, r2)]):
            for j in range(num_radial):
                ang = 2.0 * math.pi * (j / float(num_radial))
                ca = math.cos(ang)
                sa = math.sin(ang)
                px = pt[0] + side[0]*r*ca + up[0]*r*sa
                py = pt[1] + side[1]*r*ca + up[1]*r*sa
                pz = pt[2] + side[2]*r*ca + up[2]*r*sa
                positions.append([px, py, pz])
                normals.append([side[0]*ca + up[0]*sa, side[1]*ca + up[1]*sa, side[2]*ca + up[2]*sa])
                uvs.append([j / float(num_radial), float(i)])

        for j in range(num_radial):
            jn = (j + 1) % num_radial
            indices.extend([j, num_radial + j, jn, jn, num_radial + j, num_radial + jn])

        if close_tip:
            tip_idx = len(positions)
            tip_p = [p2[k] + d[k]*r2*0.6 for k in range(3)]
            positions.append(tip_p)
            normals.append(d)
            uvs.append([0.5, 1.0])
            for j in range(num_radial):
                jn = (j + 1) % num_radial
                indices.extend([num_radial + j, tip_idx, num_radial + jn])

        return positions, normals, uvs, indices

    def merge(parts):
        pos, norm, uv, ind = [], [], [], []
        off = 0
        for p, n, u, idxs in parts:
            pos.extend(p)
            norm.extend(n)
            uv.extend(u)
            for x in idxs:
                ind.append(x + off)
            off += len(p)
        return pos, norm, uv, ind

    # =========================================================================
    # RIGHT ARM: Wrist is at (0, 0, 0)
    # Forearm extends back toward bottom-right of viewport: [0.18, -0.22, 0.42]
    # Palm wraps pistol grip, trigger finger rests on trigger shoe at [-0.015, 0.02, -0.06]
    # =========================================================================
    r_sleeve_path = [
        [0.18, -0.24, 0.42],
        [0.14, -0.18, 0.32],
        [0.10, -0.13, 0.22],
        [0.06, -0.08, 0.12],
        [0.02, -0.03, 0.03]
    ]
    r_sleeve_radii = [
        [0.056, 0.062],
        [0.050, 0.056],
        [0.045, 0.050],
        [0.040, 0.044],
        [0.035, 0.038]
    ]
    r_sleeve = create_tube(r_sleeve_path, r_sleeve_radii, 18)

    # Wrist cuff & Velcro strap
    r_cuff_path = [
        [0.022, -0.032, 0.032],
        [0.014, -0.022, 0.018],
        [0.006, -0.012, 0.005]
    ]
    r_cuff_radii = [
        [0.036, 0.038],
        [0.034, 0.036],
        [0.032, 0.034]
    ]
    r_cuff = create_tube(r_cuff_path, r_cuff_radii, 18)

    # Right Hand Palm: along the rear backstrap of grip
    r_palm_path = [
        [0.006, -0.012, 0.005],
        [0.002, -0.006, -0.018],
        [-0.002, 0.000, -0.040],
        [-0.006, 0.005, -0.062]
    ]
    r_palm_radii = [
        [0.028, 0.026],
        [0.026, 0.024],
        [0.024, 0.022],
        [0.022, 0.020]
    ]
    r_palm = create_tube(r_palm_path, r_palm_radii, 16)

    # Molded Knuckle Armor Plate across back of hand
    r_knuckle_path = [
        [0.018, 0.016, -0.018],
        [0.014, 0.020, -0.040],
        [0.010, 0.024, -0.060]
    ]
    r_knuckle_radii = [
        [0.022, 0.009],
        [0.024, 0.010],
        [0.022, 0.009]
    ]
    r_knuckle = create_tube(r_knuckle_path, r_knuckle_radii, 14)

    # 1. Index Finger: reaches forward along right receiver, curves into trigger shoe
    r_index_parts = [
        create_capsule([0.010, 0.014, -0.055], [0.004, 0.018, -0.075], 0.0085, 0.008),
        create_capsule([0.004, 0.018, -0.075], [-0.006, 0.020, -0.092], 0.008, 0.0075),
        create_capsule([-0.006, 0.020, -0.092], [-0.015, 0.016, -0.100], 0.0075, 0.0068, close_tip=True)
    ]
    r_index = merge(r_index_parts)

    # 2. Middle Finger: wraps tightly around front of pistol grip
    r_mid_parts = [
        create_capsule([0.006, -0.010, -0.045], [-0.008, -0.015, -0.058], 0.009, 0.0085),
        create_capsule([-0.008, -0.015, -0.058], [-0.024, -0.014, -0.052], 0.0085, 0.008),
        create_capsule([-0.024, -0.014, -0.052], [-0.030, -0.005, -0.036], 0.008, 0.0072, close_tip=True)
    ]
    r_mid = merge(r_mid_parts)

    # 3. Ring Finger: wraps around grip middle
    r_ring_parts = [
        create_capsule([0.008, -0.030, -0.032], [-0.006, -0.035, -0.045], 0.0085, 0.008),
        create_capsule([-0.006, -0.035, -0.045], [-0.022, -0.034, -0.038], 0.008, 0.0075),
        create_capsule([-0.022, -0.034, -0.038], [-0.028, -0.025, -0.024], 0.0075, 0.0068, close_tip=True)
    ]
    r_ring = merge(r_ring_parts)

    # 4. Pinky Finger: wraps around lower grip
    r_pinky_parts = [
        create_capsule([0.010, -0.050, -0.018], [-0.004, -0.055, -0.030], 0.008, 0.0075),
        create_capsule([-0.004, -0.055, -0.030], [-0.018, -0.054, -0.025], 0.0075, 0.007),
        create_capsule([-0.018, -0.054, -0.025], [-0.024, -0.045, -0.012], 0.007, 0.0062, close_tip=True)
    ]
    r_pinky = merge(r_pinky_parts)

    # 5. Thumb: wraps over upper left of grip
    r_thumb_parts = [
        create_capsule([0.002, 0.008, -0.008], [-0.012, 0.012, -0.015], 0.0095, 0.0088),
        create_capsule([-0.012, 0.012, -0.015], [-0.025, 0.010, -0.025], 0.0088, 0.0082),
        create_capsule([-0.025, 0.010, -0.025], [-0.032, 0.004, -0.038], 0.0082, 0.0075, close_tip=True)
    ]
    r_thumb = merge(r_thumb_parts)

    r_glove_all = merge([r_palm, r_index, r_mid, r_ring, r_pinky, r_thumb])

    # =========================================================================
    # LEFT ARM: Wrist is at (0, 0, 0)
    # Forearm extends back toward bottom-left of viewport: [-0.22, -0.24, 0.44]
    # Palm cradles bottom of handguard, 4 fingers wrap upward around right side,
    # Thumb wraps along top-left ridge in tactical C-clamp grip!
    # =========================================================================
    l_sleeve_path = [
        [-0.22, -0.24, 0.44],
        [-0.17, -0.18, 0.33],
        [-0.12, -0.13, 0.22],
        [-0.07, -0.08, 0.11],
        [-0.02, -0.03, 0.02]
    ]
    l_sleeve_radii = [
        [0.056, 0.062],
        [0.050, 0.056],
        [0.045, 0.050],
        [0.040, 0.044],
        [0.035, 0.038]
    ]
    l_sleeve = create_tube(l_sleeve_path, l_sleeve_radii, 18)

    # Left Wrist cuff & strap
    l_cuff_path = [
        [-0.022, -0.032, 0.022],
        [-0.014, -0.022, 0.012],
        [-0.006, -0.012, 0.002]
    ]
    l_cuff_radii = [
        [0.036, 0.038],
        [0.034, 0.036],
        [0.032, 0.034]
    ]
    l_cuff = create_tube(l_cuff_path, l_cuff_radii, 18)

    # Left Hand Palm: directly cradles underside of handguard from Z=0 to Z=-0.08
    l_palm_path = [
        [-0.006, -0.012, 0.002],
        [-0.003, -0.008, -0.025],
        [0.000, -0.005, -0.052],
        [0.003, -0.002, -0.078]
    ]
    l_palm_radii = [
        [0.028, 0.026],
        [0.026, 0.024],
        [0.024, 0.022],
        [0.022, 0.020]
    ]
    l_palm = create_tube(l_palm_path, l_palm_radii, 16)

    # Left Knuckle Armor Plate
    l_knuckle_path = [
        [-0.016, -0.022, -0.025],
        [-0.012, -0.018, -0.052],
        [-0.008, -0.015, -0.078]
    ]
    l_knuckle_radii = [
        [0.022, 0.009],
        [0.024, 0.010],
        [0.022, 0.009]
    ]
    l_knuckle = create_tube(l_knuckle_path, l_knuckle_radii, 14)

    # Left Hand Fingers (Wrapping up around right side of handguard):
    # 1. Index Finger (wraps at Z=-0.082)
    l_index_parts = [
        create_capsule([0.008, -0.004, -0.082], [0.022, -0.002, -0.084], 0.008, 0.0075),
        create_capsule([0.022, -0.002, -0.084], [0.028, 0.016, -0.082], 0.0075, 0.007),
        create_capsule([0.028, 0.016, -0.082], [0.018, 0.028, -0.080], 0.007, 0.0062, close_tip=True)
    ]
    l_index = merge(l_index_parts)

    # 2. Middle Finger (wraps at Z=-0.058)
    l_mid_parts = [
        create_capsule([0.005, -0.006, -0.058], [0.021, -0.004, -0.060], 0.008, 0.0075),
        create_capsule([0.021, -0.004, -0.060], [0.027, 0.014, -0.058], 0.0075, 0.007),
        create_capsule([0.027, 0.014, -0.058], [0.018, 0.026, -0.056], 0.007, 0.0062, close_tip=True)
    ]
    l_mid = merge(l_mid_parts)

    # 3. Ring Finger (wraps at Z=-0.034)
    l_ring_parts = [
        create_capsule([0.002, -0.008, -0.034], [0.019, -0.006, -0.036], 0.0075, 0.007),
        create_capsule([0.019, -0.006, -0.036], [0.025, 0.012, -0.034], 0.007, 0.0065),
        create_capsule([0.025, 0.012, -0.034], [0.017, 0.024, -0.032], 0.0065, 0.006, close_tip=True)
    ]
    l_ring = merge(l_ring_parts)

    # 4. Pinky Finger (wraps at Z=-0.010)
    l_pinky_parts = [
        create_capsule([-0.002, -0.010, -0.010], [0.016, -0.008, -0.012], 0.007, 0.0065),
        create_capsule([0.016, -0.008, -0.012], [0.022, 0.010, -0.010], 0.0065, 0.006),
        create_capsule([0.022, 0.010, -0.010], [0.015, 0.020, -0.008], 0.006, 0.0055, close_tip=True)
    ]
    l_pinky = merge(l_pinky_parts)

    # 5. Thumb: extending along top-left in tactical C-clamp
    l_thumb_parts = [
        create_capsule([-0.012, 0.004, -0.012], [-0.018, 0.018, -0.028], 0.009, 0.0082),
        create_capsule([-0.018, 0.018, -0.028], [-0.016, 0.028, -0.048], 0.0082, 0.0075),
        create_capsule([-0.016, 0.028, -0.048], [-0.008, 0.032, -0.068], 0.0075, 0.0068, close_tip=True)
    ]
    l_thumb = merge(l_thumb_parts)

    l_glove_all = merge([l_palm, l_index, l_mid, l_ring, l_pinky, l_thumb])

    # =========================================================================
    # GLTF 2.0 BINARY PACKING
    # =========================================================================
    primitives_data = [
        (r_sleeve, 0),
        (r_cuff, 3),
        (r_glove_all, 1),
        (r_knuckle, 2),
        (l_sleeve, 0),
        (l_cuff, 3),
        (l_glove_all, 1),
        (l_knuckle, 2)
    ]

    bin_data = bytearray()
    accessors = []
    buffer_views = []

    def add_buffer_data(raw_bytes, target, byte_stride=0):
        while len(bin_data) % 4 != 0:
            bin_data.append(0)
        offset = len(bin_data)
        bin_data.extend(raw_bytes)
        bv_idx = len(buffer_views)
        bv = {
            "buffer": 0,
            "byteOffset": offset,
            "byteLength": len(raw_bytes)
        }
        if target > 0:
            bv["target"] = target
        if byte_stride > 0:
            bv["byteStride"] = byte_stride
        buffer_views.append(bv)
        return bv_idx

    gltf_prims = []
    for (pos, norm, uv, ind), mat_idx in primitives_data:
        pos_bytes = bytearray()
        min_p = [float('inf')]*3
        max_p = [float('-inf')]*3
        for p in pos:
            pos_bytes.extend(struct.pack('<fff', p[0], p[1], p[2]))
            for k in range(3):
                min_p[k] = min(min_p[k], p[k])
                max_p[k] = max(max_p[k], p[k])
        pos_bv = add_buffer_data(pos_bytes, 34962)
        pos_acc = len(accessors)
        accessors.append({
            "bufferView": pos_bv,
            "byteOffset": 0,
            "componentType": 5126,
            "count": len(pos),
            "type": "VEC3",
            "min": min_p,
            "max": max_p
        })

        norm_bytes = bytearray()
        for n in norm:
            norm_bytes.extend(struct.pack('<fff', n[0], n[1], n[2]))
        norm_bv = add_buffer_data(norm_bytes, 34962)
        norm_acc = len(accessors)
        accessors.append({
            "bufferView": norm_bv,
            "byteOffset": 0,
            "componentType": 5126,
            "count": len(norm),
            "type": "VEC3"
        })

        uv_bytes = bytearray()
        for u in uv:
            uv_bytes.extend(struct.pack('<ff', u[0], u[1]))
        uv_bv = add_buffer_data(uv_bytes, 34962)
        uv_acc = len(accessors)
        accessors.append({
            "bufferView": uv_bv,
            "byteOffset": 0,
            "componentType": 5126,
            "count": len(uv),
            "type": "VEC2"
        })

        ind_bytes = bytearray()
        for x in ind:
            ind_bytes.extend(struct.pack('<H', x))
        ind_bv = add_buffer_data(ind_bytes, 34963)
        ind_acc = len(accessors)
        accessors.append({
            "bufferView": ind_bv,
            "byteOffset": 0,
            "componentType": 5123,
            "count": len(ind),
            "type": "SCALAR"
        })

        gltf_prims.append({
            "attributes": {
                "POSITION": pos_acc,
                "NORMAL": norm_acc,
                "TEXCOORD_0": uv_acc
            },
            "indices": ind_acc,
            "material": mat_idx
        })

    images = []
    for png_data, mime in [(camo_png, "image/png"), (glove_png, "image/png"), (knuckle_png, "image/png")]:
        img_bv = add_buffer_data(png_data, 0)
        images.append({
            "bufferView": img_bv,
            "mimeType": mime
        })

    meshes = [
        {
            "name": "RightArmMesh",
            "primitives": gltf_prims[0:4]
        },
        {
            "name": "LeftArmMesh",
            "primitives": gltf_prims[4:8]
        }
    ]

    nodes = [
        {
            "name": "TacticalArms",
            "children": [1, 2]
        },
        {
            "name": "RightArm",
            "mesh": 0
        },
        {
            "name": "LeftArm",
            "mesh": 1
        }
    ]

    scenes = [{"name": "Scene", "nodes": [0]}]

    gltf_dict = {
        "asset": {"version": "2.0", "generator": "TacticalAimArmGenerator"},
        "scene": 0,
        "scenes": scenes,
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "textures": textures,
        "images": images,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_data)}]
    }

    json_str = json.dumps(gltf_dict)
    json_bytes = json_str.encode('utf-8')
    while len(json_bytes) % 4 != 0:
        json_bytes += b' '

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_data)

    glb_header = struct.pack('<4sII', b'glTF', 2, total_len)
    json_header = struct.pack('<I4s', len(json_bytes), b'JSON')
    bin_header = struct.pack('<I4s', len(bin_data), b'BIN\x00')

    with open('assets/characters/first_person_arms/tactical_arms.glb', 'wb') as f:
        f.write(glb_header)
        f.write(json_header)
        f.write(json_bytes)
        f.write(bin_header)
        f.write(bin_data)

    print("Successfully built tactical_arms.glb! Total bytes:", total_len)

build_tactical_arms_glb()
