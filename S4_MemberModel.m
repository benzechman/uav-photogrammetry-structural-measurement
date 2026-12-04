%% ========================================================================
%  S4 / 5  -  MEMBER MODEL: PATCHES -> MEMBERS (AXIS, ENDPOINTS, LENGTH, SECTION)
%  Script file : S4_MemberModel.m
%  Version     : 1.2   (2026-10-21, 4.2b through-joint chaining + composite grouping; 1.1 = 2026-09-26 review
%                        fixes, archived as Archive (frozen versions)/S4_MemberModel_v1.1.m; 1.0 = first build against
%                        SPEC_S4.md; consumes S1_LoadClean v5.2 / S2_Segment v5.2 / S3_SurfacePatches v1.1 outputs)
%  CHANGELOG 1.2 (first real-scan field test, 2026-10-20: the West side of the water tower, cut from
%  FullWaterTower.xyz; 381 Clayton Lab/2. Pipeline/Field Tests (2026-10-20))
%    - Real built-up steel members came out as several pieces: each tower leg (two angles plus lacing, about
%      0.53 m wide) as 2-3 parallel lines 0.08-0.43 m apart with short fragments beside them, and pieces of one
%      line broken where a strut or brace frames in (collinear end-to-end gaps 0.00-0.44 m; the next gaps on that
%      scan are >= 1.04 m, distinct members).  Synthetic V1-V5 for comparison: distinct parallel members are
%      >= 1.67 m (V1-V3) / 0.80 m (V4-V5) apart.  New step 4.2b, between the re-validation and bridging:
%      THROUGH-JOINT CHAINING (a merge, like 4.1's): two members of one S2 cluster, axes within CHAIN_ANGLE_DEG,
%        both ends of the shorter within CHAIN_DC_M of the longer's line, overlapping < 50 %, end gap
%        <= CHAIN_GAP_M, and a gap > d_l only where another member FRAMES INTO it (one of its ends within
%        CHAIN_CROSS_M of the gap centre, its axis through the gap), so bridging gives that member its node on the
%        chained member.  One merge per pass, most parallel first, refitted on its points (irls_axis) and UNDONE
%        (those two member states never offered again) when the refit axis turns > CHAIN_ANGLE_DEG off either
%        piece or the merged member fails a re-validation test.  Flag BRIDGED_JOINT; joint_gap_m = bridged length.
%      COMPOSITE GROUPING (no merge): members within COMP_ANGLE_DEG, the shorter overlapping the longer by
%        >= COMP_OVERLAP_MIN and by >= 2 x their spacing, axis-to-axis <= COMP_DC_M and CONNECTED in >= COMP_LINK_FRAC of the overlap bins
%        (side_link: section boxes <= 2 bins apart along r's own section axes, or >= 2 unassigned non-ground
%        points between them: lacing, which S2 labels clutter / fragment); any S2 clusters.  Connected components
%        are the composite members: member_table.composite_id, and 4.3b writes one row per composite to
%        S4_composite_table.csv (centre line, ends, outer width / depth from the union of its LINES' 4.3 section
%        boxes, lines = members >= COMP_LINE_FRAC of its length, nodes, confidence).  The members keep their own
%        axes, sections and nodes: bridging and sizing stay the tested 1.1 path.
%    - Why grouping and not merging (four review rounds, every finding reproduced on synthetic hollow boxes and
%      angles with the production code pasted verbatim, Regression S4 v1.2 (2026-10-21)/review bench): merging
%      the lines of a leg into one member needs a new axis model (a line fit tilts across staggered lines and
%      locks onto the densest), and then every later step (section centre, box and slice widths, bridging
%      reach and node linking, joint extension, held-back boxes, confidence) must treat the member as a wide
%      built-up section; each round fixed the last and found the next (nodes lost or split at a leg, oblique
%      braces over-charged, widths = line spacing, angle-section offsets).  A read-only screen of the v1.1 West
%      inputs also showed the legs split across S2 clusters and 6 of 7 'composites' being one line plus
%      fragments.  Grouping keeps the measured lines and reports the built-up member beside them.
%    - Review findings kept in this design: separating-axis contact (a ladder 0.09-0.14 m in front of a leg is
%      not contact), only UNASSIGNED points count as lacing (other members between two lines make a truss: joist
%      chords, three rails and a ladder cage stayed apart), the undo plus member-state exclusion key (the result
%      no longer depends on S3's patch numbering), the crossing member must end at the joint (a post 0.75 m away
%      or a diagonal passing mid-span no longer bridges an open gap or loses the joint node), CHAIN_ANGLE_DEG
%      1.5 and CHAIN_DC_M 0.10 (a polygonal chord kinked >= 2 deg stays apart; on the West screen chaining at up
%      to 4 deg moved a 21 m chain 0.03-0.05 m off its pieces and cost the middle strut its node).
%    - Round 5 (the grouping design: code, scene replay, read-only screen of the four v1.1 field inputs; GROUP off
%      reproduced the saved v1.1 results on all four; chaining kept every node and bridged end there): side_link
%      no longer fails with exactly one stray point; joint_crossed also needs the member's end within bridging
%      reach (d_b along its own axis), so no chain is left without the joint node; grouping tests pairs nearest
%      first and each unassigned point counts for the nearest pair only (a ladder with rungs in front of a laced
%      leg had joined it through the diagonal pairs), and pairs whose axes cross inside the overlap (narrow X) are
%      skipped; the composite section is measured in one frame per composite (the truss cluster's; a side
%      cluster's tilted frame gave the West legs 0.39-0.42 m for 0.52-0.57 m), with frame_cluster and
%      multi_line_m columns; node_span counts only nodes at the composite; COMP_LINE_FRAC is a stage-3 parameter;
%      a GROUP_ENABLED = false run deletes a stale S4_composite_table.csv.
%    - Known limits (members and composites stay reviewable): dense infill (mesh, balusters, vines) between two
%      separate parallel members <= 0.50 m apart reads as lacing and groups them, and a parallel item within
%      about 2 bins of a line (conduit, cable tray) counts as contact; battens spaced wider than their own width
%      rarely reach 50 %, and shallow lacing across a gap just over the contact distance can miss; lacing that
%      S3 / 4.1 absorbed into the lines themselves does not count, so a leg corner line can stay ungrouped; a leg
%      whose lines neither chain nor overlap across a joint comes out as two composites (above and below);
%      n_lines = 1 rows are one line with fragments beside it; a composite's width / depth are the outer box of
%      its lines' 4.3 sections (seed extents where unresolved) over its whole length (multi_line_m says where
%      >= 2 lines exist), measured across (width) and through (depth) the structure plane of frame_cluster, not
%      a fit of the built-up section: a leg whose square section is turned to the face reads up to its diagonal
%      (read-only West screen: 0.57 x 0.79 m for a leg about 0.55 m wide; a min-area rotated box did not recover
%      the side because only 2-3 of the 4 corner angles are seen); kinks under CHAIN_ANGLE_DEG are chained and move
%      joint nodes by about 1 cm; a chained member crossed at the joint by a through member keeps no node there
%      (S4 makes nodes at member ends only).
%      GROUP_ENABLED = false reproduces 1.1 on every 1.1 column and variable (V1-V5 regression: member tables,
%      step logs and S5 scores identical); it adds three all-zero member_table columns and new .mat variables.
%  CHANGELOG 1.1 (9 confirmed review findings; each reproduced on the v1.0 V1-V5 outputs first, then fixed and
%  re-scored with the fixed harness scratchpad/s4/test_S4.m, md5 8a373885...; values V1/V2/V3/V4/V5, v1.0 -> 1.1)
%    - box_fit (HIGH): an edge pair counted as resolved with one edge carrying no data; the pooled fit then moved a
%      V5 axis 0.19 m off its member (edge support 0.018, b - a = 1.56 x (p98 - p2), centre shift 0.186 m against a
%      seed half extent of 0.114 m).  Now also required: min(w_u + w_a, w_u + w_b) >= BOX_EDGE_MIN (0.1; genuine
%      pooled fits V1-V5 >= 0.418) and b - a <= p98 - p2; the 4.2 section-centre shift only when |(a + b)/2| <= the
%      seed half extent; pooled fits must also beat one spike + uniform background (BOX_SB_K, BIC).  That last test
%      on the SLICES too was measured and rejected (V4 n_width_nan 0 -> 1, V2 / V3 depth errors up).  V5
%      axis_off_max .190 -> .072 m, width |err| max .091 -> .051 m, n_width_nan 4 -> 3.
%    - 4.2 re-validation (medium): the 4.1 member tests were never re-applied to the 4.2 fit; V4 member 10 (101
%      points, 52 JOINT) came out 0.31 m long along the plane normal with both ends on one node.  Now a member whose
%      non-JOINT subset axis is > ANGLE_MAX_DEG off the direction of all its points (not direction-defined), whose
%      p1-p99 extent along the 4.2 axis is < MEMBER_MIN_L_SGRID s_grid, or (truss cluster) whose axis is within
%      ANGLE_MAX_DEG of the plane normal is absorbed whole (4.1 rule) or dropped, then members are renumbered.
%      V4: member 10 absorbed by the top chord (truss members 10 -> 9, F1_iou50 .947 -> 1); V5: a 189-point brace
%      fragment (4.1 length .89 m from outlier-driven p1-p99 on 118 points, .60 m on the 4.2 axis) dropped (truss
%      members 11 -> 10, F1_iou50 .800 -> .842; that brace's coverage .817 -> .620 = coverage_min, assigned_frac
%      .944 -> .933).  The refit-on-all-points and trimmed-length variants were measured and rejected (header of 4.2).
%    - bridging (medium): an end took the bridge nearest along its own axis even when the foot lay on the partner's
%      extension, and a lone end made a node of its own (3 single-member nodes on V5).  The ranking key adds the
%      distance of the foot beyond the partner's [A, B]; a node needs >= 2 members, else the end stays OPEN_END.
%    - joint-zone extension (medium): an end that OVERHANGS its node (node foot inside the own-point interval: chord
%      ends past their end posts) was never extended, so chords stopped where S3 handed the end cap to the post (V1
%      chord ends 17-74 mm short).  Such an end now moves outward (<= d_b) through contiguous bins of in-band JOINT
%      points outside every partner's section box, each bin >= OCC_FRAC x the member's median occupied-bin count;
%      E.ext = node distance + extension.  |L_obs| rel median .0058/.0055/.0037 -> .0051/.0038/.0030 (V1-V3),
%      endpoint error max .074/.057/.073 -> .036/.027/.045 m; V4 / V5 ends unchanged (the rule blocks clutter).
%    - depth (low): NaN + DEPTH_UNOBSERVED whenever < half the slices resolved it, even with a resolved pooled fit.
%      Width and depth now share one rule (section_value): median of the resolved slices, else the pooled fit, else
%      NaN; *_SPARSE when < half the slices resolve it; NaN only when nothing saw a second face.  n_depth_nan 1/2
%      -> 0/0 (V4 / V5).
%    - width CV (low): one resolved slice gave width_cv = 0 (full section confidence).  Now NaN + WIDTH_SINGLE_SLICE;
%      an undefined CV counts 0.5 in c_sec.
%    - checkpoints (low, 2 findings): OCC_BIN_SGRID sets the 4.1 occluded-gap bin but was only a stage-2 parameter;
%      a RUN_STAGE = 2 resume with a changed value reused the old grouping.  Now in STAGE1_NAMES (errors by name).
%    - LOW_POINTS (low): "n < 50" could never fire (every member has >= MEMBER_MIN_PTS = 50 points, and points are
%      only ever added after 4.1).  MEMBER_MIN_PTS now cites SPEC_S4 4.1; LOW_POINTS is n < LOW_SUPPORT_FRAC x rho
%      L_obs w (fewer points than one fully sampled face, notes H support n_ref); it fires on none of V1-V5 (min
%      ratio 2.8).
%    Gates unchanged: pass_members / pass_length 1 on V1-V3, pass_orient / runtime / contract 1 on V1-V5,
%    pass_adjacent 1 on V4-V5, resume_ok (V1) 1, deps MATLAB, no colour; RUN_STAGE = 2 / 3 on V4 (with a demotion)
%    also reproduces the full run bit for bit.  The MERGE_SCALE SWEEP block below holds the v1.0 measurements.
%    - Merge thresholds re-swept ONE AT A TIME on this 1.1 code (SWEEP 2026-09-26 blocks at ANGLE_MAX_DEG, DC_KSIGMA
%      and DL_SGRID; tuned on V1-V3, judged on V4-V5): angle 10 / 20 deg and d_c x4/3 leave member_id and member_table
%      bit for bit unchanged on V1-V5; d_c x2/3 splits V1 / V2 / V5 (pass_members 0 on V1-V2); d_l x3/4 and x5/4 leave
%      every merge unchanged and only move leftover absorptions (mixed on both halves).  Every default kept.  Comment
%      only: the code, the defaults and every output are unchanged (production outputs = harness run, bit for bit).
%  CHANGELOG 1.0 (first build; every finding below was measured on the real V1-V5 S1/S2/S3 outputs
%  with the fixed harness scratchpad/s4/test_S4.m, md5 8a373885..., tune V1-V3 / test V4-V5)
%    - GROUPING FROM member_patch.  The S3 pieces are pure (piece purity .93-1.00 against harness
%      truth on V1) and already whole for chords and posts; braces arrive as two halves split at
%      the X crossing plus 0.2-0.6 m fragments.  Initial segments 21/27/18/50/88 (V1-V5); stage 1
%      (adjacent) merges 9/12/5/16/18, stage 2 (all pairs) 0/0/1/2/2; leftovers absorbed 3/6/3/14/31,
%      dropped 0/0/0/2/17.  Measured separations: true same-member pairs within 15 deg have in-plane
%      crosswise <= 0.066 m (large pieces) and gaps <= 0.27 m (brace halves, V3); distinct parallel
%      members are >= 1.5 m apart, so Noichl's 0.10 m transfers.  The crosswise test is split into
%      in-plane / out-of-plane parts because the faces of one bar sit up to one depth (0.30 m) apart
%      out of plane (a single 3D 0.10 m test would refuse front vs back face pieces).
%    - AXIS: smooth-weight IRLS (Tukey on the distance to the line) DRIFTS on hollow box surfaces:
%      a line tilted across the section hugs one face at each end and is self-reinforcing.  V1
%      posts / braces were off by 1.9-4.2 deg (median 2.82 deg, pass_orient 0) while a plain SVD on
%      the same points gave 0.03-0.67 deg.  Replaced by hard 0/1 weights (SVD refit on the points
%      within half the section diagonal + 2 sigma, radius re-estimated from the inliers): V1-V5
%      orientation median 2.82/1.64/1.34/0.85/2.18 -> 0.22/0.21/0.29/0.56/1.51 deg.
%    - ABSORPTION RANGE: leftovers absorbed within the member's axial extent + d_b pulled clutter
%      blobs beyond member ends into V4/V5 posts (end_post_R 3.9 / 4.3 deg tilt, axis past the
%      chord); + d_l instead (V5 orientation median 1.98 -> 1.51 deg; V1-V3 unchanged).
%    - L_obs AND THE JOINT ZONE: the part of a brace / post inside a chord joint is sampled (SPEC_S3
%      section 8) but S3 attaches most of it to the chord, so own-point ends stop at the chord face:
%      L_own is -3..-9 % on braces and -13..-15 % on vertical_C (V1-V3 |L| median 3.0/5.1/2.2 %,
%      V2 failing on one bin of end_post_R).  Adding every in-band JOINT point instead overshoots
%      past the node at V3+ (+14 % on posts).  Adopted: a BRIDGED end moves outward through
%      contiguous 2 s_grid bins holding in-band JOINT points, never past its node foot (13/13/12/14/6
%      ends extended, median 0.04-0.08 m): |L_obs| median .006/.006/.004/.007 (V1-V4); the own-point
%      length stays in the table (L_own_m); gaps / coverage refer to the own-point interval.
%    - SECTION: a box-profile ML fit (uniform (x) N + two edge spikes) is needed because 60 % of a
%      chord's points in V are the top / bottom faces seen face-on (spikes at the edges); width /
%      depth errors |median| <= 1.0 / 0.5 mm on V1-V3, 4.3 / 0.2 mm on V4.  One slice at a brace
%      X-crossing (faces partly hidden) gave 0.072 m among 0.119 m: WIDTH_UNSTABLE uses the robust
%      CV (1.4826 MAD / median), not std / mean.
%    - DEFENSIVE (synthetic V3 variants, scratchpad/s4/build/dev/defensive.m): empty adjacency,
%      all-NaN normal_angle_deg, a 2-point S2 cluster with no patches, a 2-point patch and a
%      no-structure input all run; the no-structure input first failed (accumarray cell of an
%      empty patch set; a 1 x 0 n_patches column) - fixed.  RUN_STAGE = 2 with a changed stage-1
%      parameter errors by name; stage-3 parameters are free on resume.
%    - KNOWN LIMITS (V5, report only): the top chord has a 1.8 m hole between its two long pieces
%      and two brace halves are 0.7 m apart across the crossing (> d_b), so V5 keeps 11 truss
%      members (TP_iou50 8/9, |L_obs| median 21 %); width is unresolved on 10 of 20 members at
%      sigma 0.032 m on 0.12 m faces (DEPTH_UNOBSERVED / NaN widths are reported, not guessed).
%  ========================================================================
%  PIPELINE MAP (Fall 2026 restructure: old Stages 1-6 -> S1-S4, + S5)
%    S1  S1_LoadClean        load, fixed origin, spacing, point-level cleaning
%    S2  S2_Segment          ground removal, object clustering, clutter rejection
%    S3  S3_SurfacePatches   normals | region growing + direction split | patch features
%    S4  S4_MemberModel      4.1 grouping | 4.2 axis, 4.2b joints / composites, bridging | 4.3 section  <-- THIS
%    S5  S5_Verify           raw errors of S1-S4 against synthetic ground truth + DXF wireframe
%  ========================================================================
%  PURPOSE
%    Merge the deliberately over-segmented S3 patches (8-11 per member, purity
%    .98-.999, no straddles) into MEMBERS, and describe each member by a 3D
%    axis, trimmed endpoints, an observed length (and a node-to-node length
%    where both ends bridge to neighbouring members), and a width / depth from
%    perpendicular slices.  Nothing else: no type label, no section properties
%    (locked scope).
%
%  INPUT   : S1_clean.mat     pts_clean (n x 3 local), spacing (s_grid, rho), origin, meta
%            S2_segments.mat  label (1 = structure), cluster_id, noise_sigma, meta
%            S3_patches.mat   patch_id, member_patch, is_joint, assign_step, offset_flag,
%                             offset_m, patch_table, adjacency, params, spacing, meta
%            default: newest <script_dir>/outputs/*/S3_patches.mat whose folder also
%            holds S1_clean.mat and S2_segments.mat; PIPELINE_S3_FILE overrides it
%            (PIPELINE_S1_FILE / PIPELINE_S2_FILE default to the same-named files
%            beside the S3 file)
%  OUTPUT  : <out_dir>/S4_members.mat       member_id (n x 1, 0 = none), patch_member
%                                           (P x 1, patch -> member), member_table,
%                                           member_graph (nodes, edges), params, meta,
%                                           origin, spacing, step_log, merge_log; 1.2: grp_log,
%                                           grp_rej (4.2b chains made / undone), comp_pairs,
%                                           composite_table
%            <out_dir>/S4_stage1.mat        checkpoint after 4.1 (grouping)
%            <out_dir>/S4_stage2.mat        checkpoint after 4.2 (axes, endpoints, nodes; 1.2: also
%                                           grp_log, grp_rej, comp_id, comp_pairs)
%            <out_dir>/S4_member_table.csv  one row per member (1.2: + n_through_joint, joint_gap_m,
%                                           composite_id; all 0 with GROUP_ENABLED = false)
%            <out_dir>/S4_composite_table.csv  1.2, GROUP_ENABLED only: one row per composite member
%            <out_dir>/S4_step_log.csv      one row per step (house per-step log)
%            <out_dir>/S4_qa_figure.png     2 x 2 QA figure
%            out_dir = folder of the S3 file unless PIPELINE_OUTPUT_DIR is set
%  RUN_STAGE  1 = 4.1 -> 4.2 -> 4.3 (default) | 2 = 4.2 -> 4.3 from S4_stage1.mat |
%             3 = 4.3 from S4_stage2.mat.  A resumed run reproduces the full run
%             bit-for-bit; a stage-<=k parameter that differs from the checkpoint
%             is an error naming it.
%  ========================================================================
%  WHAT S4 DOES, AND WHAT IT DELIBERATELY DOES NOT DO
%    4.1  GROUPING (merge-only).  Segments start as the S3 member_patch pieces
%         (the 3.2c member-level piece of every patch: multi-face, pure).  Two
%         Noichl (2025) Algorithm-2 aggregation rounds follow: stage 1 over
%         ADJACENT segments only (S3 adjacency table), stage 2 over every
%         same-cluster pair.  Per pass all valid pairs are ranked by the
%         direction angle and ONLY the most parallel one is merged, then the
%         merged segment is refitted.  A pair is valid when:
%           direction   axial angle between the in-plane long directions u
%                       <= ANGLE_MAX_DEG (Noichl 15 deg);
%           crosswise   centre-line distance IN the structure plane <= d_c =
%                       max(DC_MIN_M, DC_KSIGMA sigma) (Noichl 0.10 m), and the
%                       OUT-of-plane offset <= d_c + half the two segments'
%                       out-of-plane extents (faces of one bar sit up to one
%                       section depth apart out of plane; every truss member
%                       shares the plane, so this part only guards clutter);
%           lengthwise  interval gap along the mean direction <= d_l =
%                       max(DL_MIN_M, DL_SGRID s_grid) (Noichl 0.10 m), OR <=
%                       d_b = DB_MAX_M (Noichl bridging 0.30 m) when another
%                       member crosses the gap (the gap is occupied over >=
%                       BRIDGE_OCC_FRAC of its length: an occluded, not an
%                       empty, gap - the brace halves at an X crossing);
%           residual    in-plane RMS about the merged line <= RES_GUARD x the
%                       larger separate RMS (notes C.5; refuses bent merges);
%           direction-defined: both segments slender (L >= SLENDER_MIN x their
%                       in-plane width) with >= SEG_MIN_PTS points (notes C.4
%                       linearity guard).
%         No normal-angle test: at V4-V5 most S3 normals are ill-conditioned.
%         Never across S2 clusters.  Finally a segment becomes a MEMBER when it
%         is >= MEMBER_MIN_L_SGRID s_grid long with >= MEMBER_MIN_PTS points;
%         smaller leftovers are absorbed WHOLE into the member whose section
%         band holds >= ABSORB_FRAC of their points, or dropped (member_id 0).
%    4.2  AXIS AND ENDPOINTS.  Robust line per member: SVD seed without JOINT
%         and offset-flagged points, then re-weighted refits with HARD 0/1
%         weights (inlier radius = half the section diagonal, seeded from p2-p98
%         extents, + AXIS_KSIGMA sigma; notes D) until the inlier set is stable.
%         Trimmed endpoints by occupancy along the axis (notes E: bin 2 s_grid,
%         first / last bin >= 0.3 x the median occupied count starting a run of
%         >= 2, sub-bin interpolation), coverage and gap list.  RE-VALIDATION
%         (1.1): the 4.1 member tests are re-applied on this fit (direction
%         defined by the member's own points, p1-p99 length, in the truss
%         plane); a failing member is absorbed whole (4.1 rule) or dropped and
%         the members are renumbered.  The axis is moved to the SECTION CENTRE
%         (mid-point of the fitted edges of a pooled box-profile fit, see 4.3,
%         only when that centre lies within the seed half extent); if the depth
%         is not resolved it stays on the face (AXIS_ON_FACE).  BRIDGING (Noichl
%         stage 3): each end looks for non-parallel members (>=
%         BRIDGE_ANGLE_MIN_DEG); the bridge point is the foot of the common
%         perpendicular, accepted within d_b of the end and d_c crosswise; each
%         end takes the bridge nearest along BOTH axes; bridge points within
%         NODE_LINK_DC x d_c form shared NODES (>= 2 members, else the end stays
%         open) at the least-squares closest point to the axes involved.  L_node
%         = |node_B - node_A| when both ends are bridged.  JOINT-ZONE
%         EXTENSION of bridged ends: towards the node through in-band JOINT
%         points, or, for an end that overhangs its node, past it through
%         in-band JOINT points outside the partners' section boxes (<= d_b,
%         occupancy rule).  HELD-BACK points (structure, patch_id 0) join the
%         member whose section box (+ HELD_KSIGMA sigma) contains them.
%    4.2b (1.2, GROUP_ENABLED; after the re-validation, before the section centre and bridging)
%         THROUGH-JOINT CHAINING merges the pieces of one line broken at a joint (axes within
%         CHAIN_ANGLE_DEG, ends within CHAIN_DC_M of the line, gap <= CHAIN_GAP_M; a gap > d_l
%         only where another member ends at it within bridging reach); COMPOSITE GROUPING (no
%         merge) links parallel members within COMP_DC_M that are connected (contact or lacing
%         between them) into composite members, reported in 4.3b.  Header CHANGELOG 1.2.
%    4.3  SECTION.  Perpendicular slices (Arias 2007) in SLICE_M windows
%         (Svennevig 2015) between the trimmed ends, points within max(w, d) +
%         2 s_grid of a node or an open end excluded.  Per slice and per
%         direction (V = in plane across, W = out of plane) a BOX-PROFILE fit
%         by maximum likelihood (fminsearch): uniform [a, b] convolved with
%         N(0, sigma) (the erf edge profile of notes F, faces seen edge-on)
%         plus two Gaussian spikes at a and b (the faces seen face-on).  Edges
%         at the 50 % crossings are unbiased under Gaussian jitter; p2-p98
%         extents are biased outward by ~4 sigma.  An edge pair counts as
%         resolved only if it beats a single Gaussian (BIC), is >= 2 sigma
%         wide, both edges carry data (>= BOX_EDGE_MIN of the mixture) and the
%         box lies inside the data (b - a <= p98 - p2); the pooled 4.2 fits
%         must also beat one spike + uniform background.  Width and depth
%         alike = median over the resolved slices (robust CV > WIDTH_CV_MAX ->
%         WIDTH_UNSTABLE; CV NaN + WIDTH_SINGLE_SLICE from one slice), else the
%         pooled fit, else NaN (depth: DEPTH_UNOBSERVED, no second face seen
%         anywhere); *_SPARSE when fewer than half the slices resolve it.
%         Confidence = geometric mean of support, coverage, axis inlier
%         fraction, section fit and faces (notes H); review flags.
%    4.3b (1.2) COMPOSITE TABLE: one row per composite (centre line, ends, outer width / depth
%         from its lines' sections, nodes, confidence); its members keep their own rows.
%
%    S4 does NOT type members (no chord / post / brace), compute section
%    properties (A, I, Z) or re-split S3 patches (merge-only; locked scope).
%    S4 does NOT merge across S2 clusters: the V4-V5 adjacent structure (S2
%    cluster 2) is modelled as members of its own (1.2: 4.2b composite GROUPING
%    may span clusters; it does not merge).
%    S4 does NOT use colour: RGB_c / veg_index / I_c are never loaded.
%    S4 does NOT enumerate point pairs: every test is point-to-line or
%    segment-to-segment, so the S1 hash grid is not needed here.
%
%  NOISE ESTIMATE
%    sigma = S3 params.derived.sigma_pre (face-plane residual, ~ .002/.008/.016/
%    .028/.032 m on V1-V5 against true .002/.006/.012/.022/.035), floored at
%    SIGMA_FLOOR_SGRID s_grid; fallbacks sigma_s3, then S2 noise_sigma.  The
%    box-profile fits report their own edge sigma per member (sigma_edge_m).
%
%  SCALE-FREE PARAMETERS
%    Every distance is a multiple of spacing.s_grid or of sigma, logged in
%    metres AND s_grid.  Declared physical (metre) exceptions, all literature
%    floors: DC_MIN_M / DL_MIN_M (Noichl d_max,c / d_max,l = 0.10 m), DB_MAX_M
%    (Noichl d_b,max = 0.30 m), SLICE_M (0.5 m windows, Svennevig 2015).
%    MERGE_SCALE multiplies ANGLE_MAX_DEG, d_c, d_l and d_b together (the
%    x0.5 / x1 / x2 sweep).  1.2: the 4.2b distances CHAIN_DC_M, CHAIN_GAP_M,
%    CHAIN_CROSS_M and COMP_DC_M are physical section-size metres (logged in
%    metres only, not scaled by MERGE_SCALE); 4.2b also uses d_l (open gap), d_b
%    (bridging reach) and d_c (joint radius), which MERGE_SCALE does scale.
%
%  BASE MATLAB ONLY.  svd, eig, fminsearch, erfc, histcounts, sort, unique,
%    accumarray; nearest-rank percentiles; no randomness (hard-weight IRLS, not RANSAC).
%    matlab.codetools.requiredFilesAndProducts -> 'MATLAB'.
%  ========================================================================

clc; close all;
if exist('PIPELINE_S1_FILE', 'var'),    s1_override    = PIPELINE_S1_FILE;    else, s1_override    = ''; end
if exist('PIPELINE_S2_FILE', 'var'),    s2_override    = PIPELINE_S2_FILE;    else, s2_override    = ''; end
if exist('PIPELINE_S3_FILE', 'var'),    s3_override    = PIPELINE_S3_FILE;    else, s3_override    = ''; end
if exist('PIPELINE_OUTPUT_DIR', 'var'), out_override   = PIPELINE_OUTPUT_DIR; else, out_override   = ''; end
if exist('PIPELINE_PARAMS', 'var'),     param_override = PIPELINE_PARAMS;     else, param_override = struct(); end
clearvars -except s1_override s2_override s3_override out_override param_override
t_start = tic;

%% ---- CONFIGURATION -----------------------------------------------------
SCRIPT_VERSION = '1.2';
script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir), script_dir = pwd; end
cfg_pre__ = who;            % everything defined below (to the next %% block) is a configuration value

% --- Input / output -------------------------------------------------------
%  INPUT_MODE = 'folder' : newest <script_dir>/outputs/*/S3_patches.mat whose folder
%                          also holds S1_clean.mat and S2_segments.mat (choice printed)
%  INPUT_MODE = 'file'   : use S3_FILE (and S1_FILE / S2_FILE, or the files beside S3_FILE)
%  PIPELINE_S1_FILE / PIPELINE_S2_FILE / PIPELINE_S3_FILE / PIPELINE_OUTPUT_DIR override these.
INPUT_MODE = 'folder';
S3_FILE    = fullfile(script_dir, 'outputs', 'greenway_truss_footbridge_V3_MODERATE', 'S3_patches.mat');
S1_FILE    = '';            % '' = S1_clean.mat in the folder of S3_FILE
S2_FILE    = '';            % '' = S2_segments.mat in the folder of S3_FILE
OUTPUT_DIR = '';            % '' = folder of the S3 file
RUN_STAGE  = 1;             % 1 | 2 | 3  (see header)

% --- Noise ----------------------------------------------------------------
SIGMA_SOURCE      = 'sigma_pre';   % S3 params.derived field used as sigma ('sigma_pre' | 'sigma_s3' | 's2')
SIGMA_FLOOR_SGRID = 0.03;          % sigma >= 0.03 s_grid (S1 SOR_SIGMA_FLOOR / S3 v1.1 pattern)

% --- 4.1 grouping (Noichl 2025 Algorithm 2; notes C) ------------------------
USE_MEMBER_PATCH = true;    % start from the S3 member_patch pieces (handoff: strongest grouping hint); false = patches
MERGE_SCALE      = 1;       % sweep multiplier on ANGLE_MAX_DEG, d_c, d_l, d_b together (x0.5 / x1 / x2)
%  SWEEP 2026-09-26 (v1.0 code; fixed harness test_S4.m, params = struct('MERGE_SCALE', X); values V1/V2/V3/V4/V5).
%  Rule (SPEC_S4 8): pass_members and F1_iou50 on V1-V3 first, then orientation and length; test V4-V5.
%    X    truss members    TP_iou50     F1_iou50                  orient median (deg)       |L_obs| median
%    0.5  12/12/10/11/13   7/8/9/9/8    .667/.762/.947/.900/.727  .21/.39/.30/.88/1.42      .013/.012/.021/.032/.328
%    1    9/9/9/10/11      9/9/9/9/8    1/1/1/.947/.800           .22/.21/.29/.56/1.51      .006/.006/.004/.007/.211
%    2    9/9/9/9/10       9/9/9/9/8    1/1/1/1/.842              .22/.21/.29/.56/1.12      .006/.007/.004/.010/.143
%  contract_ok 1 and resume_ok (V1) 1 at every X.  x0.5 fails pass_members on V1-V2 (brace halves and
%  fragments stay apart).  x1 and x2 tie on the tuning sets (V1-V3 identical grouping); x2 generalises
%  better to V4-V5 (V4 9 truss members, V5 one fewer split) but means 30 deg / 0.20 m / 0.60 m, which
%  the tuning sets give no reason to choose.  1 KEPT (Noichl's literature values; tie on V1-V3).
ANGLE_MAX_DEG    = 15;      % Noichl delta-angle max (15 deg); truss: smallest angle between two members at a joint is
                            %   35.9 deg (brace to chord, atan(2.1 / 2.9)); brace to post 54.1 deg
%  SWEEP 2026-09-26 (v1.1 code; fixed harness test_S4.m md5 8a373885..., params = struct('ANGLE_MAX_DEG', X); one
%  parameter at a time from the defaults; tune V1-V3, judge V4-V5; values V1/V2/V3/V4/V5; scratchpad/s4/sweep2).
%    X    truss members  TP_iou50   F1_iou50       orient median (deg)    |L_obs| median            merges (stage 1+2)
%    10   9/9/9/9/10     9/9/9/9/8  1/1/1/1/.842   .22/.21/.29/.56/1.51   .005/.004/.003/.007/.191  9+0 12+0 5+1 16+2 14+4
%    15   9/9/9/9/10     9/9/9/9/8  1/1/1/1/.842   .22/.21/.29/.56/1.51   .005/.004/.003/.007/.191  9+0 12+0 5+1 16+2 18+2
%    20   identical to 15 bit for bit on V1-V5 (merge log, member_id, every member_table column)
%  10: V1-V4 bit-identical to 15; on V5 it refuses the three pairs at 10.4 / 10.6 / 12.5 deg (18 merges instead of 20,
%  in another order) and those pieces are then absorbed whole into the same members, so member_id and member_table are
%  again bit-identical.  The largest merged pair angle at 15 is 9.94/5.97/6.60/7.84/12.46 deg: 10 keeps a 0.06 deg
%  margin on V1 (a tuning set) and none on V5; 20 is 16 deg below the 35.9 deg brace-to-chord angle but buys nothing.
%  Flat over 10-20 on both halves: 15 KEPT (Noichl's value, 5 deg from the largest genuine merge on V1 and 20 deg from
%  the smallest joint angle).  contract_ok 1, resume_ok (V1) 1, deps MATLAB at every X.
DC_MIN_M         = 0.10;    % Noichl d_max,c = 0.10 m (physical floor) ...
DC_KSIGMA        = 3;       %   ... or 3 sigma if larger: d_c = max(DC_MIN_M, DC_KSIGMA sigma)
%  SWEEP 2026-09-26 (v1.1 code, same protocol).  Crosswise multiplier k on d_c: DC_KSIGMA = 3 k AND DC_MIN_M = 0.10 k,
%  so d_c scales by k on every set (at the default the 0.10 m floor binds everywhere: 3 sigma = .007/.023/.049/.083/.097 m).
%    k (d_c)          truss members  TP_iou50   F1_iou50             wmIoU                     orient median          assigned
%    2/3 (0.067 m)    10/11/9/9/11   9/9/9/9/8  .947/.900/1/1/.800   .958/.967/.988/.996/.825  .22/.57/.29/.56/1.51   .996/1.00/1.00/.993/.933
%    1   (0.100 m)    9/9/9/9/10     9/9/9/9/8  1/1/1/1/.842         .965/.978/.988/.996/.832  .22/.21/.29/.56/1.51   .999/1.00/1.00/.993/.933
%    4/3 (0.133 m)    identical to 1 bit for bit on V1-V5 (merge log, member_id, every member_table column)
%    DC_KSIGMA = 4 alone (d_c .100/.100/.100/.111/.129 m): identical to 1 bit for bit.  DC_KSIGMA = 2 alone is the
%    default by construction (2 sigma <= .065 m < the floor), not run.
%  The largest in-plane crosswise distance of a merged pair at the default is .079/.079/.072/.074/.079 m (faces and
%  pieces of one bar): 2/3 refuses genuine merges and fails pass_members on V1-V2 (and splits one more V5 member);
%  4/3 finds no new valid pair (distinct parallel members are >= 1.5 m apart).  1 KEPT (Noichl 0.10 m; 0.021 m margin).
DL_MIN_M         = 0.10;    % Noichl d_max,l = 0.10 m (physical floor) ...
DL_SGRID         = 4;       %   ... or 4 s_grid if larger: d_l = max(DL_MIN_M, DL_SGRID s_grid)  (notes C.3)
%  SWEEP 2026-09-26 (v1.1 code, same protocol).  Lengthwise multiplier k on d_l: DL_SGRID = 4 k AND DL_MIN_M = 0.10 k
%  (the floor never binds: d_l = .130/.135/.150/.154/.178 m at k = 1).  Truss members 9/9/9/9/10, TP_iou50 9/9/9/9/8,
%  F1_iou50 1/1/1/1/.842 and pass_members / pass_orient / pass_length at every k; the merge log is IDENTICAL at every k
%  on V1-V5: every merged pair overlaps, has a gap <= .079 m (below d_l at every k), or has a .116-.285 m gap that
%  also passes the occluded-gap test (<= d_b), so moving d_l does not change the merge set.  d_l acts only
%  through the leftover-absorption range (axial extent +- d_l, 4.1 and the 4.2 re-validation):
%    k (DL_SGRID)  pts moved         assigned                  wmIoU                     orient max (deg)         depth |err| max (mm)
%    3/4 (3)       0/0/16/102/479    .999/1.00/1.00/.993/.921  .965/.978/.988/.996/.825  1.36/.82/.62/3.88/5.26   .4/2.4/3.8/22.1/41.7
%    1   (4)       -                 .999/1.00/1.00/.993/.933  .965/.978/.988/.996/.832  1.36/.82/.81/3.88/5.26   .4/2.4/3.8/33.5/41.7
%    5/4 (5)       0/27/0/164/29     .999/1.00/1.00/.999/.935  .965/.978/.988/.996/.832  1.36/1.32/.81/3.88/5.26  .4/2.4/3.8/33.5/41.7
%  3/4: V3 orientation max .81 -> .62 deg and endpoint max .045 -> .036 m, but V3 depth median -0.5 -> -1.4 mm, V4
%  |L_obs| median .007 -> .009, V5 absorbs 3 fewer leftovers (dropped 17 -> 20; purity .998 -> .992).  5/4: V4 absorbs
%  its 2 dropped leftovers (assigned .993 -> .999) but V2 orientation max .82 -> 1.32 deg and V4 orientation median
%  .56 -> .60 deg.  Neither is better on both halves: 4 KEPT.
DB_MAX_M         = 0.30;    % Noichl d_b,max = 0.30 m: bridging distance (4.2) and the occluded-gap limit (4.1)
BRIDGE_OCC_FRAC  = 0.5;     % a gap d_l < g <= d_b is "occluded" when other structure fills >= 50 % of its 2 s_grid bins
RES_GUARD        = 1.5;     % merged in-plane RMS <= 1.5 x max(separate RMS, sigma)  (notes C.5)
SLENDER_MIN      = 3;       % direction defined: length >= 3 x in-plane width (notes H: SHORT = L < 3 w)
SEG_MIN_PTS      = 15;      % ... and >= 15 points (notes C.4 "small" = n < 15)
MEMBER_MIN_L_SGRID = 15;    % a member is >= 15 s_grid long (0.49 m V1 ... 0.67 m V5) ...
MEMBER_MIN_PTS   = 50;      % ... with >= 50 points (SPEC_S4 4.1: leftovers absorbed or dropped; an extra truss member costs pass_members)
ABSORB_FRAC      = 0.5;     % a leftover joins the member whose section band (+ ABSORB_KSIGMA sigma) holds >= 50 % of it
ABSORB_KSIGMA    = 2;

% --- 4.2 axis, endpoints, bridging, held-back points (notes D, E, C stage 3-4) ---
AXIS_KSIGMA      = 2;       % robust-line inlier radius = half the section diagonal + 2 sigma (notes D: 0.5 max(w,d) + 2 sigma)
AXIS_MAX_ITER    = 20;      % inlier refits (stops earlier when the inlier set no longer changes)
OCC_BIN_SGRID    = 2;       % occupancy histogram bin = 2 s_grid (notes E); also the 4.1 occluded-gap bin -> a stage-1 parameter
OCC_FRAC         = 0.3;     % end bin: count >= 0.3 x the median occupied-bin count ...
OCC_RUN          = 2;       %   ... starting a run of >= 2 such bins
OCC_MIN_BINS     = 10;      % fewer bins -> 2nd / 98th nearest-rank percentiles
BRIDGE_ANGLE_MIN_DEG = 20;  % bridging only to non-parallel members (notes C stage 3)
NODE_LINK_DC     = 2;       % bridge points within 2 d_c form one node
HELD_KSIGMA      = 2;       % held-back points: inside the fitted section box + 2 sigma (notes C stage 4: 0.5 w + 2 sigma)

% --- 4.2b through-joint chaining and composite grouping (1.2; header CHANGELOG 1.2) ---------------
%  Physical metres: section-size scale, like DC_MIN_M and DB_MAX_M.
GROUP_ENABLED    = true;    % false = 1.1 behaviour (no chaining, no composite table)
CHAIN_ANGLE_DEG  = 1.5;     % chaining: axes within 1.5 deg (a polygonal chord kinks >= 2 deg at a joint) ...
CHAIN_DC_M       = 0.10;    % ... both ends of the shorter within 0.10 m (DC_MIN_M) of the longer's line ...
CHAIN_GAP_M      = 0.50;    % ... end gap <= 0.50 m (real joint gaps 0.00-0.44 m; next real gap 1.04 m) ...
CHAIN_CROSS_M    = 0.50;    % ... a gap > d_l only where another member ends within 0.50 m of its centre, its axis through
                            %   it and its end within bridging reach (d_b along its own axis), so bridging gives it a node
COMP_ANGLE_DEG   = 5;       % grouping: axes within 5 deg ...
COMP_DC_M        = 0.50;    % ... axis-to-axis <= 0.50 m (real leg lines 0.08-0.43 m apart; synthetic distinct parallel
                            %   members >= 1.67 m on V1-V3, >= 0.80 m on V4-V5) ...
COMP_OVERLAP_MIN = 0.5;     % ... >= 50 % of the shorter overlapping the longer (chaining: < 50 %) ...
COMP_LINK_FRAC   = 0.5;     % ... and connected in >= 50 % of the overlap bins (the BRIDGE_OCC_FRAC rule).  West v1.1
                            %   members (read only): the two long leg / strut line pairs 0.83, structure points alone 0.13
COMP_LINE_FRAC   = 0.25;    % 4.3b: a composite's section comes from its LINES: physical lines (collinear pieces within d_c)
                            %   whose pieces with section evidence cover >= 25 % of its length (stage-3 parameter)

% --- 4.3 section, confidence, flags (notes F, H) ----------------------------
SLICE_M          = 0.5;     % slice window along the axis (Svennevig 2015 0.5 m windows)
SLICE_MIN_PTS    = 30;      % a slice needs >= 30 points
NODE_EXCL_SGRID  = 2;       % exclude points within max(w, d) + 2 s_grid of a node / open end (notes E)
FIT_SIGMA_MIN    = 0.5;     % box-profile edge sigma >= 0.5 sigma (exact duplicates would collapse a spike)
RESOLVE_KSIGMA   = 2;       % an edge pair is resolved when b - a >= 2 edge sigma and it beats one Gaussian (BIC)
BOX_EDGE_MIN     = 0.1;     % ... and both edges carry >= 10 % of the mixture (uniform + that edge's spike weight); the box
                            %   must also lie inside the data (b - a <= p98 - p2).  Genuine pooled fits V1-V5 >= 0.418
BOX_SB_K         = 1;       % POOLED (axis-centre) fits only: the box must also beat one spike + uniform background by
                            %   > BOX_SB_K log n (BIC, 2 extra parameters): one face + one-sided clutter would otherwise move
                            %   the axis into the clutter (27 % clutter still gives edge support ~0.22).  Not on the slices:
                            %   measured there (1.1 review) it cost a matched V4 member its width (n_width_nan 0 -> 1) and
                            %   raised V2 / V3 depth errors; on the pooled fits it only un-resolves the narrow V4-V5
                            %   adjacent members (w ~ 1.2-1.8 sigma, centre shift <= 3 mm; AXIS_ON_FACE), harness-neutral.
WIDTH_CV_MAX     = 0.2;     % WIDTH_UNSTABLE above (notes F); robust CV = 1.4826 MAD / median over slices
LOW_COVERAGE     = 0.6;     % LOW_COVERAGE below (notes H)
SHORT_WRATIO     = 3;       % SHORT: L_obs < 3 x width (notes H)
LOW_SUPPORT_FRAC = 1;       % LOW_POINTS: n < 1 x rho L_obs w, fewer points than ONE fully sampled face (notes H support
                            %   n_ref; Noichl lost-beam mode).  Not "n < 50": every member has >= MEMBER_MIN_PTS points
                            %   by construction (4.1), so a count rule could never fire.  Fires exactly when c_sup < 1.
AXIS_DISAGREE_DEG = 2;      % Noichl s2 = n1 x n2 check (notes D)
S2_PAIR_TOL_DEG  = 20;      % ... from two well-conditioned face normals 90 +- 20 deg apart
NORMAL_COND_OK   = 3;       % ... S3 normal_cond >= 3 (S3 ILL_COND_NORMAL threshold)

% --- Output ---------------------------------------------------------------
SAVE_FIGURE = true;

CFG_NAMES = setdiff(who, [cfg_pre__; {'cfg_pre__'}]);   % the configuration names above

%% ---- RESOLVE INPUT / OUTPUT --------------------------------------------
% PIPELINE_PARAMS (struct) overrides any configuration value by name, e.g.
%   PIPELINE_PARAMS = struct('MERGE_SCALE', 2);     used by the S4 / S5 sweeps
% Only names in CFG_NAMES are accepted (S1 v5.2 pattern).
ovr_names__ = fieldnames(param_override);
for ovr_i__ = 1:numel(ovr_names__)
    ovr_fn__ = ovr_names__{ovr_i__};
    if ~any(strcmp(ovr_fn__, CFG_NAMES))
        error('S4_MemberModel: unknown parameter override "%s" (not a configuration value).', ovr_fn__);
    end
    eval([ovr_fn__ ' = param_override.(ovr_fn__);']);
    fprintf('Override: %s = %s\n', ovr_fn__, mat2str_any(param_override.(ovr_fn__)));
end
if any(isfield(param_override, {'S1_FILE', 'S2_FILE', 'S3_FILE'})), INPUT_MODE = 'file'; end
if ~isempty(s3_override)
    S3_FILE = char(s3_override);
elseif strcmpi(INPUT_MODE, 'folder')
    S3_FILE = newest_s3(fullfile(script_dir, 'outputs'));
elseif ~strcmpi(INPUT_MODE, 'file')
    error('S4_MemberModel: INPUT_MODE must be ''folder'' or ''file''.');
end
if ~isempty(s1_override), S1_FILE = char(s1_override); end
if ~isempty(s2_override), S2_FILE = char(s2_override); end
if isempty(S1_FILE), S1_FILE = fullfile(fileparts(S3_FILE), 'S1_clean.mat'); end
if isempty(S2_FILE), S2_FILE = fullfile(fileparts(S3_FILE), 'S2_segments.mat'); end
for f__ = {S1_FILE, S2_FILE, S3_FILE}
    if ~isfile(f__{1}), error('S4_MemberModel: input file not found:\n  %s', f__{1}); end
end
if ~isempty(out_override), OUTPUT_DIR = char(out_override); end
if isempty(OUTPUT_DIR), OUTPUT_DIR = fileparts(S3_FILE); end
if ~isfolder(OUTPUT_DIR), mkdir(OUTPUT_DIR); end
if ~(isscalar(RUN_STAGE) && any(RUN_STAGE == [1 2 3])), error('S4_MemberModel: RUN_STAGE must be 1, 2 or 3.'); end
if ~any(strcmpi(SIGMA_SOURCE, {'sigma_pre', 'sigma_s3', 's2'})), error('S4_MemberModel: SIGMA_SOURCE must be ''sigma_pre'', ''sigma_s3'' or ''s2''.'); end
if ~(isscalar(MERGE_SCALE) && MERGE_SCALE > 0), error('S4_MemberModel: MERGE_SCALE must be a positive scalar.'); end

% Every configuration value as actually used (after overrides and input resolution).
params = struct();
for cfg_i__ = 1:numel(CFG_NAMES), params.(CFG_NAMES{cfg_i__}) = eval(CFG_NAMES{cfg_i__}); end
% OCC_BIN_SGRID is a stage-1 parameter too: thr.bin is the histogram bin of the occluded-gap test in test_pair (4.1).
STAGE1_NAMES = {'SIGMA_SOURCE', 'SIGMA_FLOOR_SGRID', 'USE_MEMBER_PATCH', 'MERGE_SCALE', 'ANGLE_MAX_DEG', 'DC_MIN_M', ...
    'DC_KSIGMA', 'DL_MIN_M', 'DL_SGRID', 'DB_MAX_M', 'BRIDGE_OCC_FRAC', 'RES_GUARD', 'SLENDER_MIN', 'SEG_MIN_PTS', ...
    'MEMBER_MIN_L_SGRID', 'MEMBER_MIN_PTS', 'ABSORB_FRAC', 'ABSORB_KSIGMA', 'OCC_BIN_SGRID'};
STAGE2_NAMES = {'AXIS_KSIGMA', 'AXIS_MAX_ITER', 'OCC_BIN_SGRID', 'OCC_FRAC', 'OCC_RUN', 'OCC_MIN_BINS', ...
    'BRIDGE_ANGLE_MIN_DEG', 'NODE_LINK_DC', 'HELD_KSIGMA', 'FIT_SIGMA_MIN', 'RESOLVE_KSIGMA', 'NODE_EXCL_SGRID', 'SLICE_MIN_PTS', ...
    'BOX_EDGE_MIN', 'BOX_SB_K', 'GROUP_ENABLED', 'CHAIN_ANGLE_DEG', 'CHAIN_DC_M', 'CHAIN_GAP_M', 'CHAIN_CROSS_M', ...
    'COMP_ANGLE_DEG', 'COMP_DC_M', 'COMP_OVERLAP_MIN', 'COMP_LINK_FRAC'};
params_stage1 = sub_struct(params, STAGE1_NAMES);
params_stage2 = sub_struct(params, STAGE2_NAMES);

fprintf('=== S4 MEMBER MODEL  (v%s) ===\n', SCRIPT_VERSION);
fprintf('S1    : %s\nS2    : %s\nS3    : %s\nOutput: %s\nRUN_STAGE = %d\n', S1_FILE, S2_FILE, S3_FILE, OUTPUT_DIR, RUN_STAGE);

%% ---- LOAD S1 / S2 / S3 ------------------------------------------------------
% RGB_c is deliberately NOT loaded (class-coded colours = answer key).
S1 = load(S1_FILE, 'pts_clean', 'spacing', 'origin', 'meta');
S2 = load(S2_FILE, 'label', 'cluster_id', 'noise_sigma', 'meta');
S3 = load(S3_FILE, 'patch_id', 'member_patch', 'is_joint', 'assign_step', 'offset_flag', 'offset_m', 'patch_table', ...
          'adjacency', 'params', 'spacing', 'meta');
for req = {'pts_clean', 'spacing', 'origin'}
    if ~isfield(S1, req{1}), error('S4_MemberModel: S1 file has no variable "%s".', req{1}); end
end
for req = {'label', 'cluster_id', 'noise_sigma'}
    if ~isfield(S2, req{1}), error('S4_MemberModel: S2 file has no variable "%s".', req{1}); end
end
for req = {'patch_id', 'member_patch', 'is_joint', 'offset_flag', 'patch_table', 'adjacency'}
    if ~isfield(S3, req{1}), error('S4_MemberModel: S3 file has no variable "%s".', req{1}); end
end
P = double(S1.pts_clean);
n = size(P, 1);
if size(P, 2) ~= 3, error('S4_MemberModel: pts_clean must be n x 3.'); end
if numel(S2.label) ~= n
    error('S4_MemberModel: S2 label has %d entries but S1 pts_clean has %d rows (mismatched S1/S2 pair).', numel(S2.label), n);
end
if numel(S3.patch_id) ~= n
    error('S4_MemberModel: S3 patch_id has %d entries but S1 pts_clean has %d rows (mismatched S1/S3 pair).', numel(S3.patch_id), n);
end
if isfield(S3, 'meta') && isfield(S3.meta, 's2_file') && ~strcmp(canon_path(S3.meta.s2_file), canon_path(S2_FILE))
    fprintf('  WARNING: S3 was run on %s,\n           this run pairs it with %s.\n', S3.meta.s2_file, S2_FILE);
end
origin = double(S1.origin(:)');
spacing = S1.spacing;
s_grid = spacing.s_grid;  rho = spacing.rho;
lab = double(S2.label(:));  cid = double(S2.cluster_id(:));
isS = lab == 1 & cid > 0;
n_structure = sum(lab == 1);
pid = double(S3.patch_id(:));  pid(~isS) = 0;
mpc = double(S3.member_patch(:));
isJ = logical(S3.is_joint(:));  offF = logical(S3.offset_flag(:));
PT = S3.patch_table;  np3 = height(PT);
clusters = reshape(unique(cid(isS)), 1, []);
if isfield(S1, 'meta') && isfield(S1.meta, 'dataset'), dataset_name = S1.meta.dataset;
else, [~, dataset_name] = fileparts(fileparts(S3_FILE)); end

% noise estimate (header NOISE ESTIMATE)
sig_floor = SIGMA_FLOOR_SGRID * s_grid;
sig_cands = struct('sigma_pre', NaN, 'sigma_s3', NaN, 's2', double(S2.noise_sigma));
if isfield(S3, 'params') && isfield(S3.params, 'derived')
    for f__ = {'sigma_pre', 'sigma_s3'}
        if isfield(S3.params.derived, f__{1}), sig_cands.(f__{1}) = double(S3.params.derived.(f__{1})); end
    end
end
sigma = sig_cands.(lower(SIGMA_SOURCE));  sigma_source = lower(SIGMA_SOURCE);
for f__ = {'sigma_pre', 'sigma_s3', 's2'}
    if isfinite(sigma) && sigma > 0, break; end
    sigma = sig_cands.(f__{1});  sigma_source = f__{1};
end
if ~(isfinite(sigma) && sigma > 0), sigma = sig_floor;  sigma_source = 'floor'; end
sigma = max(sigma, sig_floor);

% thresholds (MERGE_SCALE applies to the four merge thresholds together)
thr = struct();
thr.angle = ANGLE_MAX_DEG * MERGE_SCALE;
thr.dc = max(DC_MIN_M, DC_KSIGMA * sigma) * MERGE_SCALE;
thr.dl = max(DL_MIN_M, DL_SGRID * s_grid) * MERGE_SCALE;
thr.db = DB_MAX_M * MERGE_SCALE;
thr.occ_frac = BRIDGE_OCC_FRAC;  thr.res_guard = RES_GUARD;  thr.sigma = sigma;
thr.slender = SLENDER_MIN;  thr.seg_min = SEG_MIN_PTS;  thr.bin = OCC_BIN_SGRID * s_grid;  thr.s_grid = s_grid;

fprintf('Points: %d | structure %d in %d clusters | %d S3 patches | s_grid = %.4f m | rho = %.0f pts/m^2 | sigma = %.4f m (%.2f s_grid, %s) | %s\n', ...
        n, n_structure, numel(clusters), np3, s_grid, rho, sigma, sigma / s_grid, sigma_source, dataset_name);
fprintf('Merge thresholds (x%g): angle %.1f deg | d_c %.3f m (%.2f s) | d_l %.3f m (%.2f s) | d_b %.3f m (%.2f s)\n', ...
        MERGE_SCALE, thr.angle, thr.dc, thr.dc / s_grid, thr.dl, thr.dl / s_grid, thr.db, thr.db / s_grid);

% structure-plane frame per S2 cluster (smallest PCA axis = plane normal)
cl = cluster_frames(P, isS, cid, clusters);
stage_rt = nan(1, 3);
identity = struct('s3_file', S3_FILE, 'n_points', n, 'n_patches', np3, 'n_structure', n_structure, ...
                  'patch_fp', int32(pid), 'struct_cid', int32(cid .* isS));

%% ---- 4.1 GROUPING: PATCHES -> SEGMENTS -> MEMBERS ----------------------------
if RUN_STAGE <= 1
    t1 = tic;
    fprintf('\n[ 4.1 GROUPING ]\n');
    log1 = {};
    % ---- initial segments: S3 member_patch pieces (or patches), split by S2 cluster
    pcl = zeros(np3, 1);                            % S2 cluster of each patch
    ppc = zeros(np3, 1);                            % member_patch piece of each patch
    pidx = cell(max(np3, 1), 1);
    if any(pid > 0), pidx = accumarray(pid(pid > 0), find(pid > 0), [max(np3, 1) 1], @(x) {x}); end   % no structure: all empty
    for p = 1:np3
        ii = pidx{p};
        if isempty(ii), continue; end
        pcl(p) = mode(cid(ii));
        if USE_MEMBER_PATCH, ppc(p) = mode(mpc(ii)); else, ppc(p) = p; end
    end
    ppc(ppc <= 0 & pcl > 0) = max([ppc; 0]) + find(ppc <= 0 & pcl > 0);   % a patch without a piece: its own segment
    key = [pcl, ppc];
    ok_p = pcl > 0;
    [ukey, ~, seg_of_patch_ok] = unique(key(ok_p, :), 'rows');
    seg_of_patch = zeros(np3, 1);  seg_of_patch(ok_p) = seg_of_patch_ok;
    nseg = size(ukey, 1);
    seg = struct('patches', cell(nseg, 1), 'idx', [], 'cl', 0, 'alive', true, 'st', []);
    for s = 1:nseg
        seg(s).patches = find(seg_of_patch == s);
        seg(s).idx = sort(vertcat(pidx{seg(s).patches}));
        seg(s).cl = ukey(s, 1);
        seg(s).st = seg_stats(P(seg(s).idx, :), cl_normal(cl, seg(s).cl), thr);
    end
    n_seg0 = nseg;
    fprintf('  %d initial segments (%s) from %d patches; %d direction-defined (slender >= %g, >= %d pts)\n', nseg, ...
            ternary_str(USE_MEMBER_PATCH, 'S3 member_patch pieces', 'S3 patches'), sum(pcl > 0), ...
            sum(arrayfun(@(x) x.st.defined, seg)), SLENDER_MIN, SEG_MIN_PTS);
    log1(end + 1, :) = {'4.1 initial segments', sum(pcl > 0), nseg, 0, sprintf(['%s; %d direction-defined (length >= %g x in-plane width, ' ...
        '>= %d pts); sigma %.4f m = %.2f s_grid (%s)'], ternary_str(USE_MEMBER_PATCH, 'S3 member_patch pieces split by S2 cluster', ...
        'S3 patches'), sum(arrayfun(@(x) x.st.defined, seg)), SLENDER_MIN, SEG_MIN_PTS, sigma, sigma / s_grid, sigma_source)};

    % ---- stage 1: adjacent segments only; stage 2: every same-cluster pair (Noichl Algorithm 2)
    adjS = false(nseg);
    A3 = S3.adjacency;
    if height(A3) > 0
        sa = seg_of_patch(A3.patch_a);  sb = seg_of_patch(A3.patch_b);
        k = sa > 0 & sb > 0 & sa ~= sb;
        adjS(sub2ind([nseg nseg], sa(k), sb(k))) = true;  adjS = adjS | adjS';
    end
    merge_log = zeros(0, 8);                        % [stage pass n_alive i j angle d_c_in gap]
    [seg, merge_log, n_m1] = aggregate(seg, adjS, 1, P, cl, thr, merge_log);
    fprintf('  stage 1 (adjacent pairs): %d merges -> %d segments\n', n_m1, sum([seg.alive]));
    log1(end + 1, :) = {'4.1 stage-1 merges (adjacent)', nseg, sum([seg.alive]), 0, sprintf(['%d merges, one per pass, most parallel first; ' ...
        'angle <= %.1f deg, d_c(in plane) <= %.3f m = %.2f s_grid, d_c(out) <= d_c + half the out-of-plane extents, ' ...
        'gap <= d_l %.3f m = %.2f s_grid (or <= d_b %.3f m = %.2f s_grid if occluded >= %.0f %%), merged RMS <= %.1f x'], ...
        n_m1, thr.angle, thr.dc, thr.dc / s_grid, thr.dl, thr.dl / s_grid, thr.db, thr.db / s_grid, 100 * BRIDGE_OCC_FRAC, RES_GUARD)};
    n_alive1 = sum([seg.alive]);
    [seg, merge_log, n_m2] = aggregate(seg, true(nseg), 2, P, cl, thr, merge_log);
    fprintf('  stage 2 (all same-cluster pairs): %d merges -> %d segments\n', n_m2, sum([seg.alive]));
    log1(end + 1, :) = {'4.1 aggregation passes (all pairs)', n_alive1, sum([seg.alive]), 0, sprintf(['%d merges in %d passes (+1 final pass with ' ...
        'no valid pair); same tests as stage 1'], n_m2, n_m2)};

    % ---- members vs leftovers; leftovers absorbed whole or dropped
    alive = find([seg.alive]);
    Lmin = MEMBER_MIN_L_SGRID * s_grid;
    is_mem = arrayfun(@(s) seg(s).st.L >= Lmin && seg(s).st.n >= MEMBER_MIN_PTS && seg(s).st.defined, alive);
    mem_s = alive(is_mem);  left_s = alive(~is_mem);
    [~, o] = sort(arrayfun(@(s) seg(s).st.n, left_s), 'descend');  left_s = left_s(o);
    n_abs = 0;  n_drop = 0;  n_abs_pts = 0;  n_drop_pts = 0;
    absorb_to = zeros(numel(left_s), 1);
    for q = 1:numel(left_s)
        s = left_s(q);  X = P(seg(s).idx, :);  best = 0;  bestf = 0;
        for m = mem_s
            if seg(m).cl ~= seg(s).cl, continue; end
            st = seg(m).st;  Y = X - st.c;
            t = Y * st.u';  a = Y * st.v';  b = Y * st.w';
            inb = t >= st.lo - thr.dl & t <= st.hi + thr.dl & abs(a - st.a_mid) <= st.hw_in + ABSORB_KSIGMA * sigma & ...
                  abs(b - st.b_mid) <= st.hw_out + ABSORB_KSIGMA * sigma;
            f = mean(inb);
            if f > bestf, bestf = f;  best = m; end
        end
        if best > 0 && bestf >= ABSORB_FRAC
            absorb_to(q) = best;  n_abs = n_abs + 1;  n_abs_pts = n_abs_pts + seg(s).st.n;
        else
            n_drop = n_drop + 1;  n_drop_pts = n_drop_pts + seg(s).st.n;
        end
    end
    for q = 1:numel(left_s)                         % frames fixed above: absorption order cannot matter
        s = left_s(q);  m = absorb_to(q);
        if m > 0
            seg(m).patches = sort([seg(m).patches; seg(s).patches]);
            seg(m).idx = sort([seg(m).idx; seg(s).idx]);
        end
        seg(s).alive = false;
    end
    fprintf('  members: %d segments >= %.3f m (%g s_grid) with >= %d pts | leftovers: %d absorbed whole (%d pts), %d dropped (%d pts)\n', ...
            numel(mem_s), Lmin, MEMBER_MIN_L_SGRID, MEMBER_MIN_PTS, n_abs, n_abs_pts, n_drop, n_drop_pts);
    log1(end + 1, :) = {'4.1 members, leftovers absorbed / dropped', numel(alive), numel(mem_s), numel(mem_s), sprintf(['member: length >= %.3f m = %g s_grid, ' ...
        '>= %d pts, direction-defined; %d leftovers absorbed whole (%d pts; >= %.0f %% inside a member section band + %g sigma, ' ...
        'axial extent + d_l), %d dropped (%d pts, member_id 0)'], Lmin, MEMBER_MIN_L_SGRID, MEMBER_MIN_PTS, n_abs, n_abs_pts, ...
        100 * ABSORB_FRAC, ABSORB_KSIGMA, n_drop, n_drop_pts)};

    % ---- member ids: by S2 cluster, then size (descending), then smallest patch id
    mcl = arrayfun(@(s) seg(s).cl, mem_s(:));  mn = arrayfun(@(s) numel(seg(s).idx), mem_s(:));
    mp0 = arrayfun(@(s) min(seg(s).patches), mem_s(:));
    [~, o] = sortrows([mcl, -mn, mp0]);  mem_s = mem_s(o);
    patch_member = zeros(np3, 1);
    for j = 1:numel(mem_s), patch_member(seg(mem_s(j)).patches) = j; end
    member_id_grp = zeros(n, 1);
    k = pid > 0;  member_id_grp(k) = patch_member(pid(k));
    member_id_grp(~isS) = 0;
    n_members_grp = numel(mem_s);
    stage_rt(1) = toc(t1);
    stage1_runtime_s = stage_rt(1);
    save(fullfile(OUTPUT_DIR, 'S4_stage1.mat'), 'member_id_grp', 'patch_member', 'seg_of_patch', 'merge_log', 'n_seg0', ...
         'log1', 'identity', 'params_stage1', 'stage1_runtime_s', '-v7');
    fprintf('  %d members | Saved checkpoint -> %s  (%.1f s)\n', n_members_grp, fullfile(OUTPUT_DIR, 'S4_stage1.mat'), stage_rt(1));
else
    C1 = load_checkpoint(fullfile(OUTPUT_DIR, 'S4_stage1.mat'), identity, {params_stage1}, {STAGE1_NAMES}, 1, RUN_STAGE);
    member_id_grp = C1.member_id_grp;  patch_member = C1.patch_member;  seg_of_patch = C1.seg_of_patch;
    merge_log = C1.merge_log;  n_seg0 = C1.n_seg0;  log1 = C1.log1;
    n_members_grp = max([patch_member; 0]);
    fprintf('\n[ 4.1 GROUPING ]  loaded from checkpoint (stage-1 parameters match)\n');
end

%% ---- 4.2 AXIS, ENDPOINTS, BRIDGING, HELD-BACK POINTS -------------------------
if RUN_STAGE <= 2
    t2 = tic;
    fprintf('\n[ 4.2 AXIS / ENDPOINTS / BRIDGING ]\n');
    log2 = {};
    % ---- robust axis and trimmed ends per member, then RE-VALIDATION (1.1): the 4.1 member tests are re-applied on
    % the 4.2 fit.  A member is DEMOTED when
    %   direction-defined fails: the axis of its non-JOINT, non-offset subset is > ANGLE_MAX_DEG off the direction
    %     of all its points (the 4.1 segment direction; its own points disagree about its direction),
    %   length fails: the p1-p99 extent of its points along the 4.2 axis (the 4.1 statistic) < MEMBER_MIN_L_SGRID
    %     s_grid, or
    %   plane fails: a member of the truss cluster (most structure points) with its axis within ANGLE_MAX_DEG of the
    %     structure-plane normal;
    % it is absorbed whole by the 4.1 rule (>= ABSORB_FRAC inside another member's section band) or dropped
    % (member_id 0); members are renumbered and the pass repeats.  V4 member 10 (101 points, 52 of them JOINT) came
    % out 0.31 m long along the plane normal with both ends on one node; it is now absorbed by the top chord.
    % Measured and NOT adopted (1.1 review, test_S4 V1-V5): refitting such a member on all its points keeps it as a
    % 0.67 m fragment 15.7 deg out of plane that bridges into the top-chord end node and pulls it (V4 top chord
    % L_obs error -0.072 -> -0.102 m, end B error .021 -> .047 m, L_node |rel| median .0036 -> .0076); the TRIMMED
    % (occupancy) length as the length test drops a real 189-point V5 brace fragment and a real 0.8 m adjacent post
    % (V5 coverage_min .817 -> .620, assigned_frac .943 -> .926).
    Lmin = MEMBER_MIN_L_SGRID * s_grid;
    [~, main_cl] = max([cl.n; 0]);                  % the truss cluster: most structure points
    n_dem_abs = 0;  n_dem_drop = 0;  n_dem_pts = 0;  n_flip = 0;
    % 1.2: 4.2b THROUGH-JOINT CHAINING after the re-validation (the merge loop and the re-validation repeat until
    % neither changes anything), then COMPOSITE GROUPING (no merge).  See the 4.2b configuration block.
    grp = struct('chain_ang', CHAIN_ANGLE_DEG, 'chain_dc', CHAIN_DC_M, 'gap', CHAIN_GAP_M, 'cross', CHAIN_CROSS_M, ...
                 'ang_bridge', BRIDGE_ANGLE_MIN_DEG, 'ang', COMP_ANGLE_DEG, 'dc', COMP_DC_M, 'ov', COMP_OVERLAP_MIN, ...
                 'link', COMP_LINK_FRAC);
    grp_log = zeros(0, 7);      % chained pairs: [kept patch, merged patch, angle deg, end offset m, gap m, overlap, refit turn deg]
    grp_rej = zeros(0, 8);      % merges undone, same + reason (1 refit axis turned > CHAIN_ANGLE_DEG, 2 re-validation test)
    grp_excl = zeros(0, 4);     % their member states [first patch, n patches] x 2, never offered again
    while true
        while true                                  % every pass with a demotion removes >= 1 member
            AX = member_axes(P, member_id_grp, n_members_grp, cid, isJ, offF, cl, sigma, thr, AXIS_KSIGMA, AXIS_MAX_ITER, ...
                             OCC_FRAC, OCC_RUN, OCC_MIN_BINS, ANGLE_MAX_DEG);
            bad = find(AX.flip | AX.L41 < Lmin | (AX.cl == main_cl & abs(sum(AX.u .* AX.W, 2)) > cosd(ANGLE_MAX_DEG)));
            if isempty(bad), break; end
            n_flip = n_flip + sum(AX.flip(bad));
            [member_id_grp, patch_member, nab, ndr, npt] = demote_members(bad, member_id_grp, patch_member, P, cid, cl, thr, ...
                                                                          ABSORB_FRAC, ABSORB_KSIGMA * sigma);
            n_dem_abs = n_dem_abs + nab;  n_dem_drop = n_dem_drop + ndr;  n_dem_pts = n_dem_pts + npt;
            n_members_grp = max([patch_member; 0]);
        end
        if ~GROUP_ENABLED, break; end
        n_this = 0;
        while true                                  % one merge per pass, most parallel pair first
            [gi, gj, gang, gdist, ggap, gov] = chain_pair(AX, grp, thr, patch_member, grp_excl);
            if gi == 0, break; end
            row = [first_patch(patch_member, gi), first_patch(patch_member, gj), gang, gdist, ggap, gov, NaN];
            key = member_key(patch_member, gi, gj);
            undo = {member_id_grp, patch_member, AX, n_members_grp};
            u_ij = AX.u([gi, gj], :);
            [member_id_grp, patch_member, newid] = merge_members(gi, gj, member_id_grp, patch_member, AX.cl);
            n_members_grp = max([patch_member; 0]);
            AX = ax_reorder(AX, newid);
            k = newid(gi);
            AX1 = member_axes(P, double(member_id_grp == k), 1, cid, isJ, offF, cl, sigma, thr, AXIS_KSIGMA, AXIS_MAX_ITER, ...
                              OCC_FRAC, OCC_RUN, OCC_MIN_BINS, ANGLE_MAX_DEG);
            row(7) = max(acosd(min(1, abs(u_ij * AX1.u(1, :)'))));
            why = 0;
            if row(7) > CHAIN_ANGLE_DEG
                why = 1;                            % the refit axis turned off the pieces
            elseif AX1.flip(1) || AX1.L41(1) < Lmin || (AX1.cl(1) == main_cl && abs(AX1.u(1, :) * AX1.W(1, :)') > cosd(ANGLE_MAX_DEG))
                why = 2;                            % the next re-validation pass would demote it
            end
            if why > 0                              % undo; these two member states are never offered again
                [member_id_grp, patch_member, AX, n_members_grp] = undo{:};
                grp_rej(end + 1, :) = [row, why];  grp_excl(end + 1, :) = key; %#ok<SAGROW>
                continue
            end
            AX = ax_put(AX, k, AX1);
            grp_log(end + 1, :) = row; %#ok<SAGROW>
            n_this = n_this + 1;
        end
        if n_this == 0, break; end
    end
    nm = n_members_grp;
    n_chain = size(grp_log, 1);
    if GROUP_ENABLED
        [comp_id, comp_pairs] = composite_groups(AX, grp, thr, P, member_id_grp, lab >= 1);
    else
        comp_id = zeros(nm, 1);  comp_pairs = zeros(0, 6);
    end
    n_comp = max([comp_id; 0]);
    fprintf('  re-validation (4.1 member tests on the 4.2 fit): %d members demoted (%d with a subset axis > %g deg off their own direction), %d absorbed, %d dropped (%d pts)\n', ...
            n_dem_abs + n_dem_drop, n_flip, ANGLE_MAX_DEG, n_dem_abs, n_dem_drop, n_dem_pts);
    if GROUP_ENABLED
        fprintf(['  4.2b: %d through-joint merges (bridged gaps total %.3f m, %d undone), %d -> %d members; %d composite members ' ...
                 'grouping %d members (%d connected pairs)\n'], n_chain, sum(grp_log(:, 5)), size(grp_rej, 1), nm + n_chain, nm, ...
                n_comp, nnz(comp_id), size(comp_pairs, 1));
    end
    log2(end + 1, :) = {'4.2 member re-validation', nm + n_dem_abs + n_dem_drop + n_chain, nm + n_chain, nm + n_chain, sprintf(['4.1 member tests re-applied on the 4.2 ' ...
        'fit: direction-defined (non-JOINT / non-offset axis within %g deg of the SVD direction of all member points; failed by %d), p1-p99 ' ...
        'extent along the 4.2 axis >= %.3f m = %g s_grid, truss-cluster axis not within %g deg of the plane normal; %d demoted (%d absorbed ' ...
        'whole into a member section band, %d dropped to member_id 0; %d pts), members renumbered'], ANGLE_MAX_DEG, n_flip, Lmin, ...
        MEMBER_MIN_L_SGRID, ANGLE_MAX_DEG, n_dem_abs + n_dem_drop, n_dem_abs, n_dem_drop, n_dem_pts)};
    if GROUP_ENABLED
        if isempty(comp_pairs), cmin = NaN;  dmax = NaN; else, cmin = min(comp_pairs(:, 6));  dmax = max(comp_pairs(:, 4)); end
        log2(end + 1, :) = {'4.2b through-joint chaining / composite grouping', nm + n_chain, nm, nm, sprintf(['1.2 chaining (merge): ' ...
            'one S2 cluster, axes within %g deg, both ends of the shorter within %.2f m of the longer''s line, overlap < %.0f %%, gap ' ...
            '<= %.2f m, a gap > d_l only where another member ends within %.2f m of its centre and within d_b of the chain (bridging reach); ' ...
            'one merge per pass, most parallel first, ' ...
            'refit and undone when the axis turns > %g deg or a re-validation test fails (%d merges, gaps total %.3f m, %d undone: %d / %d); ' ...
            'grouping (no merge): axes within %g deg, overlap >= %.0f %%, axis-to-axis <= %.2f m, connected (section boxes <= 2 bins ' ...
            'apart or >= 2 unassigned non-ground points between) in >= %.0f %% of the overlap bins: %d connected pairs (connected min ' ...
            '%.2f, axis-to-axis max %.3f m) -> %d composite members of %d members; demotions in later re-validation passes are in the row above'], ...
            CHAIN_ANGLE_DEG, CHAIN_DC_M, 100 * COMP_OVERLAP_MIN, CHAIN_GAP_M, CHAIN_CROSS_M, CHAIN_ANGLE_DEG, n_chain, sum(grp_log(:, 5)), ...
            size(grp_rej, 1), sum(grp_rej(:, 8) == 1), sum(grp_rej(:, 8) == 2), COMP_ANGLE_DEG, 100 * COMP_OVERLAP_MIN, COMP_DC_M, ...
            100 * COMP_LINK_FRAC, size(comp_pairs, 1), cmin, dmax, n_comp, nnz(comp_id))};
    end
    fitopt = struct('sig_min', FIT_SIGMA_MIN * sigma, 'resolve_k', RESOLVE_KSIGMA, 'min_pts', SLICE_MIN_PTS, 'edge_min', BOX_EDGE_MIN, 'sb_k', BOX_SB_K);
    G = struct('cl', AX.cl, 'c', zeros(nm, 3), 'u', zeros(nm, 3), 'v', zeros(nm, 3), 'w', zeros(nm, 3), ...
               'tA', AX.tA, 'tB', AX.tB, 'cov', AX.cov, 'gaps', AX.gaps, 'inlier', AX.inlier, ...
               'w_pool', nan(nm, 1), 'd_pool', nan(nm, 1), 'w_res', false(nm, 1), 'd_res', false(nm, 1), ...
               'sig_edge', nan(nm, 1), 'hw_seed', AX.hw, 'hd_seed', AX.hd, 'n_fit', AX.n_fit, ...
               'occ_mode', AX.occ_mode, 'occ_med', AX.occ_med);
    for j = 1:nm
        c = AX.c(j, :);  u = AX.u(j, :);  hw = AX.hw(j);  hd = AX.hd(j);  tA = AX.tA(j);  tB = AX.tB(j);
        fit_i = AX.fit_i{j};
        [v, w] = frame_vw(u, AX.W(j, :));
        % ---- section centre: pooled box-profile fit of the central, non-joint points
        excl = max(2 * hw, 2 * hd) + NODE_EXCL_SGRID * s_grid;
        tf = (P(fit_i, :) - c) * u';
        cen = fit_i(tf >= tA + excl & tf <= tB - excl);
        if numel(cen) < SLICE_MIN_PTS, cen = fit_i(tf >= tA & tf <= tB); end
        Y = P(cen, :) - c;
        Fv = box_fit(Y * v', sigma, fitopt);  Fw = box_fit(Y * w', sigma, fitopt);
        % 1.1 second guard: a section centre farther from the fitted line than the seed half-extent is not a centre
        Fv.resolved = Fv.resolved && abs(0.5 * (Fv.a + Fv.b)) <= hw;
        Fw.resolved = Fw.resolved && abs(0.5 * (Fw.a + Fw.b)) <= hd;
        shift = [0 0 0];
        if Fv.resolved, shift = shift + 0.5 * (Fv.a + Fv.b) * v;  G.w_pool(j) = Fv.b - Fv.a;  G.w_res(j) = true; end
        if Fw.resolved, shift = shift + 0.5 * (Fw.a + Fw.b) * w;  G.d_pool(j) = Fw.b - Fw.a;  G.d_res(j) = true; end
        G.sig_edge(j) = median([Fv.sigma, Fw.sigma], 'omitnan');
        G.c(j, :) = c + shift;  G.u(j, :) = u;  G.v(j, :) = v;  G.w(j, :) = w;
    end
    Lobs = G.tB - G.tA;
    fprintf('  axis: hard-weight IRLS (inlier radius = half section diagonal + %g sigma), median inlier fraction %.3f; section-centred on %d/%d (width) %d/%d (depth) members\n', ...
            AXIS_KSIGMA, median(G.inlier), sum(G.w_res), nm, sum(G.d_res), nm);
    log2(end + 1, :) = {'4.2 axis', sum(member_id_grp > 0), nm, nm, sprintf(['SVD seed without JOINT / offset-flagged points, hard-weight IRLS (SVD refit on inliers), ' ...
        'inlier radius = half section diagonal (p2-p98 seed) + %g sigma = + %.4f m, <= %d iterations; median inlier fraction %.3f; ' ...
        'axis moved to the pooled box-profile section centre: V on %d, W on %d of %d members (else AXIS_ON_FACE)'], ...
        AXIS_KSIGMA, AXIS_KSIGMA * sigma, AXIS_MAX_ITER, median(G.inlier), sum(G.w_res), sum(G.d_res), nm)};
    fprintf('  endpoints: occupancy bin %.3f m (%g s_grid), >= %.1f x median count, run >= %d; median L_obs %.3f m, median coverage %.3f\n', ...
            thr.bin, OCC_BIN_SGRID, OCC_FRAC, OCC_RUN, median(Lobs), median(G.cov));
    log2(end + 1, :) = {'4.2 endpoints', sum(member_id_grp > 0), nm, nm, sprintf(['occupancy along the axis, bin %.3f m = %g s_grid; end bin ' ...
        '>= %.2f x median occupied count starting a run of >= %d, sub-bin interpolation; < %d bins -> p2/p98 (%d members); ' ...
        'median L_obs %.3f m, median coverage %.3f'], thr.bin, OCC_BIN_SGRID, OCC_FRAC, OCC_RUN, OCC_MIN_BINS, ...
        sum(G.occ_mode == "percentile"), median(Lobs), median(G.cov))};

    % ---- bridging -> nodes (Noichl stage 3)
    [nodes_xyz, edges, endinfo] = bridge_nodes(G, thr, BRIDGE_ANGLE_MIN_DEG, NODE_LINK_DC);
    n_nodes = size(nodes_xyz, 1);
    fprintf('  bridging: %d of %d member ends bridged -> %d nodes, %d edges (%d mid-span); angle >= %g deg, |end - b| <= d_b %.3f m, crosswise <= d_c %.3f m\n', ...
            sum(isfinite(endinfo.node(:))), 2 * nm, n_nodes, size(edges, 1), sum(edges(:, 3) == 3), BRIDGE_ANGLE_MIN_DEG, thr.db, thr.dc);
    log2(end + 1, :) = {'4.2 bridging', 2 * nm, sum(isfinite(endinfo.node(:))), nm, sprintf(['ends bridged to non-parallel members (>= %g deg): foot of the ' ...
        'common perpendicular within d_b = %.3f m = %.2f s_grid of the end, crosswise <= d_c = %.3f m = %.2f s_grid (out of plane + half ' ...
        'depths); bridge points within %g d_c -> %d nodes (least-squares point of the axes), %d edges (%d mid-span M)'], ...
        BRIDGE_ANGLE_MIN_DEG, thr.db, thr.db / s_grid, thr.dc, thr.dc / s_grid, NODE_LINK_DC, n_nodes, size(edges, 1), sum(edges(:, 3) == 3))};

    % ---- joint-zone extension of bridged ends (capped at the node)
    G.tA_own = G.tA;  G.tB_own = G.tB;
    [G, endinfo, n_ext, ext_len, n_over] = extend_ends(G, endinfo, nodes_xyz, edges, P, isS & isJ, cid, thr.bin, HELD_KSIGMA * sigma, ...
                                                       thr.db, OCC_FRAC);
    fprintf(['  joint-zone extension: %d of %d bridged ends extended through in-band JOINT points (%d towards their node, %d past an ' ...
             'overhung node) (median %.3f m, max %.3f m)\n'], n_ext, sum(isfinite(endinfo.node(:))), n_ext - n_over, n_over, ...
            median([ext_len; 0]), max([ext_len; 0]));
    log2(end + 1, :) = {'4.2 joint-zone end extension', sum(isfinite(endinfo.node(:))), n_ext, nm, sprintf(['a bridged end is moved outward ' ...
        'through contiguous %.3f m bins holding JOINT points inside the member section box (+ %.4f m), never past the node foot (the ' ...
        'hidden part of a member inside a joint, SPEC_S3 section 8, is sampled but mostly attached to the crossing member) (%d ends); an end ' ...
        'that overhangs its node (node foot inside the own-point interval) moves outward, <= d_b %.3f m, through contiguous bins of such ' ...
        'points OUTSIDE every partner member''s section box at that node, each >= %.2f x the member''s median occupied-bin count (%d ends); ' ...
        'median extension %.3f m, max %.3f m; L_own_m keeps the own-point length'], thr.bin, HELD_KSIGMA * sigma, n_ext - n_over, thr.db, ...
        OCC_FRAC, n_over, median([ext_len; 0]), max([ext_len; 0]))};

    % ---- held-back points: unassigned structure points inside a member's section box
    member_id = member_id_grp;
    q = find(isS & member_id == 0 & pid == 0);
    n_held = 0;
    if ~isempty(q) && nm > 0
        best = zeros(numel(q), 1);  bestd = inf(numel(q), 1);
        for j = 1:nm
            k = cid(q) == G.cl(j);
            if ~any(k), continue; end
            Y = P(q(k), :) - G.c(j, :);
            t = Y * G.u(j, :)';  a = Y * G.v(j, :)';  b = Y * G.w(j, :)';
            hw = half_or_seed(G.w_pool(j), G.hw_seed(j));  hd = half_or_seed(G.d_pool(j), G.hd_seed(j));
            dn = max(abs(a) / (hw + HELD_KSIGMA * sigma), abs(b) / (hd + HELD_KSIGMA * sigma));
            ok = t >= G.tA(j) & t <= G.tB(j) & dn <= 1;
            kk = find(k);  upd = ok & dn < bestd(kk);
            best(kk(upd)) = j;  bestd(kk(upd)) = dn(upd);
        end
        member_id(q(best > 0)) = best(best > 0);
        n_held = sum(best > 0);
    end
    fprintf('  held-back: %d of %d unassigned structure points (patch_id 0) joined a member section box (+%g sigma)\n', n_held, numel(q), HELD_KSIGMA);
    log2(end + 1, :) = {'4.2 held-back points', numel(q), n_held, nm, sprintf(['structure points with patch_id 0 join the member whose ' ...
        'section box (pooled width / depth, else p2-p98 seed) + %g sigma = + %.4f m contains them within [A, B]; nearest by normalised distance'], ...
        HELD_KSIGMA, HELD_KSIGMA * sigma)};
    stage_rt(2) = toc(t2);
    stage2_runtime_s = stage_rt(2);
    save(fullfile(OUTPUT_DIR, 'S4_stage2.mat'), 'G', 'member_id', 'member_id_grp', 'patch_member', 'nodes_xyz', 'edges', 'endinfo', ...
         'log2', 'identity', 'params_stage1', 'params_stage2', 'stage2_runtime_s', 'grp_log', 'grp_rej', 'comp_id', 'comp_pairs', '-v7');
    fprintf('  Saved checkpoint -> %s  (%.1f s)\n', fullfile(OUTPUT_DIR, 'S4_stage2.mat'), stage_rt(2));
else
    C2 = load_checkpoint(fullfile(OUTPUT_DIR, 'S4_stage2.mat'), identity, {params_stage1, params_stage2}, ...
                         {STAGE1_NAMES, STAGE2_NAMES}, 2, RUN_STAGE);
    G = C2.G;  member_id = C2.member_id;  nodes_xyz = C2.nodes_xyz;  edges = C2.edges;  endinfo = C2.endinfo;  log2 = C2.log2;
    member_id_grp = C2.member_id_grp;  patch_member = C2.patch_member;    % 4.2 re-validation may demote members
    grp_log = C2.grp_log;  grp_rej = C2.grp_rej;  comp_id = C2.comp_id;  comp_pairs = C2.comp_pairs;   % 1.2 (a 1.1
    % checkpoint has none of the 4.2b parameters and is refused by the stage-2 check: re-run from stage 2)
    n_nodes = size(nodes_xyz, 1);
    fprintf('\n[ 4.2 AXIS / ENDPOINTS / BRIDGING ]  loaded from checkpoint (stage-1/2 parameters match)\n');
end

%% ---- 4.3 SECTION BY SLICING, CONFIDENCE, FLAGS -----------------------------
t3 = tic;
fprintf('\n[ 4.3 SECTION ]\n');
nm = numel(G.tA);
% slices: no spike + background test (BOX_SB_K is for the pooled fits that move the axis; on the slices it cost a
% matched V4 member its width and raised V2 / V3 depth errors, 1.1 review)
fitopt = struct('sig_min', FIT_SIGMA_MIN * sigma, 'resolve_k', RESOLVE_KSIGMA, 'min_pts', SLICE_MIN_PTS, 'edge_min', BOX_EDGE_MIN, 'sb_k', -Inf);
width = nan(nm, 1);  depth = nan(nm, 1);  w_cv = nan(nm, 1);  n_sl = zeros(nm, 1);  n_wres = zeros(nm, 1);  n_dres = zeros(nm, 1);
w_lo = nan(nm, 1);  w_hi = nan(nm, 1);  d_lo = nan(nm, 1);  d_hi = nan(nm, 1);  sig_edge = nan(nm, 1);
w_sparse = false(nm, 1);  d_sparse = false(nm, 1);
for j = 1:nm
    ii = find(member_id == j);
    ii = ii(~isJ(ii) & ~offF(ii));
    c = G.c(j, :);  u = G.u(j, :);  v = G.v(j, :);  w = G.w(j, :);
    Y = P(ii, :) - c;  t = Y * u';  a = Y * v';  b = Y * w';
    excl = max(G.w_pool(j), G.d_pool(j));
    if ~isfinite(excl), excl = 2 * max(G.hw_seed(j), G.hd_seed(j)); end
    excl = excl + NODE_EXCL_SGRID * s_grid;
    keep = t >= G.tA(j) + excl & t <= G.tB(j) - excl;       % open or bridged ends: both are joint zones
    ek = edges(edges(:, 1) == j & edges(:, 3) == 3, 2);      % mid-span nodes
    for e = ek'
        sn = (nodes_xyz(e, :) - c) * u';
        keep = keep & abs(t - sn) > excl;
    end
    Lc = G.tB(j) - G.tA(j) - 2 * excl;
    K = max(1, round(Lc / SLICE_M));
    if Lc <= 0, K = 1; end
    edges_t = linspace(G.tA(j) + excl, G.tB(j) - excl, K + 1);
    if Lc <= 0, edges_t = [G.tA(j), G.tB(j)];  keep = t >= G.tA(j) & t <= G.tB(j); end
    ws = nan(K, 1);  ds = nan(K, 1);  wr = false(K, 1);  dr = false(K, 1);  se = nan(K, 1);  fitted = false(K, 1);
    for k = 1:K
        in = keep & t >= edges_t(k) & t < edges_t(k + 1);
        if sum(in) < SLICE_MIN_PTS, continue; end
        fitted(k) = true;
        Fv = box_fit(a(in), sigma, fitopt);  Fw = box_fit(b(in), sigma, fitopt);
        if Fv.resolved, ws(k) = Fv.b - Fv.a;  wr(k) = true; end
        if Fw.resolved, ds(k) = Fw.b - Fw.a;  dr(k) = true; end
        se(k) = median([Fv.sigma, Fw.sigma], 'omitnan');
    end
    n_sl(j) = sum(fitted);  n_wres(j) = sum(wr);  n_dres(j) = sum(dr);
    % width and depth alike (1.1): median of the resolved slices, else the pooled fit when it resolved, else NaN;
    % *_SPARSE when fewer than half the fitted slices resolve it.  Robust CV = 1.4826 MAD / median (one slice at an
    % X-crossing, faces partly hidden, must not flag the member: V1 brace slices 0.072 m among 0.119 m gave a plain
    % CV of 0.18); NaN (undefined spread) from fewer than 2 resolved slices.
    [width(j), w_lo(j), w_hi(j), w_cv(j), w_sparse(j)] = section_value(ws(wr), n_sl(j), G.w_pool(j), G.w_res(j));
    [depth(j), d_lo(j), d_hi(j), ~, d_sparse(j)] = section_value(ds(dr), n_sl(j), G.d_pool(j), G.d_res(j));
    sig_edge(j) = median(se, 'omitnan');
    if ~isfinite(sig_edge(j)), sig_edge(j) = G.sig_edge(j); end
end

% ---- 4.2b bookkeeping per final member (1.2): chained pieces and bridged joint gap (patches do not change member
% after 4.2b, so the kept patch of each chained pair locates its final member)
n_thj = zeros(nm, 1);  jgap = zeros(nm, 1);
for r = 1:size(grp_log, 1)
    m = patch_member(grp_log(r, 1));
    if m < 1 || m > nm, continue; end
    n_thj(m) = n_thj(m) + 1;  jgap(m) = jgap(m) + grp_log(r, 5);
end

% ---- confidence (notes H) and review flags
Lobs = G.tB - G.tA;
cnt = accumarray(member_id(member_id > 0), 1, [nm 1]);
conf = zeros(nm, 1);  flags = strings(nm, 1);  s2ang = nan(nm, 1);
for j = 1:nm
    wref = width(j);  if ~isfinite(wref), wref = 2 * G.hw_seed(j); end
    n_face = max(rho * Lobs(j) * max(wref, s_grid), 1);     % expected points on ONE face (notes H n_ref)
    c_sup = min(1, sqrt(cnt(j) / n_face));
    c_cov = G.cov(j);
    c_ax = G.inlier(j);
    if n_sl(j) > 0
        if isfinite(w_cv(j)), f_cv = max(0, 1 - min(1, w_cv(j))); else, f_cv = 0.5; end   % undefined spread (< 2 slices) -> 0.5
        c_sec = (n_wres(j) / n_sl(j)) * f_cv;
    else
        c_sec = 0.5 * double(isfinite(width(j)));
    end
    c_face = ternary_num(isfinite(depth(j)), 1, 0.5);
    comp = min(max([c_sup, c_cov, c_ax, c_sec, c_face], 0), 1);
    comp(~isfinite(comp)) = 0;
    conf(j) = prod(comp)^(1 / numel(comp));
    % Noichl s2 = n1 x n2 cross-check from two well-conditioned face normals ~90 deg apart
    s2ang(j) = s2_check(PT, find(patch_member == j), G.u(j, :), NORMAL_COND_OK, S2_PAIR_TOL_DEG);
    f = strings(0);
    if G.cov(j) < LOW_COVERAGE, f(end + 1) = "LOW_COVERAGE"; end %#ok<SAGROW>
    if isfinite(width(j)) && Lobs(j) < SHORT_WRATIO * width(j), f(end + 1) = "SHORT"; end %#ok<SAGROW>
    if cnt(j) < LOW_SUPPORT_FRAC * n_face, f(end + 1) = "LOW_POINTS"; end %#ok<SAGROW>
    if ~isfinite(depth(j)), f(end + 1) = "DEPTH_UNOBSERVED"; end %#ok<SAGROW>
    if d_sparse(j), f(end + 1) = "DEPTH_SPARSE"; end %#ok<SAGROW>
    if w_sparse(j), f(end + 1) = "WIDTH_SPARSE"; end %#ok<SAGROW>
    if n_wres(j) == 1, f(end + 1) = "WIDTH_SINGLE_SLICE"; end %#ok<SAGROW>
    if ~G.d_res(j), f(end + 1) = "AXIS_ON_FACE"; end %#ok<SAGROW>
    if isfinite(s2ang(j)) && s2ang(j) > AXIS_DISAGREE_DEG, f(end + 1) = "AXIS_DISAGREE"; end %#ok<SAGROW>
    if any(endinfo.ext(j, :) > 0.5 * thr.db), f(end + 1) = "LONG_BRIDGE"; end %#ok<SAGROW>
    if isfinite(w_cv(j)) && w_cv(j) > WIDTH_CV_MAX, f(end + 1) = "WIDTH_UNSTABLE"; end %#ok<SAGROW>
    if any(~isfinite(endinfo.node(j, :))), f(end + 1) = "OPEN_END"; end %#ok<SAGROW>
    if ~isfinite(depth(j)) || (isfinite(width(j)) && abs(width(j) - depth(j)) < 2 * sigma), f(end + 1) = "ROLL_UNCERTAIN"; end %#ok<SAGROW>
    if n_thj(j) > 0, f(end + 1) = "BRIDGED_JOINT"; end %#ok<SAGROW>
    flags(j) = strjoin(f, ';');
end
fprintf('  %d members: median width %.4f m, median depth %.4f m (%d DEPTH_UNOBSERVED), median slices %g, median width CV %.3f, median confidence %.3f\n', ...
        nm, median(width, 'omitnan'), median(depth, 'omitnan'), sum(~isfinite(depth)), median(n_sl), median(w_cv, 'omitnan'), median(conf));
log3 = {'4.3 section', sum(member_id > 0), sum(isfinite(width)), nm, sprintf(['slices of %.2f m = %.1f s_grid between A and B, points within ' ...
    'max(w, d) + %g s_grid of a node or end excluded (and JOINT / offset-flagged); box-profile ML fit per slice in V and W (uniform (x) ' ...
    'N(sigma) + edge spikes, sigma >= %.4f m), resolved if b - a >= %g sigma_edge, both edges supported, the box inside the data and ' ...
    'it beats one Gaussian (BIC; the pooled 4.2 fits also one spike + uniform background); median over the resolved slices, else the pooled fit; ' ...
    '%d slices fitted; width NaN %d, depth NaN %d (DEPTH_UNOBSERVED: no slice and no pooled fit resolved it), WIDTH_SPARSE %d, ' ...
    'DEPTH_SPARSE %d (< half the slices resolve it), WIDTH_SINGLE_SLICE %d (CV undefined), WIDTH_UNSTABLE (CV > %.2f) %d'], SLICE_M, SLICE_M / s_grid, ...
    NODE_EXCL_SGRID, FIT_SIGMA_MIN * sigma, RESOLVE_KSIGMA, sum(n_sl), sum(~isfinite(width)), sum(~isfinite(depth)), sum(w_sparse), ...
    sum(d_sparse), sum(n_wres == 1), WIDTH_CV_MAX, sum(contains(flags, "WIDTH_UNSTABLE")))};
log3(end + 1, :) = {'4.3 confidence and flags', nm, sum(flags ~= ""), nm, sprintf(['confidence = geometric mean of support, coverage, ' ...
    'axis inlier fraction, section fit, faces (notes H); median %.3f; flagged %d (LOW_COVERAGE %d, SHORT %d, LOW_POINTS %d (n < %g x rho L w), ' ...
    'AXIS_ON_FACE %d, AXIS_DISAGREE %d, LONG_BRIDGE %d, OPEN_END %d, ROLL_UNCERTAIN %d%s)'], median(conf), sum(flags ~= ""), ...
    sum(contains(flags, "LOW_COVERAGE")), sum(contains(flags, "SHORT")), sum(contains(flags, "LOW_POINTS")), LOW_SUPPORT_FRAC, ...
    sum(contains(flags, "AXIS_ON_FACE")), sum(contains(flags, "AXIS_DISAGREE")), ...
    sum(contains(flags, "LONG_BRIDGE")), sum(contains(flags, "OPEN_END")), sum(contains(flags, "ROLL_UNCERTAIN")), ...
    ternary_str(GROUP_ENABLED, sprintf(', BRIDGED_JOINT %d', sum(contains(flags, "BRIDGED_JOINT"))), ''))};

% ---- member table (one row per member id present in member_id)
A = G.c + G.tA .* G.u;  B = G.c + G.tB .* G.u;
Ag = A + origin;  Bg = B + origin;
Lobs = vecnorm(B - A, 2, 2);
Lnode = nan(nm, 1);
for j = 1:nm
    if all(isfinite(endinfo.node(j, :))) && endinfo.node(j, 1) ~= endinfo.node(j, 2)
        Lnode(j) = norm(nodes_xyz(endinfo.node(j, 2), :) - nodes_xyz(endinfo.node(j, 1), :));
    end
end
ids = (1:nm)';
pids = strings(nm, 1);
for j = 1:nm, pids(j) = strjoin(string(find(patch_member == j)'), ';'); end
n_pat = accumarray(max(patch_member, 1), double(patch_member > 0), [max(nm, 1) 1]);  n_pat = reshape(n_pat(1:nm), [], 1);
member_table = table(ids, G.cl, cnt, G.c(:, 1), G.c(:, 2), G.c(:, 3), G.u(:, 1), G.u(:, 2), G.u(:, 3), ...
    A(:, 1), A(:, 2), A(:, 3), B(:, 1), B(:, 2), B(:, 3), Ag(:, 1), Ag(:, 2), Ag(:, 3), Bg(:, 1), Bg(:, 2), Bg(:, 3), ...
    Lobs, Lnode, width, depth, G.cov, conf, pids, G.gaps, flags, ...
    n_pat, G.tB_own - G.tA_own, endinfo.node(:, 1), endinfo.node(:, 2), endinfo.ext(:, 1), endinfo.ext(:, 2), w_lo, w_hi, w_cv, d_lo, d_hi, ...
    n_sl, n_wres, n_dres, sig_edge, G.inlier, s2ang, G.w_pool, G.d_pool, n_thj, jgap, comp_id, ...
    'VariableNames', {'member_id', 'cluster_id', 'n_points', 'axis_point_x', 'axis_point_y', 'axis_point_z', ...
    'axis_dir_x', 'axis_dir_y', 'axis_dir_z', 'A_x', 'A_y', 'A_z', 'B_x', 'B_y', 'B_z', 'A_geo_x', 'A_geo_y', 'A_geo_z', ...
    'B_geo_x', 'B_geo_y', 'B_geo_z', 'L_obs_m', 'L_node_m', 'width_m', 'depth_m', 'coverage', 'confidence', ...
    'patch_ids', 'gaps', 'review_flag', 'n_patches', 'L_own_m', 'node_A', 'node_B', 'bridge_ext_A_m', 'bridge_ext_B_m', ...
    'width_min_m', 'width_max_m', 'width_cv', 'depth_min_m', 'depth_max_m', 'n_slices', 'n_slices_width', 'n_slices_depth', ...
    'sigma_edge_m', 'axis_inlier_frac', 'axis_s2_angle_deg', 'width_pooled_m', 'depth_pooled_m', 'n_through_joint', ...
    'joint_gap_m', 'composite_id'});
end_names = ["A", "B", "M"];
if isempty(edges), edges = zeros(0, 3); end
member_graph = struct('nodes', table((1:n_nodes)', nodes_xyz(:, 1), nodes_xyz(:, 2), nodes_xyz(:, 3), ...
                                     'VariableNames', {'node_id', 'x', 'y', 'z'}), ...
                      'edges', table(edges(:, 1), edges(:, 2), reshape(end_names(edges(:, 3)), [], 1), ...
                                     'VariableNames', {'member_id', 'node_id', 'member_end'}));
% ---- 4.3b composite members (1.2): one row per 4.2b group of connected parallel members
composite_table = composite_summary(comp_id, comp_pairs, G, cl, width, depth, conf, edges, nodes_xyz, origin, COMP_LINE_FRAC, ...
                                    thr, 2 * SLICE_M);
if GROUP_ENABLED
    nl = composite_table.n_lines;
    log3(end + 1, :) = {'4.3b composite members', nnz(comp_id), height(composite_table), nm, sprintf(['1.2: one row per group of ' ...
        'connected parallel members (S4_composite_table.csv; the members keep their own rows): %d composites of %d members, %d with ' ...
        '>= 2 lines (physical lines: collinear pieces within d_c whose pieces with confidence > 0 and >= 2 slice windows cover >= %.0f %% ' ...
        'of its length); centre line = length-weighted mean direction through the middle of the ' ...
        'union of its lines'' 4.3 section boxes; median outer width %.3f m, median L_obs %.3f m'], height(composite_table), nnz(comp_id), ...
        sum(nl >= 2), 100 * COMP_LINE_FRAC, median(composite_table.width_m), median(composite_table.L_obs_m))};
end
stage_rt(3) = toc(t3);

%% ---- STEP LOG, SAVE ------------------------------------------------------
step_log = cell2table([log1; log2; log3], 'VariableNames', {'step', 'n_in', 'n_out', 'n_members', 'detail'});
fprintf('\n--- S4 STEP LOG ---\n');
disp(step_log(:, 1:4));
n_by_cl = accumarray(max(G.cl, 1), 1, [max([clusters, 1]) 1]);
fprintf('  Final: %d members (%s by S2 cluster) | %d of %d structure points in members (%.3f) | %d nodes | median L_obs %.3f m\n', ...
        nm, mat2str(n_by_cl'), sum(member_id > 0), n_structure, sum(member_id > 0) / max(n_structure, 1), n_nodes, median(Lobs));

params.derived = struct('s_grid', s_grid, 'rho', rho, 'sigma', sigma, 'sigma_source', sigma_source, ...
    'sigma_s2', sig_cands.s2, 'sigma_pre', sig_cands.sigma_pre, 'sigma_s3', sig_cands.sigma_s3, ...
    'angle_max_deg', thr.angle, 'd_c_m', thr.dc, 'd_l_m', thr.dl, 'd_b_m', thr.db, 'd_c_sgrid', thr.dc / s_grid, ...
    'd_l_sgrid', thr.dl / s_grid, 'd_b_sgrid', thr.db / s_grid, 'occ_bin_m', thr.bin, 'member_min_L_m', MEMBER_MIN_L_SGRID * s_grid, ...
    'axis_inlier_add_m', AXIS_KSIGMA * sigma, 'held_add_m', HELD_KSIGMA * sigma, 'node_excl_add_m', NODE_EXCL_SGRID * s_grid, ...
    'fit_sigma_min_m', FIT_SIGMA_MIN * sigma, 'absorb_add_m', ABSORB_KSIGMA * sigma);
meta = struct('script', 'S4_MemberModel', 'version', SCRIPT_VERSION, 's1_file', S1_FILE, 's2_file', S2_FILE, 's3_file', S3_FILE, ...
    'dataset', dataset_name, 'run_date', char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), 'run_stage', RUN_STAGE, ...
    'runtime_s', toc(t_start), 'stage_runtime_s', stage_rt, 'n_points', n, 'n_structure', n_structure, 'n_patches_in', np3, ...
    'n_segments_in', n_seg0, 'n_members', nm, 'n_nodes', n_nodes, 'overrides', param_override);
save(fullfile(OUTPUT_DIR, 'S4_members.mat'), 'member_id', 'patch_member', 'member_table', 'member_graph', 'params', 'meta', ...
     'origin', 'spacing', 'step_log', 'merge_log', 'grp_log', 'grp_rej', 'comp_pairs', 'composite_table', '-v7');
writetable(member_table, fullfile(OUTPUT_DIR, 'S4_member_table.csv'));
f_ct = fullfile(OUTPUT_DIR, 'S4_composite_table.csv');
if GROUP_ENABLED, writetable(composite_table, f_ct); elseif isfile(f_ct), delete(f_ct); end   % no stale composite table
writetable(step_log, fullfile(OUTPUT_DIR, 'S4_step_log.csv'));
fprintf('\nSaved -> %s\n', fullfile(OUTPUT_DIR, 'S4_members.mat'));

if SAVE_FIGURE
    save_qa_figure(P, isS, member_id, member_table, nodes_xyz, edges, merge_log, n_seg0, cl, dataset_name, ...
                   fullfile(OUTPUT_DIR, 'S4_qa_figure.png'));
end
fprintf('S4 complete in %.1f s (stages %s s). Run S5_Verify next.\n\n', toc(t_start), mat2str(round(stage_rt, 1)));


%% ========================================================================
%  LOCAL FUNCTIONS - INPUT, CHECKPOINTS, LOGGING
%  ========================================================================

function s3 = newest_s3(outputs_root)
% Most recently modified <outputs_root>/*/S3_patches.mat whose folder also holds S1_clean.mat and S2_segments.mat.
    d = dir(fullfile(outputs_root, '*', 'S3_patches.mat'));
    d = d(arrayfun(@(x) isfile(fullfile(x.folder, 'S1_clean.mat')) && isfile(fullfile(x.folder, 'S2_segments.mat')), d));
    if isempty(d)
        error('S4_MemberModel: no S3_patches.mat with S1_clean.mat and S2_segments.mat beside it under:\n  %s\nRun S1-S3 first or set PIPELINE_S3_FILE.', outputs_root);
    end
    [~, order] = sort([d.datenum], 'descend');
    s3 = fullfile(d(order(1)).folder, d(order(1)).name);
    if numel(d) > 1
        fprintf('  %d S3 outputs found - using the newest:\n', numel(d));
        for i = 1:numel(d)
            j = order(i);
            fprintf('    %s  %s%s\n', datestr(d(j).datenum, 'yyyy-mm-dd HH:MM'), d(j).folder, ternary_str(i == 1, '   <-- selected', '')); %#ok<DATST>
        end
    end
end

function p = canon_path(p)
% Absolute, symlink-free-ish comparison key ('/private/tmp' == '/tmp' on macOS).
    p = strrep(char(p), '/private/', '/');
end

function S = sub_struct(params, names)
    S = struct();
    for i = 1:numel(names), S.(names{i}) = params.(names{i}); end
end

function C = load_checkpoint(fpath, identity, pstructs, pnames, stage, run_stage)
% Load a stage checkpoint and refuse to mix runs: identity (counts, per-point
% patch_id and S2 cluster fingerprints) and every stage-<=k parameter must match.
    if ~isfile(fpath)
        error('S4_MemberModel: RUN_STAGE = %d needs %s (run stage %d first).', run_stage, fpath, stage);
    end
    C = load(fpath);
    for f = {'n_points', 'n_patches', 'n_structure'}
        if C.identity.(f{1}) ~= identity.(f{1})
            error('S4_MemberModel: checkpoint %s has %s = %d but the inputs have %d (different S1/S2/S3 set).', ...
                  fpath, f{1}, C.identity.(f{1}), identity.(f{1}));
        end
    end
    for f = {'patch_fp', 'struct_cid'}
        if ~isfield(C.identity, f{1}) || ~isequal(C.identity.(f{1}), identity.(f{1}))
            error('S4_MemberModel: checkpoint %s was built on other S3 patches / S2 clusters (%s differs). Re-run from stage 1.', fpath, f{1});
        end
    end
    if ~strcmp(canon_path(C.identity.s3_file), canon_path(identity.s3_file))
        fprintf('  note: checkpoint was written from %s (fingerprints match; continuing)\n', C.identity.s3_file);
    end
    saved = {'params_stage1', 'params_stage2'};
    for k = 1:numel(pstructs)
        check_params(C.(saved{k}), pstructs{k}, pnames{k}, k, run_stage);
    end
end

function check_params(saved, now, names, stage, run_stage)
    for i = 1:numel(names)
        nm = names{i};
        if ~isfield(saved, nm) || ~isequal(saved.(nm), now.(nm))
            if isfield(saved, nm), was = mat2str_any(saved.(nm)); else, was = '(missing)'; end
            error('S4_MemberModel: RUN_STAGE = %d but stage-%d parameter %s = %s differs from the checkpoint (%s). Re-run from stage %d.', ...
                  run_stage, stage, nm, mat2str_any(now.(nm)), was, stage);
        end
    end
end

function s = mat2str_any(v)
    if ischar(v) || isstring(v), s = char(v); elseif isstruct(v), s = '(struct)'; else, s = mat2str(v); end
end

function s = ternary_str(tf, a, b)
    if tf, s = a; else, s = b; end
end

function x = ternary_num(tf, a, b)
    if tf, x = a; else, x = b; end
end

%% ========================================================================
%  LOCAL FUNCTIONS - 4.1 GROUPING
%  ========================================================================

function cl = cluster_frames(P, isS, cid, clusters)
% Per S2 cluster: centroid, structure-plane normal (smallest PCA axis) and
% first PCA axis (S3 cluster_frames).  A cluster with < 3 points keeps NaN.
    K = max([clusters, 0]);
    cl = struct('centroid', nan(K, 3), 'normal', nan(K, 3), 'e1', nan(K, 3), 'n', zeros(K, 1));
    for c = clusters
        ii = find(isS & cid == c);
        cl.n(c) = numel(ii);
        if numel(ii) < 3, continue; end
        [~, V, mu] = sorted_eig(P(ii, :));
        cl.centroid(c, :) = mu;  cl.normal(c, :) = V(:, 3)';  cl.e1(c, :) = V(:, 1)';
    end
end

function W = cl_normal(cl, c)
% Structure-plane normal of S2 cluster c ([0 1 0] when undefined).
    W = [0 1 0];
    if c >= 1 && c <= size(cl.normal, 1) && all(isfinite(cl.normal(c, :))), W = cl.normal(c, :); end
end

function [v, w] = frame_vw(u, W)
% Member frame: V = W x U (in the structure plane, across the axis), W' = U x V
% (out of plane).  If U is (nearly) parallel to W, the coordinate axis least
% aligned with U replaces W.
    v = cross(W, u);
    if norm(v) < 0.2
        [~, k] = min(abs(u));  e = zeros(1, 3);  e(k) = 1;  v = cross(e, u);
    end
    v = v / norm(v);  w = cross(u, v);  w = w / norm(w);
end

function u = canon_dir(u)
% Deterministic sign: the largest-magnitude component is positive.
    [~, k] = max(abs(u));  if u(k) < 0, u = -u; end
end

function st = seg_stats(X, W, thr)
% Segment attributes for the merge tests: centroid, long direction u (SVD),
% frame (v in plane, w out of plane), p1-p99 interval along u, p2-p98 half
% extents across (in / out of plane) with their mid-points, in-plane RMS,
% slenderness and the direction-defined flag.
    m = size(X, 1);
    st = struct('n', m, 'c', [0 0 0], 'u', [1 0 0], 'v', [0 0 1], 'w', [0 1 0], 'lo', 0, 'hi', 0, 'L', 0, ...
                'hw_in', 0, 'hw_out', 0, 'a_mid', 0, 'b_mid', 0, 'rms_in', 0, 'slender', 0, 'defined', false);
    if m == 0, return; end
    c = mean(X, 1);  st.c = c;
    if m >= 2
        [~, ~, V] = svd(X - c, 0);  u = canon_dir(V(:, 1)');
    else
        u = [1 0 0];
    end
    [v, w] = frame_vw(u, W);
    Y = X - c;  t = Y * u';  a = Y * v';  b = Y * w';
    st.u = u;  st.v = v;  st.w = w;
    st.lo = prc(t, 1);  st.hi = prc(t, 99);  st.L = st.hi - st.lo;
    a2 = prc(a, 2);  a98 = prc(a, 98);  b2 = prc(b, 2);  b98 = prc(b, 98);
    st.hw_in = (a98 - a2) / 2;  st.hw_out = (b98 - b2) / 2;  st.a_mid = (a98 + a2) / 2;  st.b_mid = (b98 + b2) / 2;
    st.rms_in = sqrt(mean((a - mean(a)).^2));
    st.slender = st.L / max([2 * st.hw_in, 2 * thr.sigma, thr.s_grid]);
    st.defined = m >= thr.seg_min && st.slender >= thr.slender;
end

function [seg, mlog, n_merge] = aggregate(seg, cand, stage, P, cl, thr, mlog)
% Noichl (2025) Algorithm 2: every pass tests all candidate pairs, ranks the
% valid ones by ascending direction angle and merges ONLY the first (ties by
% segment index), then refits the merged segment.  Pair results are cached and
% only the merged segment's row is re-tested.  Never across S2 clusters.
    ns = numel(seg);
    V = false(ns);  ANG = inf(ns);  DC = nan(ns);  GAP = nan(ns);
    for i = 1:ns
        for j = i + 1:ns
            [V(i, j), ANG(i, j), DC(i, j), GAP(i, j)] = test_pair(seg, i, j, cand, P, cl, thr);
        end
    end
    n_merge = 0;  pass = 0;
    while true
        pass = pass + 1;
        [ii, jj] = find(V);
        if isempty(ii), break; end
        key = [ANG(sub2ind([ns ns], ii, jj)), ii, jj];
        key = sortrows(key);
        i = key(1, 2);  j = key(1, 3);
        mlog(end + 1, :) = [stage, pass, sum([seg.alive]), i, j, ANG(i, j), DC(i, j), GAP(i, j)]; %#ok<AGROW>
        seg(i).patches = sort([seg(i).patches; seg(j).patches]);
        seg(i).idx = sort([seg(i).idx; seg(j).idx]);
        seg(i).st = seg_stats(P(seg(i).idx, :), cl_normal(cl, seg(i).cl), thr);
        seg(j).alive = false;
        cand(i, :) = cand(i, :) | cand(j, :);  cand(:, i) = cand(:, i) | cand(:, j);
        V(j, :) = false;  V(:, j) = false;
        for k = 1:ns
            if k == i, continue; end
            a = min(i, k);  b = max(i, k);
            [V(a, b), ANG(a, b), DC(a, b), GAP(a, b)] = test_pair(seg, a, b, cand, P, cl, thr);
        end
        n_merge = n_merge + 1;
    end
    mlog(end + 1, :) = [stage, pass, sum([seg.alive]), 0, 0, NaN, NaN, NaN];
end

function [ok, ang, dcin, gap] = test_pair(seg, i, j, cand, P, cl, thr)
% The merge tests of the header (4.1), cheapest first.
    ok = false;  ang = inf;  dcin = NaN;  gap = NaN;
    if ~seg(i).alive || ~seg(j).alive || ~cand(i, j) || seg(i).cl ~= seg(j).cl, return; end
    Si = seg(i).st;  Sj = seg(j).st;
    if ~Si.defined || ~Sj.defined, return; end
    cs = Si.u * Sj.u';
    ang = acosd(min(1, abs(cs)));
    if ang > thr.angle, return; end
    W = cl_normal(cl, seg(i).cl);
    ub = Si.L * Si.u + sign(cs + (cs == 0)) * Sj.L * Sj.u;  ub = ub / norm(ub);
    r = Sj.c - Si.c;  rp = r - (r * ub') * ub;
    dout = abs(rp * W');  dcin = norm(rp - (rp * W') * W);
    if dcin > thr.dc || dout > thr.dc + Si.hw_out + Sj.hw_out, return; end
    Xi = P(seg(i).idx, :);  Xj = P(seg(j).idx, :);
    ti = Xi * ub';  tj = Xj * ub';
    li = prc(ti, 1);  hi_ = prc(ti, 99);  lj = prc(tj, 1);  hj = prc(tj, 99);
    gap = max(li, lj) - min(hi_, hj);
    if gap > thr.dl
        if gap > thr.db, return; end
        % occluded gap: other structure of the cluster fills the gap along the merged line
        g0 = min(hi_, hj);  g1 = max(li, lj);
        oth = true(size(P, 1), 1);  oth(seg(i).idx) = false;  oth(seg(j).idx) = false;
        oth = oth & seg_cluster_mask(seg, seg(i).cl, size(P, 1));
        c0 = (Si.n * Si.c + Sj.n * Sj.c) / (Si.n + Sj.n);
        Y = P(oth, :) - c0;  t = Y * ub';  rp2 = Y - t * ub;  t = t + c0 * ub';     % t absolute, like g0 / g1
        near = t > g0 & t < g1 & vecnorm(rp2, 2, 2) <= thr.dc + max(Si.hw_in, Sj.hw_in) + max(Si.hw_out, Sj.hw_out);
        nb = max(1, ceil((g1 - g0) / thr.bin));
        occ = histcounts(t(near), linspace(g0, g1, nb + 1));
        if mean(occ > 0) < thr.occ_frac, return; end
    end
    % residual guard: in-plane RMS about the merged line
    X = [Xi; Xj];  c = mean(X, 1);  [v, ~] = frame_vw(ub, W);
    a = (X - c) * v';
    rms_m = sqrt(mean((a - mean(a)).^2));
    if rms_m > thr.res_guard * max([Si.rms_in, Sj.rms_in, thr.sigma]), return; end
    ok = true;
end

function m = seg_cluster_mask(seg, c, n)
% Points of every segment (alive or not) of S2 cluster c.
    m = false(n, 1);
    for s = 1:numel(seg)
        if seg(s).cl == c, m(seg(s).idx) = true; end
    end
end

%% ========================================================================
%  LOCAL FUNCTIONS - 4.2 AXIS, ENDPOINTS, BRIDGING
%  ========================================================================

function AX = member_axes(P, mid, nm, cid, isJ, offF, cl, sigma, thr, axis_k, max_iter, occ_frac, occ_run, occ_min_bins, ang_max)
% Per member: robust axis (irls_axis on the non-JOINT, non-offset subset), trimmed
% ends by occupancy (all member points), coverage, gaps, the median occupied-bin
% count, and the 4.1 member-test inputs on this fit: flip = the subset axis is
% > ang_max off the SVD direction of all member points (not direction-defined),
% L41 = p1-p99 extent of all member points along the axis (the 4.1 statistic).
    AX = struct('cl', zeros(nm, 1), 'W', zeros(nm, 3), 'c', zeros(nm, 3), 'u', zeros(nm, 3), 'inlier', zeros(nm, 1), ...
                'hw', zeros(nm, 1), 'hd', zeros(nm, 1), 'n_fit', zeros(nm, 1), 'flip', false(nm, 1), 'L41', zeros(nm, 1), 'tA', zeros(nm, 1), ...
                'tB', zeros(nm, 1), 'cov', zeros(nm, 1), 'gaps', strings(nm, 1), 'occ_mode', strings(nm, 1), ...
                'occ_med', zeros(nm, 1));
    AX.fit_i = cell(nm, 1);
    for j = 1:nm
        ii = find(mid == j);
        AX.cl(j) = mode(cid(ii));
        Wc = cl_normal(cl, AX.cl(j));  AX.W(j, :) = Wc;
        fit_i = ii(~isJ(ii) & ~offF(ii));
        if numel(fit_i) < max(10, 0.2 * numel(ii)), fit_i = ii; end
        [c, u, inl, hw, hd] = irls_axis(P(fit_i, :), Wc, axis_k * sigma, max_iter);
        if numel(fit_i) < numel(ii) && numel(ii) >= 2
            [~, ~, V] = svd(P(ii, :) - mean(P(ii, :), 1), 0);
            AX.flip(j) = acosd(min(1, abs(u * V(:, 1)))) > ang_max;
        end
        AX.fit_i{j} = fit_i;  AX.n_fit(j) = numel(fit_i);
        AX.c(j, :) = c;  AX.u(j, :) = u;  AX.inlier(j) = inl;  AX.hw(j) = hw;  AX.hd(j) = hd;
        t = (P(ii, :) - c) * u';
        AX.L41(j) = prc(t, 99) - prc(t, 1);
        [AX.tA(j), AX.tB(j), AX.cov(j), AX.gaps(j), AX.occ_mode(j), AX.occ_med(j)] = ...
            occupancy_ends(t, thr.bin, occ_frac, occ_run, occ_min_bins);
    end
end

function [mid, pm, n_abs, n_drop, n_pts] = demote_members(bad, mid, pm, P, cid, cl, thr, absorb_frac, absorb_add)
% Demote members (1.1 re-validation): each is absorbed WHOLE into the kept
% member of its S2 cluster whose section band (4.1 seg_stats frame: axial
% extent + d_l, p2-p98 half extents + absorb_add) holds >= absorb_frac of its
% points (frames fixed first: the order cannot matter), else dropped (0).
% Members are then renumbered by the 4.1 rule (S2 cluster, size descending,
% smallest patch id).
    nm = max([pm; 0]);  keep = setdiff(1:nm, bad);
    st = cell(nm, 1);  mcl = zeros(nm, 1);
    for m = 1:nm
        ii = find(mid == m);  mcl(m) = mode(cid(ii));
        if ismember(m, keep), st{m} = seg_stats(P(ii, :), cl_normal(cl, mcl(m)), thr); end
    end
    to = zeros(nm, 1);  n_abs = 0;  n_drop = 0;  n_pts = 0;
    for s = reshape(bad, 1, [])
        X = P(mid == s, :);  best = 0;  bestf = 0;  n_pts = n_pts + size(X, 1);
        for m = keep
            if mcl(m) ~= mcl(s), continue; end
            S = st{m};  Y = X - S.c;
            t = Y * S.u';  a = Y * S.v';  b = Y * S.w';
            inb = t >= S.lo - thr.dl & t <= S.hi + thr.dl & abs(a - S.a_mid) <= S.hw_in + absorb_add & ...
                  abs(b - S.b_mid) <= S.hw_out + absorb_add;
            f = mean(inb);
            if f > bestf, bestf = f;  best = m; end
        end
        if best > 0 && bestf >= absorb_frac, to(s) = best;  n_abs = n_abs + 1; else, n_drop = n_drop + 1; end
    end
    for s = reshape(bad, 1, [])
        mid(mid == s) = to(s);  pm(pm == s) = to(s);
    end
    % renumber: S2 cluster, then size (descending), then smallest patch id
    n_m = accumarray(mid(mid > 0), 1, [nm 1]);
    p0 = inf(nm, 1);
    for m = keep, pp = find(pm == m);  if ~isempty(pp), p0(m) = min(pp); end, end
    [~, o] = sortrows([mcl(keep), -n_m(keep), p0(keep)]);
    newid = zeros(nm, 1);  newid(keep(o)) = 1:numel(keep);
    k = mid > 0;  mid(k) = newid(mid(k));
    k = pm > 0;  pm(k) = newid(pm(k));
end

function [bi, bj, bang, bdist, bgap, bov] = chain_pair(AX, g, thr, pm, excl)
% 4.2b (1.2) THROUGH-JOINT CHAINING: the most parallel pair (ties: the smaller end offset) of members of one S2
% cluster that are pieces of one line, or 0.  r = the longer member, s = the shorter, projected on r's axis
% [tA, tB]: angle <= g.chain_ang, both s ends within g.chain_dc of r's line, overlap < g.ov x L(s), end gap
% <= g.gap, and a gap > d_l only when joint_crossed (another member frames into the gap).  A pair whose member
% states [first patch, n patches] are a row of excl (a merge undone) is skipped.
    nm = numel(AX.tA);  bi = 0;  bj = 0;  bang = inf;  bdist = inf;  bgap = NaN;  bov = NaN;
    if nm < 2, return; end
    L = AX.tB - AX.tA;
    A = AX.c + AX.tA .* AX.u;  B = AX.c + AX.tB .* AX.u;
    for i = 1:nm - 1
        for j = i + 1:nm
            if AX.cl(i) ~= AX.cl(j), continue; end
            ang = acosd(min(1, abs(AX.u(i, :) * AX.u(j, :)')));
            if ang > g.chain_ang, continue; end
            if L(i) >= L(j), r = i;  s = j; else, r = j;  s = i; end
            c = AX.c(r, :);  u = AX.u(r, :);
            ts = sort([(A(s, :) - c) * u', (B(s, :) - c) * u']);
            ovf = max(0, min(AX.tB(r), ts(2)) - max(AX.tA(r), ts(1))) / max(L(s), eps);
            gap = max(0, max(AX.tA(r), ts(1)) - min(AX.tB(r), ts(2)));
            d = max(perp_dist(A(s, :) - c, u), perp_dist(B(s, :) - c, u));
            if ovf >= g.ov || d > g.chain_dc || gap > g.gap, continue; end
            if ~(ang < bang - 1e-9 || (abs(ang - bang) <= 1e-9 && d < bdist)), continue; end
            if ~isempty(excl) && ismember(member_key(pm, i, j), excl, 'rows'), continue; end
            if gap > thr.dl
                if ts(1) >= AX.tB(r), tg = 0.5 * (AX.tB(r) + ts(1)); else, tg = 0.5 * (ts(2) + AX.tA(r)); end
                if ~joint_crossed(AX, r, s, c + tg * u, g, thr), continue; end
            end
            bi = i;  bj = j;  bang = ang;  bdist = d;  bgap = gap;  bov = ovf;
        end
    end
end

function tf = joint_crossed(AX, r, s, gpt, g, thr)
% True when a member other than r / s, of the same S2 cluster and >= g.ang_bridge off r's direction, FRAMES INTO
% the gap: one of its ends lies within g.cross of the gap centre gpt and within d_b (along its own axis) of the
% foot of the common perpendicular with r's line (the bridge_nodes reach), and its axis (up to d_b past that end)
% passes within min(g.cross, half sections + d_c) of gpt.  Bridging then gives it a node on the chained member.
% (Review: a member merely ending nearby, ending out of bridging reach, or crossing the gap mid-span bridged open
% gaps or left the chain without the joint node.)
    tf = false;
    for k = 1:numel(AX.tA)
        if k == r || k == s || AX.cl(k) ~= AX.cl(r), continue; end
        if acosd(min(1, abs(AX.u(k, :) * AX.u(r, :)'))) < g.ang_bridge, continue; end
        tE = [AX.tA(k), AX.tB(k)];
        [de, e] = min(vecnorm(AX.c(k, :) + tE' * AX.u(k, :) - gpt, 2, 2));
        if de > g.cross, continue; end
        si = line_closest(AX.c(k, :), AX.u(k, :), AX.c(r, :), AX.u(r, :));
        if abs(si - tE(e)) > thr.db, continue; end          % bridging reach: its end must get a node on the chain
        t = (gpt - AX.c(k, :)) * AX.u(k, :)';
        if e == 1, t = min(max(t, tE(1) - thr.db), tE(2)); else, t = min(max(t, tE(1)), tE(2) + thr.db); end
        rad = min(g.cross, max(AX.hw(r), AX.hd(r)) + max(AX.hw(k), AX.hd(k)) + thr.dc);
        if norm(gpt - (AX.c(k, :) + t * AX.u(k, :))) <= rad, tf = true;  return; end
    end
end

function d = perp_dist(x, u)
    d = norm(x - (x * u') * u);
end

function [mid, pm, newid] = merge_members(i, j, mid, pm, mcl)
% Merge member j into i (4.2b), then renumber by the 4.1 rule (S2 cluster, size descending, smallest patch id),
% exactly as demote_members does.  newid(old) = new id (0 for j).
    nm = max([pm; 0]);
    mid(mid == j) = i;  pm(pm == j) = i;
    keep = setdiff(1:nm, j);
    n_m = accumarray(mid(mid > 0), 1, [nm 1]);
    p0 = inf(nm, 1);
    for m = keep, pp = find(pm == m, 1);  if ~isempty(pp), p0(m) = pp; end, end
    [~, o] = sortrows([reshape(mcl(keep), [], 1), -n_m(keep), p0(keep)]);
    newid = zeros(nm, 1);  newid(keep(o)) = 1:numel(keep);
    k = mid > 0;  mid(k) = newid(mid(k));
    k = pm > 0;  pm(k) = newid(pm(k));
end

function AX = ax_reorder(AX, newid)
% Rows of the member_axes struct follow the renumbering (rows with newid 0 are dropped).
    old = find(newid > 0);  [~, o] = sort(newid(old));  src = old(o);
    f = fieldnames(AX);
    for q = 1:numel(f), x = AX.(f{q});  AX.(f{q}) = x(src, :); end
end

function AX = ax_put(AX, k, AX1)
% Row k of the member_axes struct := the single-member result AX1.
    f = fieldnames(AX);
    for q = 1:numel(f), x = AX.(f{q});  y = AX1.(f{q});  x(k, :) = y(1, :);  AX.(f{q}) = x; end
end

function p = first_patch(pm, m)
    p = find(pm == m, 1);
    if isempty(p), p = 0; end
end

function key = member_key(pm, i, j)
% 4.2b exclusion key: the states [first patch, number of patches] of members i and j, sorted by first patch.
% Patch sets only grow (merges, absorptions), so a state is never seen again once a member has changed.
    a = [first_patch(pm, i), nnz(pm == i)];  b = [first_patch(pm, j), nnz(pm == j)];
    if a(1) <= b(1), key = [a, b]; else, key = [b, a]; end
end

function [comp_id, pairs] = composite_groups(AX, g, thr, P, mid, isNG)
% 4.2b (1.2) COMPOSITE GROUPING (no merge): pairs of members within g.ang, the shorter overlapping the longer by
% >= g.ov of its length and by at least twice their axis-to-axis distance (a pair wider than long is not one
% member), axis-to-axis (at the shorter's mid-point) <= g.dc, not crossing inside the overlap (narrow X: the
% offsets at the overlap ends point opposite ways and both exceed the larger half section; a coaxial duplicate or a
% tapered pair converging at one end still groups), and
% connected in >= g.link of the overlap bins (side_link).  Pairs are tested nearest first and an unassigned point
% that a CONNECTED pair used counts for that pair only (review: a ladder in front of a laced leg joined it through
% the diagonal pairs, whose corridors cut through the lacing and the rungs; letting failed pairs claim too cost
% real leg lines their lacing on both tower scans).  Any S2 clusters:
% S2 splits a laced leg whose lacing it labels clutter.  Connected components with >= 2 members are numbered by
% size (descending), then smallest member id.  pairs: [member i, member j, angle deg, axis-to-axis m, overlap,
% connected fraction].
    nm = numel(AX.tA);  comp_id = zeros(nm, 1);  pairs = zeros(0, 6);
    L = AX.tB - AX.tA;
    A = AX.c + AX.tA .* AX.u;  B = AX.c + AX.tB .* AX.u;
    cand = zeros(0, 8);                 % [i j r s t0 t1 angle spacing], then sorted by spacing
    for i = 1:nm - 1
        for j = i + 1:nm
            ang = acosd(min(1, abs(AX.u(i, :) * AX.u(j, :)')));
            if ang > g.ang, continue; end
            if L(i) >= L(j), r = i;  s = j; else, r = j;  s = i; end
            c = AX.c(r, :);  u = AX.u(r, :);
            ts = sort([(A(s, :) - c) * u', (B(s, :) - c) * u']);
            t0 = max(AX.tA(r), ts(1));  t1 = min(AX.tB(r), ts(2));
            ovf = max(0, t1 - t0) / max(L(s), eps);
            oM = perp_dist(0.5 * (A(s, :) + B(s, :)) - c, u);
            if ovf < g.ov || oM > g.dc || t1 - t0 < 2 * oM, continue; end
            d0 = s_offset(AX, r, s, t0);  d1 = s_offset(AX, r, s, t1);
            if d0 * d1' < 0 && min(norm(d0), norm(d1)) > max([AX.hw(r), AX.hd(r), AX.hw(s), AX.hd(s)])
                continue                                 % the axes cross inside the overlap (narrow X)
            end
            cand(end + 1, :) = [i, j, r, s, t0, t1, ang, oM]; %#ok<AGROW>
        end
    end
    if isempty(cand), return; end
    cand = sortrows(cand, [8 1 2]);
    claimed = false(size(P, 1), 1);
    for k = 1:size(cand, 1)
        [lk, used] = side_link(AX, cand(k, 3), cand(k, 4), P, mid, isNG & ~claimed, cand(k, 5), cand(k, 6), thr.bin);
        if lk >= g.link
            claimed(used) = true;                        % a connected pair keeps its lacing; a failed one frees it
            pairs(end + 1, :) = [cand(k, 1), cand(k, 2), cand(k, 7), cand(k, 8), ...
                                 (cand(k, 6) - cand(k, 5)) / max(min(L(cand(k, 1)), L(cand(k, 2))), eps), lk]; %#ok<AGROW>
        end
    end
    if isempty(pairs), return; end
    lab = conncomp_lab(sparse(pairs(:, 1), pairs(:, 2), true, nm, nm));
    sz = accumarray(lab, 1);
    big = find(sz >= 2);
    m0 = arrayfun(@(q) find(lab == q, 1), big);
    [~, o] = sortrows([-sz(big), m0]);
    for q = 1:numel(o), comp_id(lab == big(o(q))) = q; end
end

function d = s_offset(AX, r, s, t)
% Offset of member s's axis from member r's axis at parameter t along r (perpendicular to r).
    p = AX.c(r, :) + t * AX.u(r, :);  q = AX.c(s, :) + ((p - AX.c(s, :)) * AX.u(s, :)') * AX.u(s, :);
    d = q - p;  d = d - (d * AX.u(r, :)') * AX.u(r, :);
end

function [f, used] = side_link(AX, r, s, P, mid, avail, t0, t1, bin)
% 4.2b grouping evidence (1.2): the fraction of the bins (width ~bin) of the overlap [t0, t1] along r in which
% members r and s are CONNECTED.  Per bin, s's own axis gives the offset dv from r's axis (it may change along the
% overlap).  A bin is connected when the two section boxes (half extents hw / hd in each member's own frame) are
% <= 2 bins apart there, measured along r's two section axes (separating axes: a member in front of another,
% reaching across only along the joining line, is not contact), or when >= 2 UNASSIGNED non-ground points
% (mid 0 and avail: lacing, often S2 clutter / fragment) lie in the corridor between the boxes along the joining direction e
% (each box reaches |e.v| hw + |e.w| hd; the corridor is at least 2 bins wide, centred on the gap, and across e
% within the larger box extent + 1 bin).  Points of other members never count: a member between two lines makes
% them a truss (review: joist chords, three rails and a ladder cage stayed apart).  used = the corridor points.
    c = AX.c(r, :);  u = AX.u(r, :);  cs = AX.c(s, :);  us = AX.u(s, :);
    nb = max(1, ceil((t1 - t0) / bin));  wb = (t1 - t0) / nb;
    tb = t0 + ((1:nb)' - 0.5) * wb;
    pr = c + tb * u;  ps = cs + ((pr - cs) * us') .* us;
    dv = ps - pr;  dv = dv - (dv * u') .* u;  D = vecnorm(dv, 2, 2);
    e = dv ./ max(D, eps);  q = cross(repmat(u, nb, 1), e, 2);
    [vr, wr] = frame_vw(u, AX.W(r, :));  [vs, ws] = frame_vw(us, AX.W(s, :));
    gv = abs(dv * vr') - AX.hw(r) - (abs(vr * vs') * AX.hw(s) + abs(vr * ws') * AX.hd(s));
    gw = abs(dv * wr') - AX.hd(r) - (abs(wr * vs') * AX.hw(s) + abs(wr * ws') * AX.hd(s));
    conn = hypot(max(gv, 0), max(gw, 0)) <= 2 * bin;
    used = zeros(0, 1);
    if ~all(conn)
        er = abs(e * vr') * AX.hw(r) + abs(e * wr') * AX.hd(r);  es = abs(e * vs') * AX.hw(s) + abs(e * ws') * AX.hd(s);
        qx = max(abs(q * vr') * AX.hw(r) + abs(q * wr') * AX.hd(r), abs(q * vs') * AX.hw(s) + abs(q * ws') * AX.hd(s));
        ix = find(avail & mid == 0);
        Y = P(ix, :) - c;  t = Y * u';
        in = t >= t0 & t <= t1;  ix = ix(in);  Y = Y(in, :);  t = Y * u';     % t recomputed: a column even for 1 point
        k = min(nb, max(1, floor((t - t0) / wb) + 1));
        Y = Y - t * u;  a = sum(Y .* e(k, :), 2);  b = sum(Y .* q(k, :), 2);
        cm = 0.5 * (er + D - es);  hc = max(0.5 * (D - es - er), bin);
        inc = abs(a - cm(k)) <= hc(k) & abs(b) <= qx(k) + bin;
        conn = conn | accumarray(k(inc), 1, [nb 1]) >= 2;
        used = ix(inc);
    end
    f = mean(conn);
end

function T = composite_summary(comp_id, pairs, G, cl, width, depth, conf, edges, nodes_xyz, origin, lfrac, thr, min_len)
% 4.3b (1.2): one row per composite member (a 4.2b group of connected parallel members: the lines of one built-up
% member and the fragments beside them).  Its members keep their own axes, sections and nodes.  Direction = the
% length-weighted mean of its members' directions; ends = the extreme member ends along it; LINES = the physical
% lines (members whose centre lines lie within d_c of a longer member's across the section, e.g. collinear pieces
% that did not chain, are one line) whose pieces with section evidence (confidence > 0, length >= min_len) cover
% >= lfrac of its length (at least the longest member's line; n_lines 1 = one line with fragments beside it;
% line_ids = those pieces, lines separated by ' | '); section = the union
% of its lines' 4.3 section boxes (width x depth in each line's own frame, the p2-p98 seed where a size is
% unresolved) in ONE frame per composite (frame_cluster: the truss cluster, most structure points, when a member
% is in it, else the cluster with the longest member length; review: a side cluster's tilted frame gave the West
% legs 0.39-0.42 m for 0.52-0.57 m), centre line through the middle of that box; multi_line_m = the length along
% it covered by >= 2 lines (where the outer section is actually seen); nodes = those of its members within d_b of
% its ends and of its section (span along the axis); confidence = length-weighted mean over its lines.
    nc = max([comp_id; 0]);
    vn = {'composite_id', 'cluster_ids', 'n_members', 'n_lines', 'member_ids', 'line_ids', 'axis_point_x', 'axis_point_y', ...
          'axis_point_z', 'axis_dir_x', 'axis_dir_y', 'axis_dir_z', 'A_x', 'A_y', 'A_z', 'B_x', 'B_y', 'B_z', 'A_geo_x', ...
          'A_geo_y', 'A_geo_z', 'B_geo_x', 'B_geo_y', 'B_geo_z', 'L_obs_m', 'width_m', 'depth_m', 'multi_line_m', ...
          'frame_cluster', 'n_nodes', 'node_span_m', 'confidence', 'connected_min', 'axis_spacing_max_m'};
    [~, main_cl] = max([cl.n; 0]);
    cls = strings(nc, 1);  mem = strings(nc, 1);  lin = strings(nc, 1);  X = nan(nc, 30);
    for q = 1:nc
        M = find(comp_id == q);
        Lm = G.tB(M) - G.tA(M);
        [~, i0] = max(Lm);  u0 = G.u(M(i0), :);
        sg = sign(G.u(M, :) * u0');  sg(sg == 0) = 1;
        u = sum(G.u(M, :) .* sg .* Lm, 1);  u = u / norm(u);
        mids = G.c(M, :) + 0.5 * (G.tA(M) + G.tB(M)) .* G.u(M, :);
        c0 = sum(mids .* Lm, 1) / sum(Lm);
        tE = [(G.c(M, :) + G.tA(M) .* G.u(M, :) - c0) * u', (G.c(M, :) + G.tB(M) .* G.u(M, :) - c0) * u'];
        t_lo = min(tE(:));  t_hi = max(tE(:));
        if any(G.cl(M) == main_cl)
            fc = main_cl;
        else
            ucl = unique(G.cl(M));  [~, k] = max(arrayfun(@(x) sum(Lm(G.cl(M) == x)), ucl));  fc = ucl(k);
        end
        [v, w] = frame_vw(u, cl_normal(cl, fc));
        % physical lines: each member joins the line of the longest earlier member whose centre lies within d_c of
        % its own across the section (collinear pieces that did not chain), else starts a line (no chaining of
        % lines).  Only pieces with section evidence (confidence > 0, length >= min_len = two slice windows) shape a
        % line: a line counts when they cover >= lfrac of the length, and they alone set the box and confidence.
        ab = [(mids - c0) * v', (mids - c0) * w'];
        [~, ord] = sort(-Lm);  lg = zeros(numel(M), 1);  seed = zeros(0, 1);
        for k = ord'
            if ~isempty(seed)
                [dmin, h] = min(vecnorm(ab(seed, :) - ab(k, :), 2, 2));
                if dmin <= thr.dc, lg(k) = h;  continue; end
            end
            seed(end + 1, 1) = k;  lg(k) = numel(seed); %#ok<AGROW>
        end
        good = (conf(M) > 0 & Lm >= min_len);  good(i0) = true;
        iv = sort(tE, 2);  isl = false(numel(M), 1);
        for h = 1:numel(seed)
            kk = lg == h & good;
            if any(kk) && (union_len(iv(kk, :)) >= lfrac * (t_hi - t_lo) || kk(i0)), isl(kk) = true; end
        end
        bx = [inf, -inf, inf, -inf];
        for k = find(isl)'
            m = M(k);
            hw = half_or_seed(width(m), G.hw_seed(m));  hd = half_or_seed(depth(m), G.hd_seed(m));
            ra = abs(v * G.v(m, :)') * hw + abs(v * G.w(m, :)') * hd;  rb = abs(w * G.v(m, :)') * hw + abs(w * G.w(m, :)') * hd;
            a = (mids(k, :) - c0) * v';  b = (mids(k, :) - c0) * w';
            bx = [min(bx(1), a - ra), max(bx(2), a + ra), min(bx(3), b - rb), max(bx(4), b + rb)];
        end
        c = c0 + 0.5 * (bx(1) + bx(2)) * v + 0.5 * (bx(3) + bx(4)) * w;
        A = c + t_lo * u;  B = c + t_hi * u;
        lk = lg(isl);  ivl = iv(isl, :);  br = unique(ivl(:));  ml = 0;    % length covered by >= 2 distinct lines
        for k = 1:numel(br) - 1
            tm = 0.5 * (br(k) + br(k + 1));
            if numel(unique(lk(ivl(:, 1) <= tm & ivl(:, 2) >= tm))) >= 2, ml = ml + br(k + 1) - br(k); end
        end
        nd = unique(edges(ismember(edges(:, 1), M), 2));
        if ~isempty(nd)
            Y = nodes_xyz(nd, :) - c;  tn = Y * u';  dn = vecnorm(Y - tn * u, 2, 2);
            ok = tn >= t_lo - thr.db & tn <= t_hi + thr.db & dn <= 0.5 * max(bx(2) - bx(1), bx(4) - bx(3)) + thr.db;
            nd = nd(ok);  tn = tn(ok);
        end
        span = NaN;
        if numel(nd) >= 2, span = max(tn) - min(tn); end
        pq = pairs(ismember(pairs(:, 1), M), :);
        cls(q) = strjoin(string(unique(G.cl(M))'), ';');  mem(q) = strjoin(string(M'), ';');
        lin(q) = strjoin(arrayfun(@(h) strjoin(string(M(isl & lg == h)'), ';'), unique(lg(isl))'), ' | ');
        X(q, :) = [numel(M), numel(unique(lg(isl))), c, u, A, B, A + origin, B + origin, t_hi - t_lo, bx(2) - bx(1), bx(4) - bx(3), ml, fc, ...
                   numel(nd), span, sum(conf(M(isl)) .* Lm(isl)) / sum(Lm(isl)), min(pq(:, 6)), max(pq(:, 4))];
    end
    cols = [{(1:nc)', cls, X(:, 1), X(:, 2), mem, lin}, num2cell(X(:, 3:end), 1)];
    T = table(cols{:}, 'VariableNames', vn);
end

function L = union_len(iv)
% Length of the union of the intervals [iv(:, 1), iv(:, 2)].
    iv = sortrows(iv);  L = 0;  a = iv(1, 1);  b = iv(1, 2);
    for k = 2:size(iv, 1)
        if iv(k, 1) > b, L = L + b - a;  a = iv(k, 1);  b = iv(k, 2); else, b = max(b, iv(k, 2)); end
    end
    L = L + b - a;
end

function [c, u, inl, hw, hd, n_it] = irls_axis(X, W, add, max_iter)
% Robust 3D line: SVD seed, then iteratively re-weighted refits with HARD
% (0/1) weights: inliers are the points within r = sqrt(hw^2 + hd^2) + add of
% the line (half the section diagonal from p2-p98 extents of the seed frame,
% plus AXIS_KSIGMA sigma); the line is refitted by SVD on the inliers until the
% inlier set no longer changes.  Smooth distance weights (Tukey / Huber) are
% NOT used: member points lie on a HOLLOW box surface, and a distance-decreasing
% weight rewards a line that tilts across the section towards one face at each
% end (measured 2-4 deg on V1 posts / braces vs 0.03-0.7 deg for plain SVD).
    m = size(X, 1);  n_it = 0;
    c = mean(X, 1);  u = [1 0 0];
    if m >= 2, [~, ~, V] = svd(X - c, 0);  u = canon_dir(V(:, 1)'); end
    [v, w] = frame_vw(u, W);
    Y = X - c;  a = Y * v';  b = Y * w';
    hw = (prc(a, 98) - prc(a, 2)) / 2;  hd = (prc(b, 98) - prc(b, 2)) / 2;
    if ~isfinite(hw), hw = 0; end
    if ~isfinite(hd), hd = 0; end
    r = sqrt(hw^2 + hd^2) + add;
    inl = 1;
    if m < 3 || ~(r > 0), return; end
    keep = true(m, 1);
    for it = 1:max_iter
        Y = X - c;  t = Y * u';  d = vecnorm(Y - t * u, 2, 2);
        k_new = d < r;
        if sum(k_new) < 3 || (it > 1 && isequal(k_new, keep)), break; end
        keep = k_new;  n_it = it;
        c = mean(X(keep, :), 1);
        [~, ~, V] = svd(X(keep, :) - c, 0);  u = canon_dir(V(:, 1)');
        % the radius follows the inliers' own p2-p98 section extents (clutter that inflated the seed drops out)
        [v, w] = frame_vw(u, W);  Y = X(keep, :) - c;  a = Y * v';  b = Y * w';
        hw = (prc(a, 98) - prc(a, 2)) / 2;  hd = (prc(b, 98) - prc(b, 2)) / 2;
        r = sqrt(hw^2 + hd^2) + add;
    end
    Y = X - c;  t = Y * u';  d = vecnorm(Y - t * u, 2, 2);
    inl = mean(d < r);
end

function [tA, tB, cov, gstr, mode_, med_occ] = occupancy_ends(t, bin, frac, run, min_bins)
% Trimmed ends by occupancy (notes E): histogram of t (bin), the first / last
% bins with count >= frac x the median occupied count that start / end a run of
% >= run such bins; the end is placed inside that bin assuming the median
% density fills it from the inside (sub-bin interpolation, clipped to the bin).
% coverage = occupied bins / bins between the ends; gaps = empty runs (t from A).
% med_occ = the median occupied-bin count (the reference of the end rule).
    t = t(isfinite(t));  cov = 0;  gstr = "";  mode_ = "occupancy";  med_occ = 0;
    if isempty(t), tA = 0;  tB = 0;  mode_ = "empty"; return; end
    e0 = floor(min(t) / bin) * bin;  nb = max(1, ceil((max(t) - e0) / bin) + 1);
    ed = e0 + (0:nb) * bin;
    h = histcounts(t, ed);
    med_occ = median(h(h > 0));
    kA = [];  kB = [];
    if nb >= min_bins
        occ = h(h > 0);  thr = frac * median(occ);  good = h >= thr;
        for k = 1:nb - run + 1
            if all(good(k:k + run - 1)), kA = k; break; end
        end
        for k = nb:-1:run
            if all(good(k - run + 1:k)), kB = k; break; end
        end
    end
    if isempty(kA) || isempty(kB) || kB < kA
        tA = prc(t, 2);  tB = prc(t, 98);  mode_ = "percentile";
        if tB <= tA, tA = min(t);  tB = max(t); end
        kA = max(1, min(nb, floor((tA - e0) / bin) + 1));  kB = max(1, min(nb, floor((tB - e0) / bin) + 1));
    else
        med = median(h(h > 0));
        fA = min(1, max(0, 1 - h(kA) / med));  fB = min(1, max(0, 1 - h(kB) / med));
        tA = ed(kA) + fA * bin;  tB = ed(kB + 1) - fB * bin;
        if tB <= tA, tA = ed(kA);  tB = ed(kB + 1); end
    end
    hh = h(kA:kB);
    cov = mean(hh > 0);
    z = hh == 0;
    if any(z)
        dz = diff([0, z, 0]);  s0 = find(dz == 1);  s1 = find(dz == -1) - 1;
        parts = strings(1, numel(s0));
        for q = 1:numel(s0)
            g0 = max(ed(kA + s0(q) - 1), tA) - tA;  g1 = min(ed(kA + s1(q)), tB) - tA;
            parts(q) = sprintf('%.2f-%.2f', g0, g1);
        end
        gstr = strjoin(parts, ';');
    end
end

function h = half_or_seed(full, seed_half)
    if isfinite(full), h = full / 2; else, h = seed_half; end
end

function [nodes, edges, E] = bridge_nodes(G, thr, ang_min, link_dc)
% Noichl stage 3.  For each member end, every non-parallel member of the same
% S2 cluster gives the foot of the common perpendicular b; accepted when
% |t_end - s| <= d_b, the other member's foot lies within its [A - d_b, B + d_b]
% and the crosswise gap is <= d_c in plane (+ half depths out of plane).  Bridge
% points within link_dc x d_c are one node (single linkage), placed at the
% least-squares closest point to every axis with an edge there.  Each end takes
% the node of its nearest accepted bridge (own-axis distance + distance of the
% foot beyond the partner's [A, B]); members crossed mid-span get an M edge.  A
% node needs >= 2 members; otherwise the end stays open.
    nm = numel(G.tA);
    E = struct('node', nan(nm, 2), 'ext', nan(nm, 2));
    cand = zeros(0, 9);                 % [i end j s_i t_j bx by bz ext]
    for i = 1:nm
        tE = [G.tA(i), G.tB(i)];
        for j = 1:nm
            if j == i || G.cl(j) ~= G.cl(i), continue; end
            cs = abs(G.u(i, :) * G.u(j, :)');
            if acosd(min(1, cs)) < ang_min, continue; end
            [si, tj, pi_, pj] = line_closest(G.c(i, :), G.u(i, :), G.c(j, :), G.u(j, :));
            dvec = pj - pi_;  W = G.w(i, :);
            dout = abs(dvec * W');  din = norm(dvec - (dvec * W') * W);
            hd = 0.5 * (nan0(G.d_pool(i)) + nan0(G.d_pool(j)));
            if din > thr.dc || dout > thr.dc + hd, continue; end
            if tj < G.tA(j) - thr.db || tj > G.tB(j) + thr.db, continue; end
            for e = 1:2
                ext = abs(si - tE(e));
                if ext <= thr.db
                    cand(end + 1, :) = [i, e, j, si, tj, (pi_ + pj) / 2, ext]; %#ok<AGROW>
                end
            end
        end
    end
    nodes = zeros(0, 3);  edges = zeros(0, 3);
    if isempty(cand), return; end
    % single-linkage clusters of bridge points
    Xb = cand(:, 6:8);
    D = sqrt(max(sum(Xb.^2, 2) + sum(Xb.^2, 2)' - 2 * (Xb * Xb'), 0));
    Adj = D <= link_dc * thr.dc;
    lab = conncomp_lab(Adj);
    % each end: its nearest accepted bridge decides the node.  1.1: "nearest" counts BOTH sides of the bridge, the
    % distance along the end's own axis plus how far the foot lies beyond the partner's [A, B] (a foot on the
    % partner's extension is not a near bridge; V5 made three single-member nodes that way)
    end_node = nan(nm, 2);
    for i = 1:nm
        for e = 1:2
            k = find(cand(:, 1) == i & cand(:, 2) == e);
            if isempty(k), continue; end
            j = cand(k, 3);  tj = cand(k, 5);
            beyond = max(0, max(G.tA(j) - tj, tj - G.tB(j)));
            [~, o] = sortrows([cand(k, 9) + beyond, cand(k, 3)]);  k = k(o(1));
            end_node(i, e) = lab(k);  E.ext(i, e) = cand(k, 9);
        end
    end
    % node membership: members with an end at the node, plus members crossed mid-span.  1.1: a node joins >= 2
    % members; a lone end (its partner's end went to another node, the partner not crossed mid-span) or both ends
    % of ONE member are left open (OPEN_END, L_node NaN) instead of inventing a node on the partner's extension.
    used = unique(end_node(isfinite(end_node)));
    nodes = zeros(0, 3);  edges = zeros(0, 3);  node_lab = zeros(0, 1);
    for q = 1:numel(used)
        L = used(q);
        [ri, ei] = find(end_node == L);
        kk = find(lab == L);
        others = unique(cand(kk, 3));
        mids = zeros(0, 1);
        for j = others'
            if any(ri == j), continue; end
            tj = median(cand(kk(cand(kk, 3) == j), 5));
            if tj > G.tA(j) + thr.db && tj < G.tB(j) - thr.db, mids(end + 1, 1) = j; end %#ok<AGROW>
        end
        lines = unique([ri; mids]);
        if numel(lines) < 2
            E.ext(end_node == L) = NaN;  end_node(end_node == L) = NaN;
            continue
        end
        qn = size(nodes, 1) + 1;  node_lab(qn, 1) = L; %#ok<AGROW>
        nodes(qn, :) = ls_point(G.c(lines, :), G.u(lines, :), mean(cand(kk, 6:8), 1)); %#ok<AGROW>
        for r = 1:numel(ri), edges(end + 1, :) = [ri(r), qn, ei(r)]; end %#ok<AGROW>
        for r = 1:numel(mids), edges(end + 1, :) = [mids(r), qn, 3]; end %#ok<AGROW>
    end
    for i = 1:nm
        for e = 1:2
            if isfinite(end_node(i, e)), E.node(i, e) = find(node_lab == end_node(i, e)); end
        end
    end
    edges = sortrows(edges, [2 1 3]);
end

function [G, E, n_ext, ext_len, n_over] = extend_ends(G, E, nodes, edges, P, isJS, cid, bin, add, db, occ_frac)
% A bridged end whose node lies OUTSIDE the member (beyond its occupancy end)
% moves outward through contiguous bins (width bin) that hold JOINT points of
% the same S2 cluster inside the member's section box (pooled width / depth,
% else the p2-p98 seed, + add), and stops at the first empty bin or at the node
% foot, whichever comes first.  E.ext is updated to the remaining bridge length.
% 1.1: a bridged end whose node foot lies INSIDE the own-point interval (the end
% OVERHANGS its node: a chord end past its end post, whose end-cap JOINT points
% S3 handed to the post) moves outward through contiguous bins, up to db, of
% in-band JOINT points that lie OUTSIDE every partner's section box at that node
% (partners = the other members with an edge there; box = pooled / seed half
% extents + add, over the partner's own [A, B] +- its larger half extent), each
% bin holding >= occ_frac x the member's median occupied-bin count (the
% occupancy_ends rule: sparse ground or clutter cannot carry the end).
% E.ext = node distance + extension.  n_over counts these overhang extensions.
    nm = numel(G.tA);  n_ext = 0;  ext_len = zeros(0, 1);  n_over = 0;
    J = find(isJS);
    for i = 1:nm
        for e = 1:2
            nd = E.node(i, e);
            if ~isfinite(nd), continue; end
            sn = (nodes(nd, :) - G.c(i, :)) * G.u(i, :)';
            if e == 1, t0 = G.tA(i);  dirn = -1; else, t0 = G.tB(i);  dirn = 1; end
            span = dirn * (sn - t0);
            k = J(cid(J) == G.cl(i));
            Y = P(k, :) - G.c(i, :);
            t = Y * G.u(i, :)';  a = Y * G.v(i, :)';  b = Y * G.w(i, :)';
            hw = half_or_seed(G.w_pool(i), G.hw_seed(i));  hd = half_or_seed(G.d_pool(i), G.hd_seed(i));
            inb = abs(a) <= hw + add & abs(b) <= hd + add;
            if span <= 0
                partners = setdiff(unique(edges(edges(:, 2) == nd, 1)), i);
                in_p = false(numel(k), 1);
                for p = reshape(partners, 1, [])
                    Yp = P(k, :) - G.c(p, :);
                    tp = Yp * G.u(p, :)';  ap = Yp * G.v(p, :)';  bp = Yp * G.w(p, :)';
                    hwp = half_or_seed(G.w_pool(p), G.hw_seed(p));  hdp = half_or_seed(G.d_pool(p), G.hd_seed(p));
                    rp = max(hwp, hdp);
                    in_p = in_p | (abs(ap) <= hwp + add & abs(bp) <= hdp + add & tp >= G.tA_own(p) - rp & tp <= G.tB_own(p) + rp);
                end
                s = dirn * (t(inb & ~in_p) - t0);
                s = s(s > 0 & s <= db);
                nb = max(1, ceil(db / bin));
                h = histcounts(s, (0:nb) * bin);
                last = find(h < max(occ_frac * G.occ_med(i), 1), 1) - 1;  if isempty(last), last = nb; end
                if last == 0, E.ext(i, e) = -span; continue; end
                ext = min(last * bin, db);
                ext = min(ext, max(s(s <= last * bin)));
                if e == 1, G.tA(i) = t0 - ext; else, G.tB(i) = t0 + ext; end
                E.ext(i, e) = -span + ext;  n_ext = n_ext + 1;  n_over = n_over + 1;  ext_len(end + 1, 1) = ext; %#ok<AGROW>
                continue
            end
            s = dirn * (t(inb) - t0);                  % outward distance from the current end
            s = s(s > 0 & s <= span);
            nb = ceil(span / bin);
            h = histcounts(s, (0:nb) * bin);
            last = find(h == 0, 1) - 1;  if isempty(last), last = nb; end
            if last == 0, E.ext(i, e) = span; continue; end
            ext = min(last * bin, span);
            ext = min(ext, max(s(s <= last * bin)));   % to the outermost supporting point, not the bin edge
            if e == 1, G.tA(i) = t0 - ext; else, G.tB(i) = t0 + ext; end
            E.ext(i, e) = span - ext;  n_ext = n_ext + 1;  ext_len(end + 1, 1) = ext; %#ok<AGROW>
        end
    end
end

function lab = conncomp_lab(Adj)
% Connected-component label of every vertex of a symmetric logical adjacency.
    g = graph(double(Adj | Adj'), 'omitselfloops');
    lab = conncomp(g)';
end

function x = nan0(x)
    if ~isfinite(x), x = 0; end
end

function [s, t, p, q] = line_closest(c1, u1, c2, u2)
% Closest points p = c1 + s u1 and q = c2 + t u2 of two (non-parallel) lines.
    r = c1 - c2;  b = u1 * u2';  d = u1 * r';  e = u2 * r';
    den = 1 - b^2;
    if den < 1e-12, s = 0;  t = e; else, s = (b * e - d) / den;  t = (e - b * d) / den; end
    p = c1 + s * u1;  q = c2 + t * u2;
end

function x = ls_point(C, U, fallback)
% Point minimising the summed squared distance to the lines (C(k,:), U(k,:)).
    M = zeros(3);  y = zeros(3, 1);
    for k = 1:size(C, 1)
        Pk = eye(3) - U(k, :)' * U(k, :);
        M = M + Pk;  y = y + Pk * C(k, :)';
    end
    if rcond(M) < 1e-10, x = fallback; else, x = (M \ y)'; end
end

%% ========================================================================
%  LOCAL FUNCTIONS - 4.3 SECTION
%  ========================================================================

function [val, lo, hi, cv, sparse] = section_value(vals, n_sl, pool, pool_res)
% One section dimension (width or depth, same rule): the median of the resolved
% slice values; else the pooled box-profile fit when it resolved; else NaN (for
% depth: DEPTH_UNOBSERVED, no second face seen anywhere).  sparse = slices were
% fitted but fewer than half of them resolve it.  cv = robust CV (1.4826 MAD /
% median) over >= 2 resolved slices, NaN otherwise (undefined spread, not 0).
    val = NaN;  lo = NaN;  hi = NaN;  cv = NaN;  sparse = false;
    vals = vals(:);
    if ~isempty(vals)
        val = median(vals);  lo = min(vals);  hi = max(vals);
        if numel(vals) >= 2, cv = 1.4826 * median(abs(vals - val)) / max(val, eps); end
        sparse = numel(vals) < 0.5 * n_sl;
    elseif pool_res
        val = pool;  lo = pool;  hi = pool;
        sparse = n_sl > 0;
    end
end

function F = box_fit(x, sig0, opt)
% Maximum-likelihood BOX PROFILE of the coordinates x across a member: a
% uniform [a, b] convolved with N(0, s) (faces seen edge-on: the erf edge
% profile of notes F) plus Gaussian spikes N(a, s) and N(b, s) (faces seen
% face-on), mixing weights by softmax.  s >= opt.sig_min (duplicates would
% collapse a spike).  Two deterministic starts (p2/p98 and pulled in by 2 s0).
% Resolved when b - a >= opt.resolve_k s, the box beats one Gaussian by BIC
% (delta NLL > 2 log n for 4 extra parameters) - a single face is one spike -,
% both edges are supported (min(w_u + w_a, w_u + w_b) >= opt.edge_min), the box
% lies inside the data (b - a <= p98 - p2), and it beats one spike + a uniform
% background over the data range (delta NLL > opt.sb_k log n; 2 extra
% parameters) - a single face with one-sided clutter.
    x = x(:);  x = x(isfinite(x));  m = numel(x);
    F = struct('a', NaN, 'b', NaN, 'sigma', NaN, 'weights', nan(1, 3), 'resolved', false, 'n', m, 'dnll', NaN, ...
               'dnll_sb', NaN, 'edge_support', NaN);
    if m < opt.min_pts, return; end
    lo = prc(x, 2);  hi = prc(x, 98);
    if ~(hi > lo), return; end
    xm = (lo + hi) / 2;  sc = hi - lo;  z = (x - xm) / sc;
    smin = opt.sig_min / sc;  s0 = max(sig0 / sc, 2 * smin);
    o = optimset('Display', 'off', 'MaxFunEvals', 4000, 'MaxIter', 4000, 'TolX', 1e-7, 'TolFun', 1e-9);
    d = min(0.25, 2 * s0);
    th0 = [-0.5, log(1), log(max(s0 - smin, 1e-6)), 0, 0; ...
           -0.5 + d, log(max(1 - 2 * d, 0.05)), log(max(s0 - smin, 1e-6)), 0, 0];
    best = inf;  th = th0(1, :);
    for k = 1:2
        [tk, fk] = fminsearch(@(p) box_nll(p, z, smin), th0(k, :), o);
        if fk < best, best = fk;  th = tk; end
    end
    [~, a, b, s, pw] = box_nll(th, z, smin);
    % one-Gaussian reference (ML)
    mu = mean(z);  sg = max(sqrt(mean((z - mu).^2)), smin);
    nll_g = sum(0.5 * ((z - mu) / sg).^2 + log(sg * sqrt(2 * pi)));
    F.dnll = nll_g - best;
    % one-spike + uniform-background reference (a single face plus one-sided clutter; 3 parameters, ML)
    if isfinite(opt.sb_k)
        zr = [min(z), max(z)];  best_sb = inf;
        for mu0 = [a, b, median(z)]
            [~, fk] = fminsearch(@(p) spike_bg_nll(p, z, smin, zr), [mu0, log(max(s - smin, 1e-6)), 0], o);
            best_sb = min(best_sb, fk);
        end
        F.dnll_sb = best_sb - best;
    end
    F.a = xm + a * sc;  F.b = xm + b * sc;  F.sigma = s * sc;  F.weights = pw;
    % 1.1: both edges must carry data (uniform + own spike weight; the uniform part supports both) and the box must
    % lie inside the data (b - a <= p98 - p2, = 1 in normalised units).  V5 member 4 (pooled V) had edge support
    % 0.018 and b - a = 1.56 x (p98 - p2); genuine pooled fits on V1-V5: >= 0.418 and <= 0.983.
    F.edge_support = min(pw(1) + pw(2), pw(1) + pw(3));
    F.resolved = (b - a) >= opt.resolve_k * s && F.dnll > 2 * log(m) && F.edge_support >= opt.edge_min && (b - a) <= 1 && ...
                 (~isfinite(opt.sb_k) || F.dnll_sb > opt.sb_k * log(m));
end

function f = spike_bg_nll(p, z, smin, zr)
% One Gaussian spike N(mu, s) + a uniform background over the data range zr, mixing weight by logistic.
    s = smin + exp(p(2));  w = 1 / (1 + exp(-min(max(p(3), -30), 30)));
    fs = exp(-0.5 * ((z - p(1)) / s).^2) / (s * sqrt(2 * pi));
    f = -sum(log(max(w * fs + (1 - w) / max(zr(2) - zr(1), eps), 1e-300)));
end

function [f, a, b, s, pw] = box_nll(p, z, smin)
    a = p(1);  b = a + exp(p(2));  s = smin + exp(p(3));
    q = min(max(p(4:5), -30), 30);
    pw = exp([0, q]);  pw = pw / sum(pw);
    k = 1 / (s * sqrt(2));
    fu = 0.5 * (erfc(-(z - a) * k) - erfc(-(z - b) * k)) / (b - a);
    fa = exp(-0.5 * ((z - a) / s).^2) / (s * sqrt(2 * pi));
    fb = exp(-0.5 * ((z - b) / s).^2) / (s * sqrt(2 * pi));
    f = -sum(log(max(pw(1) * fu + pw(2) * fa + pw(3) * fb, 1e-300)));
end

function ang = s2_check(PT, pl, u, cond_ok, tol)
% Noichl s2 = n1 x n2 from the two largest well-conditioned patches of the
% member whose normals are 90 +- tol deg apart; angle(s2, axis) in degrees.
    ang = NaN;
    if isempty(pl), return; end
    T = PT(pl, :);
    ok = isfinite(T.normal_cond) & T.normal_cond >= cond_ok;
    if ismember('review_flag', T.Properties.VariableNames), ok = ok & ~contains(string(T.review_flag), "DEGENERATE_PLANE"); end
    T = T(ok, :);
    if height(T) < 2, return; end
    [~, o] = sort(T.n_points, 'descend');  T = T(o, :);
    N = [T.normal_x, T.normal_y, T.normal_z];
    for i = 1:height(T)
        for j = i + 1:height(T)
            if abs(acosd(min(1, abs(N(i, :) * N(j, :)'))) - 90) <= tol
                s2 = cross(N(i, :), N(j, :));  s2 = s2 / norm(s2);
                ang = acosd(min(1, abs(s2 * u')));  return
            end
        end
    end
end

%% ========================================================================
%  LOCAL FUNCTIONS - NUMERICS
%  ========================================================================

function [ev, V, mu] = sorted_eig(X)
% Eigen-decomposition of the 1/m covariance of the rows of X: eigenvalues
% descending (clamped >= 0), eigenvectors as columns (V(:,3) = normal), centroid mu.
    mu = mean(X, 1);  Xc = X - mu;
    Cv = (Xc' * Xc) / max(size(X, 1), 1);  Cv = (Cv + Cv') / 2;
    [V, D] = eig(Cv);
    [ev, o] = sort(diag(D), 'descend');  V = V(:, o);  ev = max(ev, 0);
end

function q = prc(x, p)
% Nearest-rank percentile (p in percent), NaN ignored; no Statistics Toolbox.
    x = sort(x(isfinite(x)));
    if isempty(x), q = NaN; return; end
    q = x(min(numel(x), max(1, round(p / 100 * numel(x)))));
end

%% ========================================================================
%  LOCAL FUNCTIONS - QA FIGURE
%  ========================================================================

function save_qa_figure(P, isS, mid, MT, nodes, edges, mlog, n_seg0, cl, dataset_name, fpath)
% 2 x 2: (1) front view coloured by member, axes and A / B | (2) member graph |
% (3) width / depth per member with slice spread | (4) merge log.
    main = find(cl.n == max(cl.n), 1);
    if isempty(main) || ~all(isfinite(cl.normal(main, :)))
        e1 = [1 0 0];  e2 = [0 0 1];
        if isempty(P), o = zeros(1, 3); else, o = mean(P, 1); end
    else
        [e1, e2] = front_basis(cl.normal(main, :));  o = cl.centroid(main, :);
    end
    xy = (P - o) * [e1' e2'];
    nm = height(MT);
    pal = member_palette(nm);
    A = [MT.A_x MT.A_y MT.A_z];  B = [MT.B_x MT.B_y MT.B_z];
    Axy = (A - o) * [e1' e2'];  Bxy = (B - o) * [e1' e2'];
    f = figure('Visible', 'off', 'Color', 'w', 'Position', [60 60 1900 1150]);
    theme(f, 'light');
    tl = tiledlayout(f, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
    tl.OuterPosition = [0 0 1 0.955];                       % top strip reserved for the figure title (no overlap)
    annotation(f, 'textbox', [0 0.96 1 0.04], 'String', sprintf('S4 member model  -  %s   (%d members, %d nodes, %d of %d structure points in members)', ...
               strrep(dataset_name, '_', '\_'), nm, size(nodes, 1), sum(mid > 0), sum(isS)), 'EdgeColor', 'none', ...
               'HorizontalAlignment', 'center', 'FontWeight', 'bold', 'FontSize', 13, 'Color', 'k');
    if any(isS), lim_pts = xy(isS, :); else, lim_pts = xy; end
    if isempty(lim_pts), lim = [-1 -1; 1 1]; else, lim = [min(lim_pts, [], 1); max(lim_pts, [], 1)]; end
    pad = 0.04 * max(lim(2, :) - lim(1, :));  if ~(pad > 0), pad = 0.5; end
    lim = lim + [-pad; pad];

    ax = nexttile(tl);  hold(ax, 'on');
    u0 = isS & mid == 0;
    if any(u0), scatter(ax, xy(u0, 1), xy(u0, 2), 3, [0.75 0.75 0.75], 'filled'); end
    k = mid > 0;
    if any(k), scatter(ax, xy(k, 1), xy(k, 2), 3, pal(mid(k), :), 'filled'); end
    for j = 1:nm
        plot(ax, [Axy(j, 1) Bxy(j, 1)], [Axy(j, 2) Bxy(j, 2)], 'k-', 'LineWidth', 1.6);
        plot(ax, Axy(j, 1), Axy(j, 2), 'ko', 'MarkerFaceColor', 'w', 'MarkerSize', 5);
        plot(ax, Bxy(j, 1), Bxy(j, 2), 'ks', 'MarkerFaceColor', 'k', 'MarkerSize', 5);
        mxy = (Axy(j, :) + Bxy(j, :)) / 2;
        text(ax, mxy(1), mxy(2), sprintf(' %d', MT.member_id(j)), 'FontSize', 8, 'Color', 'k', 'FontWeight', 'bold');
    end
    fmt2(ax, lim);
    title(ax, {'Members (colour), fitted axes (black), A = open circle, B = filled square', ...
               sprintf('grey = structure in no member (%d points)', sum(u0))}, 'FontSize', 9);

    ax = nexttile(tl);  hold(ax, 'on');
    if any(isS), scatter(ax, xy(isS, 1), xy(isS, 2), 1, [0.9 0.9 0.9], 'filled'); end
    nxy = (nodes - o) * [e1' e2'];
    for j = 1:nm
        plot(ax, [Axy(j, 1) Bxy(j, 1)], [Axy(j, 2) Bxy(j, 2)], '-', 'Color', pal(j, :), 'LineWidth', 2.2);
    end
    for q = 1:size(edges, 1)
        j = edges(q, 1);  e = edges(q, 3);
        if e == 1, p0 = Axy(j, :); elseif e == 2, p0 = Bxy(j, :); else, continue; end
        plot(ax, [p0(1) nxy(edges(q, 2), 1)], [p0(2) nxy(edges(q, 2), 2)], 'k:', 'LineWidth', 1);
    end
    if ~isempty(nodes)
        deg = accumarray(edges(:, 2), 1, [size(nodes, 1) 1]);
        scatter(ax, nxy(:, 1), nxy(:, 2), 20 + 15 * deg, [0.85 0.1 0.1], 'filled', 'MarkerEdgeColor', 'k');
        for q = 1:size(nodes, 1), text(ax, nxy(q, 1), nxy(q, 2), sprintf('  N%d', q), 'FontSize', 7, 'Color', [0.6 0 0]); end
    end
    fmt2(ax, lim);
    title(ax, {sprintf('Member graph: %d nodes (size ~ degree), %d edges (%d mid-span)', size(nodes, 1), size(edges, 1), ...
               sum(edges(:, 3) == 3)), sprintf('dotted = end-to-node bridge; L_{node} on %d of %d members', ...
               sum(isfinite(MT.L_node_m)), nm)}, 'FontSize', 9);

    ax = nexttile(tl);  hold(ax, 'on');
    if nm > 0
        x = MT.member_id;
        errorbar(ax, x - 0.12, MT.width_m, MT.width_m - MT.width_min_m, MT.width_max_m - MT.width_m, 'o', ...
                 'Color', [0.12 0.47 0.71], 'MarkerFaceColor', [0.12 0.47 0.71], 'CapSize', 4);
        errorbar(ax, x + 0.12, MT.depth_m, MT.depth_m - MT.depth_min_m, MT.depth_max_m - MT.depth_m, 's', ...
                 'Color', [0.85 0.37 0.01], 'MarkerFaceColor', [0.85 0.37 0.01], 'CapSize', 4);
        nd = find(~isfinite(MT.depth_m));
        if ~isempty(nd), plot(ax, x(nd) + 0.12, zeros(size(nd)), 'x', 'Color', [0.85 0.37 0.01], 'MarkerSize', 8); end
        xlim(ax, [0.3, nm + 0.7]);
        legend(ax, {'width (in plane): median, slice min-max', 'depth (out of plane)', 'depth unobserved'}, 'Location', 'best', ...
               'TextColor', 'k', 'Color', 'w');
    end
    grid(ax, 'on');  box(ax, 'on');  xlabel(ax, 'member id');  ylabel(ax, 'm');
    set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k');
    title(ax, 'Section by slicing: box-profile edge fits per slice (no pass/fail)', 'FontSize', 9);

    ax = nexttile(tl);  hold(ax, 'on');
    if ~isempty(mlog)
        x = (1:size(mlog, 1))';
        s1 = mlog(:, 1) == 1;
        stairs(ax, [0; x], [n_seg0; mlog(:, 3)], 'k-', 'LineWidth', 1.2);
        plot(ax, x(s1), mlog(s1, 3), 'o', 'Color', [0.12 0.47 0.71], 'MarkerSize', 4);
        plot(ax, x(~s1), mlog(~s1, 3), 's', 'Color', [0.85 0.37 0.01], 'MarkerSize', 4);
        yyaxis(ax, 'right');  plot(ax, x, mlog(:, 6), '.', 'Color', [0.4 0.4 0.4], 'MarkerSize', 10);  ylabel(ax, 'merged pair angle (deg)');
        set(ax, 'YColor', [0.3 0.3 0.3]);  yyaxis(ax, 'left');
        legend(ax, {'segments alive', 'stage 1 (adjacent)', 'stage 2 (all pairs)', 'angle of merged pair'}, 'Location', 'northeast', ...
               'TextColor', 'k', 'Color', 'w');
    end
    grid(ax, 'on');  box(ax, 'on');  xlabel(ax, 'merge pass (one merge per pass, most parallel first)');  ylabel(ax, 'segments');
    set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k');
    title(ax, sprintf('Merge log: %d segments -> %d before member selection -> %d members', n_seg0, ...
          ternary_num(isempty(mlog), n_seg0, mlog(end, 3)), nm), 'FontSize', 9);

    exportgraphics(f, fpath, 'Resolution', 150);
    close(f);
    fprintf('Saved -> %s\n', fpath);
end

function [e1, e2] = front_basis(ns)
% In-plane axes of the structure plane: e1 horizontal, e2 "up" (S3).
    ns = ns(:)' / norm(ns);
    e1 = cross([0 0 1], ns);
    if norm(e1) < 0.3, e1 = cross([0 1 0], ns); end
    e1 = e1 / norm(e1);
    [~, k] = max(abs(e1));  if e1(k) < 0, e1 = -e1; end
    e2 = cross(ns, e1);  e2 = e2 / norm(e2);
    if e2(3) < 0, e2 = -e2; end
end

function pal = member_palette(nm)
% Deterministic "shuffled" palette (S3 patch_palette).
    k = (0:max(nm, 1) - 1)';
    h = mod(k * 0.618033988749895, 1);
    sat = 0.95 - 0.35 * mod(k, 2);  val = 0.95 - 0.30 * mod(floor(k / 2), 2);
    pal = hsv2rgb([h, sat, val]);
end

function fmt2(ax, lim)
    axis(ax, 'equal');  grid(ax, 'on');  box(ax, 'on');
    xlim(ax, lim(:, 1)');  ylim(ax, lim(:, 2)');
    xlabel(ax, 'along structure (m)');  ylabel(ax, 'up (m)');
    set(ax, 'Color', 'w', 'XColor', 'k', 'YColor', 'k');
end
