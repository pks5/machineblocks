use <utils.scad>;
use <corner_radius.scad>;
use <block_dim.scad>;
use <block_part.scad>;

use <poly_expand.scad>;
use <parameters.scad>;
use <quality.scad>;
use <prismoid_contains.scad>;
use <../shape/prismoid.scad>;

function mb_block_obj(
    config,
    settings
) =
    let(
        //TODO generate id if undef
        id = mb_param_id(config, settings),
        debug = mb_param_debug(config, settings),

        unitMbuToMm = mb_param_unitMbuToMm(config, settings),
        unitGridToMbu = mb_param_unitGridToMbu(config, settings),
        scale = mb_param_scale(config, settings),

        size = mb_param_size(config, settings),
        sizeMod = mb_param_sizeMod(config, settings),
        sizeAdjustment = mb_param_sizeAdjustment(config, settings),

        grid_cfg = [unitMbuToMm, unitGridToMbu[0], unitGridToMbu[1]],
        mul_mbu_to_grid = mb_unit_mul(grid_cfg, scale = scale, from="mbu", to="grd"),
        mul_mm_to_grid = mb_unit_mul(grid_cfg, scale = scale, from="mm", to="grd"),
        mbu2grd_xy = mul_mbu_to_grid[0],
        mbu2grd_z = mul_mbu_to_grid[2],
        mm2grd_xy = mul_mm_to_grid[0],
        mm2grd_z = mul_mm_to_grid[2],


        base_adj_grd = mb_qc_resolve(
            qc = mb_param_baseAdjustment(config, settings), 
            cube = true, 
            default = [
                sizeAdjustment[0], 
                sizeAdjustment[0], 
                sizeAdjustment[0], 
                sizeAdjustment[0], 
                0, 
                sizeAdjustment[1]
            ],
            mul = mul_mm_to_grid
        ),
        
        block_dim = mb_block_dim(
            size = size, 
            size_mod = sizeMod,
            base_adj = base_adj_grd,
            bevel = mb_param_bevel(config, settings),
            slope = mb_param_slope(config, settings)
        ),

        size_res = mb_block_dim_size(block_dim),
        size_mod_res = mb_block_dim_size_mod(block_dim),
        center = mb_block_dim_center(block_dim),
        
        mod_size = mb_block_dim_mod_size(block_dim),
        min_max_pos = mb_block_dim_min_max_pos(block_dim),

        
        
        adj_size = mb_block_dim_adj_size(block_dim),

        printerNozzleDiameter = mb_param_printerNozzleDiameter(config, settings) * mm2grd_xy,
        printerLayerHeight = mb_param_printerLayerHeight(config, settings) * mm2grd_z,
        

        /*
        * Top Plate, Recess Depth, Base Cutout
        */
        base_rounding_radius = mb_corner_radius_from_side_views(mb_param_baseRoundingRadius(config, settings)),

        top_plate_height_pref = mb_param_topPlateHeight(config, settings) * mbu2grd_z 
                                + mb_param_topPlateHeightAdjustment(config, settings) * mm2grd_z,
        
        cutout_min_depth = 1 - top_plate_height_pref,
        
        baseCutoutType = mb_param_baseCutoutType(config, settings),
        baseCutoutMaxDepth = mb_param_baseCutoutMaxDepth(config, settings) * mbu2grd_z,
        
        recess_depth_max = mod_size[2] - top_plate_height_pref - (baseCutoutType == "none" ? 0 : cutout_min_depth),
        
        recess = mb_param_recess(config, settings),
        recessDepth = mb_param_recessDepth(config, settings),
        recess_depth_final = recess ? (recessDepth != "auto" ? min(recessDepth, recess_depth_max) : recess_depth_max) : 0,
        cutout_depth_calc = max(0, min(baseCutoutMaxDepth, mod_size[2] - top_plate_height_pref - recess_depth_final)),
        top_plate_height_final = mod_size[2] - recess_depth_final - cutout_depth_calc,
        cutout_depth = baseCutoutType == "none" ? 0 : cutout_depth_calc,

        recess_walls = mb_qc_resolve(mb_param_recessWallThickness(config, settings)),
        recess_stud_padding =  mb_qc_resolve(mb_param_recessStudPadding(config, settings)),
        recessWallGaps = mb_to_array(mb_param_recessWallGaps(config, settings)),

        recessRoundingRadius = mb_param_recessRoundingRadius(config, settings),
        recess_rounding_radius = recessRoundingRadius == "auto" ? "auto" : mb_corner_radius_from_side_views([0, 0, recessRoundingRadius]),
        recess_rr_base = recess_rounding_radius == "auto" 
        ? base_rounding_radius
        : recess_rounding_radius,

        /*
        * Base Wall Thickness
        */
        baseWallThickness = mb_param_baseWallThickness(config, settings),
        baseClampThickness = mb_param_baseClampThickness(config, settings) * mm2grd_xy,
        base_clamp_outer = mb_bool4_value(mb_param_baseClampOuter(config, settings), baseClampThickness),
        
        stud_diameter = mb_param_studDiameter(config, settings),
        p_diameter = grid_cfg[1] - stud_diameter,
        wall_thickness_pref = (baseWallThickness == "auto" ? 0.5 * p_diameter : baseWallThickness) * mbu2grd_xy,
        wall_thickness_final = wall_thickness_pref + mb_param_baseWallThicknessAdjustment(config, settings) * mm2grd_xy,
        wall_thickness_clamp = wall_thickness_final + baseClampThickness,
        
        /*
        * Base Clamp
        */
        base_clamp = [
            baseClampThickness, // Thickness
            mb_param_baseClampHeight(config, settings) * mbu2grd_z, // Height
            mb_param_baseClampOffset(config, settings) * mbu2grd_z // Offset
        ],

        
        /*
        * Studs
        */
        has_studs = mb_param_studs(config, settings), // TODO
        stud_diameter_res = stud_diameter * mbu2grd_xy,
        stud_height_res = mb_param_studHeight(config, settings) * mbu2grd_z,

        stud_diameter_final = stud_diameter_res + mb_param_studDiameterAdjustment(config, settings) * mm2grd_xy,
        stud_height_final = stud_height_res + mb_param_studHeightAdjustment(config, settings) * mm2grd_z,
        stud_sink_final = mb_param_studBaseOverlap(config, settings) * mbu2grd_z,
        stud_rounding_final = mb_param_studRounding(config, settings) * mbu2grd_xy,
        stud_max_overhang = mb_param_studMaxOverhang(config, settings) * mbu2grd_xy,

        stud_padding = mb_qc_resolve(mb_param_studPadding(config, settings), false),
        studHoleDiameter  = mb_param_studHoleDiameter(config, settings),
        stud_hole_diameter = (studHoleDiameter == "auto" ? p_diameter : studHoleDiameter) * mbu2grd_xy 
                              + mb_param_studHoleDiameterAdjustment(config, settings) * mm2grd_xy,
        
        stud_icon = mb_param_studIcon(config, settings),
        stud_icon_dimensions = mb_param_studIconDimensions(config, settings),
        stud_icon_color = mb_param_studIconColor(config, settings),
        stud_icon_scale = mb_param_studIconScale(config, settings),
        stud_icon_depth = mb_param_studIconDepth(config, settings) * mbu2grd_z,

        stud_cutout_diameter = stud_diameter_res + mb_param_studCutoutDiameterAdjustment(config, settings) * mm2grd_xy,
        stud_cutout_height = stud_height_res + mb_param_studCutoutHeightAdjustment(config, settings) * mm2grd_z,

        //studClampOffsetClearance = mb_param_studClampOffsetClearance(config, settings) * mm2grd_z,
        studClampHeight = mb_param_studClampHeight(config, settings) * mbu2grd_z,
        
        studClampOffset = mb_param_studClampOffset(config, settings),
        
        stud_clamp_offset = studClampOffset == "auto" ? stud_height_res - studClampHeight : studClampOffset * mbu2grd_z,
        stud_clamp_height = min(studClampHeight, stud_height_res - stud_clamp_offset),
        stud_clamp_thickness = mb_param_studClampThickness(config, settings) * mbu2grd_xy,

        /*
        * Surface Pattern
        */
        surface_pattern = mb_param_surfacePattern(config, settings),
        surface_pattern_dimensions = mb_param_surfacePatternDimensions(config, settings),
        surface_pattern_offset = mb_param_surfacePatternOffset(config, settings),
        surface_pattern_size = mb_param_surfacePatternSize(config, settings),
        surface_pattern_color = mb_param_surfacePatternColor(config, settings),
        surface_pattern_padding = mb_qc_resolve(mb_param_surfacePatternPadding(config, settings)),
        surface_pattern_scale = mb_param_surfacePatternScale(config, settings),
        surface_pattern_depth = mb_param_surfacePatternDepth(config, settings),

        /*
        * Slope
        */
        slope_base_height_bottom = mb_param_slopeBaseHeightBottom(config, settings) * mbu2grd_z,
        slope_base_height_top = mb_param_slopeBaseHeightTop(config, settings) * mbu2grd_z,

        /*
        * Relief Cut
        */
        relief_cut_final = [
            mb_param_reliefCut(config, settings),
            mb_param_reliefCutThickness(config, settings) * mbu2grd_xy, 
            mb_param_reliefCutHeight(config, settings) * mbu2grd_z
        ],

        /*
        * Top Plate Helpers
        */
        topPlateHelperHeight = mb_param_topPlateHelperHeight(config, settings),
        topPlateHelperThickness = mb_param_topPlateHelperThickness(config, settings),
        top_plate_helpers_final = [
            mb_param_topPlateHelpers(config, settings),
            (topPlateHelperThickness == "auto" ? max(0.1, 0.5 * printerNozzleDiameter) : topPlateHelperThickness) * mm2grd_xy, 
            (topPlateHelperHeight == "auto" ? printerLayerHeight : topPlateHelperHeight) * mm2grd_z
        ],
        
        /*
        * Tube / Pin
        */
        tube_diameter = mb_param_tubeDiameter(config, settings),
        tube_diameter_adj = mb_param_tubeDiameterAdjustment(config, settings),
        pillar_org_wall_thickness = mb_param_pillarOriginalWallThickness(config, settings) * mbu2grd_xy,
        tube_diameter_original = stud_diameter_res + 2 * pillar_org_wall_thickness,  // TODO XYZ
        tube_diameter_xyz = [
            for(i = [0 : 2])
                (tube_diameter[i] == "auto" ? tube_diameter_original : (tube_diameter[i] * mbu2grd_xy)) + tube_diameter_adj[i] * mm2grd_xy
        ],
        hole_xyz_diameter = mb_param_holeXYZDiameter(config, settings),
        tube_hole_size_adj = mb_param_holeXYZDiameterAdjustment(config, settings),
        tube_hole_size_xyz = [
            for(i = [0 : 2])
                (hole_xyz_diameter[i] == "auto" ? stud_diameter_res : (hole_xyz_diameter[i] * mbu2grd_xy)) + tube_hole_size_adj[i] * mm2grd_xy
        ],
        pinDiameter = mb_param_pinDiameter(config, settings),
        pin_diameter = (pinDiameter == "auto" ? p_diameter : pinDiameter) * mbu2grd_xy 
                        + mb_param_pinDiameterAdjustment(config, settings) * mm2grd_xy,

        hole_xyz_inset_thickness = mb_param_holeXYZInsetThickness(config, settings),
        hole_xyz_inset_thickness_adj = mb_param_holeXYZInsetThicknessAdjustment(config, settings),

        tube_hole_inset_thickness = [
            for(i = [0 : 2])
                hole_xyz_inset_thickness[i] * mbu2grd_xy + hole_xyz_inset_thickness_adj[i] * mm2grd_xy
        ],

        hole_xyz_inset_depth = mb_param_holeXYZInsetDepth(config, settings),
        hole_xyz_inset_depth_adj = mb_param_holeXYZInsetDepthAdjustment(config, settings),
        
        tube_hole_inset_depth = [
            for(i = [0 : 2])
                hole_xyz_inset_depth[i] * mbu2grd_xy + hole_xyz_inset_depth_adj[i] * mm2grd_xy
        ],

        tube_hole_grid_offset_z = [
            for(i = [0 : 1])
                mb_param_holeXYGridOffsetZ(config, settings)[i] * mbu2grd_z
                            + mb_param_holeXYGridOffsetZAdjustment(config, settings)[i] * mm2grd_z
        ],

        tube_hole_grid_size_z = [
            for(i = [0 : 1])
                mb_param_holeXYGridSizeZ(config, settings)[i] * mbu2grd_z
                            + mb_param_holeXYGridSizeZAdjustment(config, settings)[i] * mm2grd_z
        ],

        tube_hole_min_top_margin = [
            for(i = [0 : 1])
                mb_param_holeXYMinTopMargin(config, settings)[i] * mbu2grd_z
        ],

        has_holes = [
            mb_param_holeX(config, settings),
            mb_param_holeY(config, settings),
            mb_param_holeZ(config, settings)
        ],

        /*
        * Tongue
        */
        tongue_thickness_adj = mb_param_tongueThicknessAdjustment(config, settings) * mm2grd_xy,
        tongue_rr = mb_param_tongueRoundingRadius(config, settings),
        tongue_groove_depth_clearance = mb_param_tongueGrooveDepthClearance(config, settings),
        
        tongue_final = [
            mb_param_tongue(config, settings),
            mb_param_tongueThickness(config, settings) * mbu2grd_xy + tongue_thickness_adj,
            mb_param_tongueHeight(config, settings) * mbu2grd_z,
            mb_param_tongueOffset(config, settings) * mbu2grd_xy - 0.5 * tongue_thickness_adj,
            mb_param_tongueClampThickness(config, settings) * mbu2grd_xy,
            mb_param_tongueClampHeight(config, settings) * mbu2grd_z,
            mb_param_tongueClampOffset(config, settings) * mbu2grd_z,
            tongue_rr == "auto" ? "auto" : mb_corner_radius_from_side_views([0, 0, tongue_rr]),
            tongue_groove_depth_clearance == "auto" ? printerLayerHeight : tongue_groove_depth_clearance * mm2grd_z
        ],

        /*
        * Stabilizers
        */
        stabilizerLayerOffset = mb_param_stabilizerLayerOffset(config, settings),
        stabilizers_res = [
            mb_param_stabilizers(config, settings), // Has Stabilizers
            mb_param_stabilizerThickness(config, settings) * mbu2grd_xy, // Thickness (mbu)
            mb_param_stabilizerHeight(config, settings) * mbu2grd_z, // Height (mbu)
            (stabilizerLayerOffset == "auto" ? printerLayerHeight : stabilizerLayerOffset) * mm2grd_z, // Offset (mm)
            mb_param_stabilizerExpansion(config, settings),                       // Expansion Each
            mb_param_stabilizerExpansionOffset(config, settings) * mbu2grd_z // Expansion Offset (mbu)
        ],

        /*
        * Connectors
        */
        connectorLength = mb_param_connectorLength(config, settings),
        
        c_auto = ["auto", "auto", "auto"],
        connector_length_xyz_male = connectorLength == "auto" ? c_auto : mb_array_mul(mul_mbu_to_grid, connectorLength),
        connector_depth_xyz_male = mb_array_mul(mul_mbu_to_grid, mb_param_connectorDepth(config, settings)),
        connector_width_xyz_male = mb_array_mul(mul_mbu_to_grid, mb_param_connectorWidth(config, settings)),
        
        connector_length_xyz_clearance = mb_array_mul(mul_mm_to_grid, mb_param_connectorLengthClearance(config, settings)),
        connector_side_xyz_clearance = mb_array_mul(mul_mm_to_grid, mb_param_connectorSideClearance(config, settings)),

        connector_length_xyz_female = connectorLength == "auto" ? c_auto : mb_array_add(connector_length_xyz_male, connector_length_xyz_clearance),
        connector_depth_xyz_female = mb_array_add(connector_depth_xyz_male, connector_side_xyz_clearance),
        connector_width_xyz_female = mb_array_add(connector_width_xyz_male, mb_array_mul(connector_side_xyz_clearance, 4.82842712)),
        
        /*
        * Masks
        */
        bevel_matrix = mb_block_dim_bevel_matrix(block_dim),
        slope = mb_block_dim_slope(block_dim),
        slope_socket = [
            slope_base_height_bottom, 
            slope_base_height_top
        ],
        
        /*
        * Prismoids
        */
        
        prism_base_outer = has_studs == false ? undef : mb_prismoid_contains_prepare(
            mb_prismoid_shape_resolve(
                shape = mb_block_part_model_data_item(
                    mb_block_part_prismoid(
                        block_dim = block_dim, 
                        expand = [[
                            for(f = [0 : 3])
                                -stud_padding[f],
                            0,
                            0,
                        ]],
                        socket = slope_socket,
                        slope = mb_block_dim_slope(block_dim),
                        radius = base_rounding_radius
                    )
                )
            ),
            1,
            0.5 * stud_diameter_res,
            stud_max_overhang,
            false,
            true
        ),

        prism_base_cutout = mb_prismoid_contains_prepare(
            mb_prismoid_shape_resolve(
                shape = mb_block_part_model_data_item(
                    mb_block_part_prismoid(
                        block_dim = block_dim, 
                        expand = [[
                            for(f = [0 : 3])
                                -wall_thickness_pref,
                            0,
                            0,
                        ]],
                        socket = slope_socket,
                        slope = mb_block_dim_slope(block_dim),
                        radius = base_rounding_radius
                    )
                )
            ),
            0,
            0.5 * stud_diameter_res,
            0,
            false,
            true
        ),

        prism_recess = has_studs == false || !recess ? undef : mb_prismoid_contains_prepare(
            mb_prismoid_shape_resolve(
                shape = mb_block_part_model_data_item(
                    mb_block_part_prismoid(
                        block_dim = block_dim, 
                        expand = [[
                            for(f = [0 : 3])
                                -(recess_walls[f] + recess_stud_padding[f]),
                            0,
                            mb_block_dim_face_edge_expand(
                                block_dim, 
                                adjusted = true, 
                                face = "z+", 
                                overlap = true
                            ),
                        ]],
                        radius = recess_rr_base,
                        rad_expand = recess_rounding_radius == "auto",
                        slope = slope,
                        socket = slope_socket
                    )
                )
            ),
            1,
            0.5 * stud_diameter_res,
            stud_max_overhang,
            false,
            true
        ),

        prism_recess_inv = has_studs == false || !recess ? undef : mb_prismoid_contains_prepare(
            mb_prismoid_shape_resolve(
                shape = mb_block_part_model_data_item(
                    mb_block_part_prismoid(
                        block_dim = block_dim, 
                        expand = [[
                            for(f = [0 : 3])
                                -(recess_walls[f] - stud_padding[f] + stud_max_overhang),
                            0,
                            mb_block_dim_face_edge_expand(
                                block_dim, 
                                adjusted = true, 
                                face = "z+", 
                                overlap = true
                            ),
                        ]],
                        radius = recess_rr_base,
                        rad_expand = recess_rounding_radius == "auto",
                        slope = slope,
                        socket = slope_socket
                    )
                )
            ),
            1,
            0.5 * stud_diameter_res,
            0,
            true,
            true
        )
    )
        [
            [
                size, 
                mod_size, 
                adj_size,
                center
            ], // 0 - Original Size / Mod Size
            [
                mb_param_quality(config, settings),
                mb_param_scadQualityProfile(config, settings),
                mb_param_scadQualityClassFactors(config, settings),
                mb_param_scadQualityClassMinSegments(config, settings),
                mb_param_scadQualitySegmentMultiplier(config, settings),
                mb_param_scadPreviewQuality(config, settings),
                mb_param_scadPreviewMaxMult(config, settings)
            ], // 1 - 
            top_plate_helpers_final, // 2 - 
            block_dim, // 3 - 
            [
                cutout_depth, 
                top_plate_height_final, 
                baseCutoutType, 
                wall_thickness_final, 
                base_clamp, 
                cutout_min_depth,
                mb_param_base(config, settings),
                mb_param_baseColor(config, settings),
                base_rounding_radius,
                wall_thickness_pref > 0,
                mb_qc_resolve(mb_param_baseCrop(config, settings), true)
            ], // 4 - Top Plate Height
            [
                slope_base_height_bottom, 
                slope_base_height_top, 
                mb_param_slopeBaseHeightInner(config, settings) * mbu2grd_z
            ], // 5 - Slope Base 
            [
                size_mod_res, 
                mb_block_dim_base_adj(block_dim)
            ], // 6 - Adjustments
            [
                grid_cfg, 
                scale
            ], // 7 - Units
            [
                recess, 
                recess_walls, 
                recess_depth_final, 
                recessWallGaps,
                recess_rounding_radius
            ], // 8 - Recesss & Relief Cut
            [
                top_plate_height_final
            ],  // 9 - Top Plate
            [
                undef, 
                undef, 
                undef, 
                undef,
                [prism_base_outer, prism_recess, prism_recess_inv, prism_base_cutout]
                
            ],  // 10 - 
            [
                top_plate_height_pref
            ],  // 11 - 
            relief_cut_final,  // 12 - 
            tongue_final,  // 13 - Tongue
            [
                stud_diameter_final, 
                stud_height_final, 
                stud_sink_final, 
                stud_rounding_final, 
                stud_diameter_res, 
                stud_max_overhang,
                has_studs,
                stud_cutout_diameter,
                stud_cutout_height,
                mb_param_studShift(config, settings),
                stud_hole_diameter,
                mb_param_studHoleClampThickness(config, settings),
                mb_param_studType(config, settings),
                mb_param_recessStuds(config, settings),
                mb_param_recessStudType(config, settings),
                mb_param_recessStudShift(config, settings),
                stud_clamp_thickness,
                stud_clamp_height,
                stud_clamp_offset,
                stud_padding,
                recess_stud_padding,
                mb_param_recessWallStuds(config, settings),
                mb_param_recessWallGapStuds(config, settings),
                mb_param_studAreas(config, settings)
            ],  // 14 - 
            [
                tube_diameter_xyz, 
                mb_param_pillars(config, settings), 
                pillar_org_wall_thickness, 
                pin_diameter,
                mb_param_pillarAreas(config, settings),
                mb_param_pillarInnerClampThickness(config, settings) * mm2grd_xy
            ],  // 15 - 
            stabilizers_res,  // 16 - 
            [
                mb_to_array(mb_param_baseWallGaps(config, settings))
            ],  // 17 - 
            [
                surface_pattern,
                surface_pattern_dimensions,
                surface_pattern_size,
                surface_pattern_offset,
                surface_pattern_padding,
                surface_pattern_color,
                surface_pattern_scale,
                surface_pattern_depth
            ],  // 18 - 
            [
                base_clamp_outer
            ],  // 19 - Inverted
            [
                id, 
                debug
            ], // 20 - ID, Debug
            [
                stud_icon,
                stud_icon_dimensions,
                undef,
                stud_icon_color,
                stud_icon_scale,
                stud_icon_depth
            ], // 21 - Stud Icon
            [
                mb_param_grille(config, settings),
                mb_param_grilleInverted(config, settings),
                mb_param_grilleDepth(config, settings) * mbu2grd_z,
                mb_param_grilleCount(config, settings)
            ], // 22 - Grille
            [
                mb_param_svg(config, settings),
                mb_param_svgDimensions(config, settings),
                mb_param_svgFace(config, settings),
                mb_array_mul(mul_mbu_to_grid, mb_param_svgDepth(config, settings)),
                mb_param_svgScale(config, settings),
                mb_param_svgOffset(config, settings),
                mb_param_svgColor(config, settings)
            ], // 23 - SVG Decorator
            [
                mb_param_connectors(config, settings),
                [
                    connector_length_xyz_male,
                    connector_length_xyz_female
                ],
                [
                    connector_depth_xyz_male,
                    connector_depth_xyz_female
                ],
                [
                    connector_width_xyz_male,
                    connector_width_xyz_female
                ]
            ], // 24 Connectors
            [
                mb_param_text(config, settings),
                mb_param_textFace(config, settings),
                mb_array_mul(mul_mbu_to_grid, mb_param_textDepth(config, settings)),
                mb_param_textFont(config, settings),
                mb_param_textSize(config, settings),
                mb_param_textSpacing(config, settings),
                mb_param_textAlign(config, settings),
                mb_param_textOffset(config, settings),
                mb_param_textColor(config, settings),
                mb_param_textStyle(config, settings)
            ], // 25 Text
            [
                mb_param_pcb(config, settings),
                mb_param_pcbDimensions(config, settings),
                mb_array_mul(mb_param_pcbOffset(config, settings), mm2grd_xy),
                mb_param_pcbSocketDiameter(config, settings) * mm2grd_xy,
                mb_param_pcbSocketHoleDiameter(config, settings) * mm2grd_xy,
                mb_param_pcbSocketHeight(config, settings) * mm2grd_z,
                mb_param_pcbSockets(config, settings)
            ], // 26 PCB
            [
                mb_param_screwHoles(config, settings),
                mb_array_mul(mul_mm_to_grid, mb_param_screwHoleDiameter(config, settings)),
                mb_array_mul(mul_mm_to_grid, mb_param_screwHoleDepth(config, settings)),
                mb_array_mul(mul_mm_to_grid, mb_param_screwHoleInsetThickness(config, settings)),
                mb_array_mul(mul_mm_to_grid, mb_param_screwHoleInsetDepth(config, settings))
            ], // 27 - Screw Holes
            [
                has_holes,
                tube_hole_size_xyz,
                mb_param_holeXYZShift(config, settings),
                tube_hole_inset_thickness,
                tube_hole_inset_depth,
                tube_hole_grid_offset_z,
                tube_hole_grid_size_z,
                tube_hole_min_top_margin,
                mb_param_holeXYZEdgeMode(config, settings),
                [mb_param_holeXAreas(config, settings), mb_param_holeYAreas(config, settings), mb_param_holeZAreas(config, settings)]
            ] // 28 - Pin Holes
        ];

/*
* Getters
*/

function mb_block_get_dim(block_obj) =                              block_obj[3];

function mb_block_get_size(block_obj) =                             block_obj[0][0];
function mb_block_get_mod_size(block_obj) =                         block_obj[0][1];
function mb_block_get_size_adjusted(block_obj) =                    block_obj[0][2];
function mb_block_get_center(block_obj) =                           block_obj[0][3];

function mb_block_get_id(block_obj) =                               block_obj[20][0];

function mb_block_get_base_clamp_outer(block_obj) =                 block_obj[19][0];

// Quality

function mb_block_get_quality(block_obj) =                          block_obj[1][0];
function mb_block_get_scad_quality_profile(block_obj) =             block_obj[1][1];
function mb_block_get_scad_quality_class_factors(block_obj) =       block_obj[1][2];
function mb_block_get_scad_quality_class_min_segments(block_obj) =  block_obj[1][3];
function mb_block_get_scad_quality_segment_multiplier(block_obj) =  block_obj[1][4];
function mb_block_get_scad_preview_quality(block_obj)            =  block_obj[1][5];
function mb_block_get_scad_preview_max_mult(block_obj)           =  block_obj[1][6];

// Slope
function mb_block_get_slope_socket(block_obj) =                     [block_obj[5][0], block_obj[5][1]];
function mb_block_get_slope_base_height_bottom(block_obj) =          block_obj[5][0];
function mb_block_get_slope_base_height_inner(block_obj) =          block_obj[5][2];

function mb_block_get_base_cutout_depth(block_obj) =                block_obj[4][0];


function mb_block_get_base_adj(block_obj) =                         block_obj[6][1];
function mb_block_get_size_mod(block_obj) =                         block_obj[6][0];

function mb_block_get_base_wall_thickness(block_obj) =              block_obj[4][3];
function mb_block_has_base(block_obj) =                             block_obj[4][6];
function mb_block_get_base_color(block_obj) =                       block_obj[4][7];
function mb_block_get_base_rounding_radius(block_obj) =             block_obj[4][8];
function mb_block_has_base_walls(block_obj) =                       block_obj[4][9];
function mb_block_get_base_crop(block_obj) =                        block_obj[4][10];

// Top Plate
function mb_block_get_top_plate_height(block_obj) =                 block_obj[4][1];
function mb_block_get_top_plate_height_pref(block_obj) =            block_obj[11][0];

function mb_block_has_top_plate_helpers(block_obj) =                block_obj[2][0];
function mb_block_get_top_plate_helpers_thickness(block_obj) =      block_obj[2][1];
function mb_block_get_top_plate_helpers_height(block_obj) =         block_obj[2][2];

// Recess
function mb_block_has_recess(block_obj) =                           block_obj[8][0];
function mb_block_get_recess_wall_thickness(block_obj) =            block_obj[8][1];
function mb_block_get_recess_depth(block_obj) =                     block_obj[8][2];
function mb_block_get_recess_wall_gaps(block_obj) =                 block_obj[8][3];
function mb_block_get_recess_rounding_radius(block_obj) =           block_obj[8][4];


function mb_block_get_base_wall_gaps(block_obj) =                   block_obj[17][0];

function mb_block_get_grid_cfg(block_obj) =                         block_obj[7][0];

function mb_block_get_scale(block_obj) =                            block_obj[7][1];

// Relief Cut
function mb_block_has_relief_cut(block_obj) =                       block_obj[12][0];
function mb_block_get_relief_cut_thickness(block_obj) =             block_obj[12][1];
function mb_block_get_relief_cut_height(block_obj) =                block_obj[12][2];

// Base Clamp
function mb_block_get_base_clamp_thickness(block_obj) =             block_obj[4][4][0];
function mb_block_get_base_clamp_height(block_obj) =                block_obj[4][4][1];
function mb_block_get_base_clamp_offset(block_obj) =                block_obj[4][4][2];

// Base Cutout

function mb_block_get_base_cutout_min_depth(block_obj) =            block_obj[4][5];
function mb_block_has_standard_cutout(block_obj) =                  block_obj[4][2] == "standard";

// Grille
function mb_block_get_grille(block_obj) =                           block_obj[22][0];
function mb_block_is_grille_inverted(block_obj) =                   block_obj[22][1];
function mb_block_get_grille_depth(block_obj) =                     block_obj[22][2];
function mb_block_get_grille_count(block_obj) =                     block_obj[22][3];

// Stabilizers
function mb_block_has_stabilizers(block_obj) =                      block_obj[16][0];
function mb_block_get_stabilizer_thickness(block_obj) =             block_obj[16][1];
function mb_block_get_stabilizer_height(block_obj) =                block_obj[16][2];
function mb_block_get_stabilizer_start_offset(block_obj) =          block_obj[16][3];
function mb_block_get_stabilizer_expansion(block_obj) =             block_obj[16][4];
function mb_block_get_stabilizer_expansion_offset(block_obj) =      block_obj[16][5];

// Tubes
function mb_block_get_tube_diameter(block_obj, axis) =              block_obj[15][0][mb_axis_to_int(axis)];

// Pillars
function mb_block_has_pillars(block_obj) =                          block_obj[15][1];
function mb_block_get_pillar_wall_thickness(block_obj) =            block_obj[15][2];
function mb_block_get_pin_diameter(block_obj) =                     block_obj[15][3];
function mb_block_get_pillar_areas(block_obj) =                     block_obj[15][4];
function mb_block_get_pillar_inner_clamp_thickness(block_obj) =     block_obj[15][5];

// Holes
function mb_block_has_holes(block_obj, axis) =                      block_obj[28][0][mb_axis_to_int(axis)];
function mb_block_get_hole_xyz_diameter(block_obj, axis) =          block_obj[28][1][mb_axis_to_int(axis)];
function mb_block_get_hole_xyz_shift(block_obj, axis) =             block_obj[28][2][mb_axis_to_int(axis)];
function mb_block_get_hole_xyz_inset_thickness(block_obj, axis) =   block_obj[28][3][mb_axis_to_int(axis)];
function mb_block_get_hole_xyz_inset_depth(block_obj, axis) =       block_obj[28][4][mb_axis_to_int(axis)];
function mb_block_get_hole_xy_grid_offset_z(block_obj, axis) =      block_obj[28][5][mb_axis_to_int(axis)];
function mb_block_get_hole_xy_grid_size_z(block_obj, axis) =        block_obj[28][6][mb_axis_to_int(axis)];
function mb_block_get_hole_xy_min_top_margin(block_obj, axis) =     block_obj[28][7][mb_axis_to_int(axis)];
function mb_block_get_hole_xyz_edge_mode(block_obj, axis) =         block_obj[28][8][mb_axis_to_int(axis)];
function mb_block_get_hole_xyz_areas(block_obj, axis) =             block_obj[28][9][mb_axis_to_int(axis)];

// Studs
function mb_block_get_stud_diameter(block_obj, adjusted = true) =   block_obj[14][adjusted ? 0 : 4];
function mb_block_get_stud_height(block_obj) =                      block_obj[14][1];
function mb_block_get_stud_base_overlap(block_obj) =                block_obj[14][2];
function mb_block_get_stud_rounding(block_obj) =                    block_obj[14][3];
function mb_block_get_stud_max_overhang(block_obj) =                block_obj[14][5];
function mb_block_has_studs(block_obj) =                            block_obj[14][6];
function mb_block_get_stud_cutout_diameter(block_obj) =             block_obj[14][7];
function mb_block_get_stud_cutout_height(block_obj) =               block_obj[14][8];
function mb_block_get_stud_shift(block_obj) =                       block_obj[14][9];
function mb_block_get_stud_hole_diameter(block_obj) =               block_obj[14][10];
function mb_block_get_stud_hole_clamp_thickness(block_obj) =        block_obj[14][11];
function mb_block_get_stud_type(block_obj) =                        block_obj[14][12];
function mb_block_has_recess_studs(block_obj) =                     block_obj[14][13];
function mb_block_get_recess_stud_type(block_obj) =                 block_obj[14][14];
function mb_block_get_recess_stud_shift(block_obj) =                block_obj[14][15];
function mb_block_get_stud_padding(block_obj) =                     block_obj[14][19];
function mb_block_get_recess_stud_padding(block_obj) =              block_obj[14][20];
function mb_block_get_recess_wall_studs(block_obj) =                block_obj[14][21];
function mb_block_get_recess_wall_gap_studs(block_obj) =            block_obj[14][22];
function mb_block_get_stud_areas(block_obj) =                       block_obj[14][23];

// Stud Clamp
function mb_block_get_stud_clamp_thickness(block_obj) =             block_obj[14][16];
function mb_block_get_stud_clamp_height(block_obj) =                block_obj[14][17];
function mb_block_get_stud_clamp_offset(block_obj) =                block_obj[14][18];

// Stud Icon
function mb_block_get_stud_icon(block_obj) =                        block_obj[21][0];
function mb_block_get_stud_icon_dimensions(block_obj) =             block_obj[21][1];
function mb_block_get_stud_icon_color(block_obj) =                  block_obj[21][3];
function mb_block_get_stud_icon_scale(block_obj) =                  block_obj[21][4];
function mb_block_get_stud_icon_depth(block_obj) =                  block_obj[21][5];

// Surface Pattern
function mb_block_get_surface_pattern(block_obj) =                  block_obj[18][0];
function mb_block_get_surface_pattern_dimensions(block_obj) =       block_obj[18][1];
function mb_block_get_surface_pattern_size(block_obj) =             block_obj[18][2];
function mb_block_get_surface_pattern_offset(block_obj) =           block_obj[18][3];
function mb_block_get_surface_pattern_padding(block_obj) =          block_obj[18][4];
function mb_block_get_surface_pattern_color(block_obj) =            block_obj[18][5];
function mb_block_get_surface_pattern_scale(block_obj) =            block_obj[18][6];
function mb_block_get_surface_pattern_depth(block_obj) =            block_obj[18][7];

// Tongue
function mb_block_has_tongue(block_obj) =                           block_obj[13][0];
function mb_block_get_tongue_thickness(block_obj, groove) =         block_obj[13][1];
function mb_block_get_tongue_height(block_obj, groove) =            block_obj[13][2] + (groove ? block_obj[13][8] : 0);
function mb_block_get_tongue_offset(block_obj, groove) =            block_obj[13][3];
function mb_block_get_tongue_clamp_thickness(block_obj, groove) =   block_obj[13][4];
function mb_block_get_tongue_clamp_height(block_obj, groove) =      block_obj[13][5];
function mb_block_get_tongue_clamp_offset(block_obj, groove) =      block_obj[13][6];
function mb_block_get_tongue_rounding_radius(block_obj, groove) =   block_obj[13][7];



// Groove
function mb_block_has_groove(block_obj) =                           block_obj[4][2] == "groove";

// Connectors
function mb_block_get_connectors(block_obj) =                       block_obj[24][0];
function mb_block_get_connector_length(block_obj, face, subtract) = block_obj[24][1][subtract ? 1 : 0][(face == 4 || face == 5) ? 0 : 2];
function mb_block_get_connector_depth(block_obj, face, subtract) =  block_obj[24][2][subtract ? 1 : 0][(face == 4 || face == 5) ? 2 : 0];
function mb_block_get_connector_width(block_obj, face, subtract) =  block_obj[24][3][subtract ? 1 : 0][0];

// Shapes
function mb_block_get_surface_shape(block_obj) =                    block_obj[10][0];
function mb_block_get_recess_surface_shape(block_obj) =             block_obj[10][1];
function mb_block_get_recess_inverse_shape(block_obj) =             block_obj[10][2];

function mb_block_get_prism_masks(block_obj) =                 block_obj[10][4];

// SVG Decorator
function mb_block_get_svg(block_obj) =                              block_obj[23][0];
function mb_block_get_svg_dimensions(block_obj) =                   block_obj[23][1];
function mb_block_get_svg_face(block_obj) =                         block_obj[23][2];
function mb_block_get_svg_depth(block_obj) =                        block_obj[23][3];
function mb_block_get_svg_scale(block_obj) =                        block_obj[23][4];
function mb_block_get_svg_offset(block_obj) =                       block_obj[23][5];
function mb_block_get_svg_color(block_obj) =                        block_obj[23][6];

// Text Decorator
function mb_block_get_text(block_obj) =                             block_obj[25][0];
function mb_block_get_text_face(block_obj) =                        block_obj[25][1];
function mb_block_get_text_depth(block_obj) =                       block_obj[25][2];
function mb_block_get_text_font(block_obj) =                        block_obj[25][3];
function mb_block_get_text_size(block_obj) =                        block_obj[25][4];
function mb_block_get_text_spacing(block_obj) =                     block_obj[25][5];
function mb_block_get_text_align(block_obj) =                       block_obj[25][6];
function mb_block_get_text_offset(block_obj) =                      block_obj[25][7];
function mb_block_get_text_color(block_obj) =                       block_obj[25][8];
function mb_block_get_text_style(block_obj) =                       block_obj[25][9];

// PCB
function mb_block_get_pcb(block_obj) =                             block_obj[26][0];
function mb_block_get_pcb_dimensions(block_obj) =                  block_obj[26][1];
function mb_block_get_pcb_offset(block_obj) =                      block_obj[26][2];
function mb_block_get_pcb_socket_diameter(block_obj) =             block_obj[26][3];
function mb_block_get_pcb_socket_hole_diameter(block_obj) =        block_obj[26][4];
function mb_block_get_pcb_socket_height(block_obj) =               block_obj[26][5];
function mb_block_get_pcb_sockets(block_obj) =                     block_obj[26][6];

// Screw Holes
function mb_block_get_screw_holes(block_obj) =                     block_obj[27][0];
function mb_block_get_screw_hole_diameter(block_obj) =             block_obj[27][1];
function mb_block_get_screw_hole_depth(block_obj) =                block_obj[27][2];
function mb_block_get_screw_hole_inset_thickness(block_obj) =      block_obj[27][3];
function mb_block_get_screw_hole_inset_depth(block_obj) =          block_obj[27][4];

/*
* TODO Rename or delete
*/

function mb_block_default_multiplier(block_obj) =
    mb_unit_mul(mb_block_get_grid_cfg(block_obj), scale = mb_block_get_scale(block_obj), from="grd", to="mm");

function mb_block_grd_z2xy(block_obj, grd_z) = 
    let(grid_cfg = mb_block_get_grid_cfg(block_obj))
        grd_z / (grid_cfg[1] / grid_cfg[2]);

function mb_block_grd_xy2z(block_obj, grd_xy) = 
    let(grid_cfg = mb_block_get_grid_cfg(block_obj))
        grd_xy * (grid_cfg[1] / grid_cfg[2]);

function mb_block_obj_size(block_obj, unit = "grd") = 
    mb_block_unit_convert(block_obj, mb_block_get_size(block_obj), from = "grd", to = unit);

function mb_block_obj_size_mod(block_obj, unit = "grd") = 
    mb_block_unit_convert(block_obj, mb_block_get_mod_size(block_obj), from = "grd", to = unit);

function mb_block_obj_size_adj(block_obj, unit = "grd") = 
    mb_block_unit_convert(block_obj, mb_block_get_size_adjusted(block_obj), from = "grd", to = unit);

function mb_block_size_mod(block_obj, unit = "grd") = 
    mb_block_unit_convert(block_obj, mb_block_get_size_mod(block_obj), from = "grd", to = unit);

function mb_block_base_adj(block_obj, unit = "grd") = 
    mb_block_unit_convert(block_obj, mb_block_get_base_adj(block_obj), from = "grd", to = unit);

function mb_block_unit_convert(block_obj, v, from = "grd", to="mm") = 
    let(
        mul = mb_unit_mul(mb_block_get_grid_cfg(block_obj), 
            scale = mb_block_get_scale(block_obj), 
            from = from, 
            to = to
        )
    )
    is_num(v) || (is_list(v) && len(v) <= 3) ? 
        mb_resolve_xyz(xyz = v, mul = mul) :
        (is_list(v) && len(v) == 4) ? [v[0] * mul[0], v[1] * mul[0], v[2] * mul[1], v[3] * mul[1]] :
        (is_list(v) && len(v) <= 6) ? [v[0] * mul[0], v[1] * mul[0], v[2] * mul[1], v[3] * mul[1], v[4] * mul[2], len(v) > 5 ? v[5] * mul[2] : undef] :
        undef;

/*
* END TODO Rename or delete
*/

function mb_block_base_cutout_ceiling_offset(block_obj, face, off = 0, cut = false) = 
    let(
        block_dim = mb_block_get_dim(block_obj),
        face = mb_face_to_int(face),
        offs = [
            mb_block_get_base_cutout_depth(block_obj),
            mb_block_get_recess_depth(block_obj) + mb_block_get_top_plate_height(block_obj)
        ]
    )
    face == 4 || face == 5 ? (face == 4 ? -(offs[0] - off) : -(offs[1] - off)) + mb_block_dim_overlap(block_dim, overlap = cut) : undef;

function mb_block_in_base_cutout(block_obj, off) =
    let(
        prism_masks = mb_block_get_prism_masks(block_obj)
    )
    mb_prismoid_contains_prepared(
        prism_masks[3],
        off
    );

/**
* -----------------------
* Positioning / Alignment
* -----------------------
*/

function mb_block_align_offset(block_obj, align, invert = false) = 
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_pos = mb_block_dim_min_max_pos(block_dim),
        mod_size = mb_block_dim_mod_size(block_dim),
        size = mb_block_dim_size(block_dim),
        align = mb_align_resolve(align),
        sgn = invert ? -1 : 1
    )
    [
        align[0] == "start" ? sgn * 0.5 * size[0] :
        align[0] == "end" ? sgn * -0.5 * size[0] : 
        0,

        align[1] == "start" ? sgn * 0.5 * size[1] :
        align[1] == "end" ? sgn * -0.5 * size[1] : 
        0,

        align[2] == "start" ? sgn * 0.5 * size[2] :
        align[2] == "end" ? sgn * -0.5 * size[2] : 
        0
    ];


/**
* -----
* Studs
* -----
*/

function mb_block_stud_cutouts_range(block_obj) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1]
    )
    [
        [start_index_x : end_index_x],
        [start_index_y : end_index_y]
    ];

function mb_block_stud_cutout_render(block_obj, x, y) =
    let(
        stud_offset = mb_block_stud_cutout_offset(block_obj, x, y)
    )
    !mb_block_in_base_cutout(block_obj, stud_offset);

function mb_block_stud_range(block_obj) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_top(block_dim),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1]
    )
    [
        [start_index_x : end_index_x],
        [start_index_y : end_index_y]
    ];

function mb_block_stud_render(block_obj, x, y) =
    let(
        has_studs = mb_block_has_studs(block_obj),
        stud_areas = mb_block_get_stud_areas(block_obj),
        item = get_area_selection(stud_areas, true, x, y, has_studs)
    )
    item == false ? false : 
    let(
        block_dim = mb_block_get_dim(block_obj),
        prism_masks = mb_block_get_prism_masks(block_obj),
        prism_base_outer = prism_masks[0],
        prism_recess = prism_masks[1],
        prism_recess_inv = prism_masks[2],
        stud_diameter = mb_block_get_stud_diameter(block_obj, false),
        stud_diameter_adj = mb_block_get_stud_diameter(block_obj, true),
        stud_hole_diameter = mb_block_get_stud_hole_diameter(block_obj),
        stud_type = (item == "pin" || item == "hollow") ? item : mb_block_get_stud_type(block_obj),
        
        has_recess = mb_block_has_recess(block_obj),
        has_recess_studs = mb_block_has_recess_studs(block_obj),
        has_recess_wall_studs = mb_block_get_recess_wall_studs(block_obj),
        has_recess_wall_gap_studs = mb_block_get_recess_wall_gap_studs(block_obj),
        stud_max_overhang = mb_block_get_stud_max_overhang(block_obj),
        
        stud_shift = mb_block_get_stud_shift(block_obj),
        off = stud_shift ? 1 : 0.5,
        stud_offset = mb_block_pos_to_offset(block_obj, [x + off, y + off, undef]),
        stud_padding = mb_block_get_stud_padding(block_obj),

        stud_area = [
            x + off - 0.5 * stud_diameter - stud_padding[0] + stud_max_overhang,
            x + off + 0.5 * stud_diameter + stud_padding[1] - stud_max_overhang,
            y + off - 0.5 * stud_diameter - stud_padding[2] + stud_max_overhang,
            y + off + 0.5 * stud_diameter + stud_padding[3] - stud_max_overhang
        ],
        
        recess_stud_shift = mb_block_get_recess_stud_shift(block_obj),
        r_off = recess_stud_shift ? 1 : 0.5,
        recess_stud_offset = mb_block_pos_to_offset(block_obj, [x + r_off, y + r_off, undef]),
        recess_stud_padding = mb_block_get_recess_stud_padding(block_obj),
        
        recess_stud_area = [
            x + r_off - 0.5 * stud_diameter - recess_stud_padding[0] + stud_max_overhang,
            x + r_off + 0.5 * stud_diameter + recess_stud_padding[1] - stud_max_overhang,
            y + r_off - 0.5 * stud_diameter - recess_stud_padding[2] + stud_max_overhang,
            y + r_off + 0.5 * stud_diameter + recess_stud_padding[3] - stud_max_overhang
        ],

        in_recess = has_recess && has_recess_studs && mb_prismoid_contains_prepared(
            prism_recess,
            recess_stud_offset
        ),

        rwgs = mb_block_get_recess_wall_gaps(block_obj),

        found_rec = [
            if(has_recess && has_recess_studs && has_recess_wall_gap_studs && !in_recess)
                for(rwg = rwgs)
                    let(
                        gap_data = mb_block_recess_wall_gap(block_obj, rwg)
                    )
                    for(gap = gap_data)
                        let(
                            face = gap[0],
                            axis = mb_face_to_axis(face),
                            axis_op = mb_axis_inverse(axis),
                            fc = mb_axis_faces(axis_op),
                            gap_start_offset = gap[5],
                            gap_end_offset = gap[6]
                        )
                        if(
                            (recess_stud_area[fc[0]] >= gap_start_offset && recess_stud_area[fc[0]] <= gap_end_offset)
                            && (recess_stud_area[fc[1]] >= gap_start_offset && recess_stud_area[fc[1]] <= gap_end_offset)
                        )
                        1
        ],
        

        

        

        render_stud = in_recess || mb_prismoid_contains_prepared(
            prism_base_outer,
            len(found_rec) > 0 ? recess_stud_offset : stud_offset
        ),

        on_recess_wall = render_stud && has_recess && !in_recess && !mb_prismoid_contains_prepared(
            prism_recess_inv,
            stud_offset
        ),

        

        
        
        found = [
            if(has_recess && has_recess_wall_studs && on_recess_wall)
                for(rwg = rwgs)
                    let(
                        gap_data = mb_block_recess_wall_gap(block_obj, rwg)
                    )
                    for(gap = gap_data)
                        let(
                            face = gap[0],
                            axis = mb_face_to_axis(face),
                            axis_op = mb_axis_inverse(axis),
                            fc = mb_axis_faces(axis_op),
                            gap_start_offset = gap[5],
                            gap_end_offset = gap[6]
                        )
                        if(
                            (stud_area[fc[0]] >= gap_start_offset && stud_area[fc[0]] <= gap_end_offset)
                            || (stud_area[fc[1]] >= gap_start_offset && stud_area[fc[1]] <= gap_end_offset)
                        )
                        1
        ],
         
        in_rec = in_recess || len(found_rec) > 0,
        
    )
    [
        render_stud && (!has_recess || in_rec || (on_recess_wall && len(found) == 0)),
        in_rec ? recess_stud_offset : stud_offset,
        in_rec,
        stud_type == "solid" ? 0.5 * stud_diameter_adj : [0.5 * stud_hole_diameter, 0.5 * stud_diameter_adj]
    ];

function mb_block_stud_cutout_offset(block_obj, x, y) =
    let(
        
    )
    mb_block_pos_to_offset(block_obj, [x + 0.5, y + 0.5, undef]);



/*
* ----------
* Connectors
* ----------
*/

function mb_block_connector_face(block_obj, connector, opposite = false) =
    let(
        f = mb_face_to_int(connector[0]),
        face = opposite ? mb_face_opposite(f) : f
    )
    face;

function mb_block_connector_gender(block_obj, connector) =
    let(connector_gender = connector[2])
    is_bool(connector_gender) ? connector_gender :
    is_string(connector_gender) ?
    (connector_gender != "female") :
    is_num(connector_gender) ? (connector_gender != 0) : true;

function mb_block_connector_dir(block_obj, connector) =
    let(
        face = mb_block_connector_face(block_obj, connector),
        dir = mb_axis_to_int(connector[1])
    )
    face == 4 || face == 5 ? (dir < 0 || dir > 1 ? 0 : dir) : 2;

function mb_block_connector_align(block_obj, connector) =
   mb_align_word_resolve(connector[3]);

function mb_block_connector_render(block_obj, connector, subtract) =
    let(
        connector_gender = mb_block_connector_gender(block_obj, connector)
    )
    (!subtract && connector_gender) || (subtract && !connector_gender);

function mb_block_connector_range(block_obj, connector) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        padding_start = is_undef(connector[4]) ? 0 : connector[4],
        padding_end = is_undef(connector[5]) ? 0 : connector[5],
        face = mb_block_connector_face(block_obj, connector),
        axis = mb_face_to_axis(face),
        dir = mb_block_connector_dir(block_obj, connector),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1]
    )
    axis == 1 || dir == 1 ?
        [start_index_x + padding_start : end_index_x - padding_end] : 
        [start_index_y + padding_start : end_index_y - padding_end];

function mb_block_connector_offset(block_obj, connector, xy) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        face = mb_block_connector_face(block_obj, connector),
        dir = mb_block_connector_dir(block_obj, connector),
        axis = mb_face_to_axis(face),
        face_sign = mb_face_sign(face),
       
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        off_xy = (face == 4 || face == 5) ? undef : (face_sign == -1 ? min_max_index[0][axis] : min_max_index[1][axis] + 1),
        off_z = (face == 5) ? (min_max_index[1][2] + 1) : (face == 4) ? min_max_index[0][2] : undef
    )
    mb_block_pos_to_offset(block_obj, [(axis == 0 || dir == 0) ? off_xy : (xy + 0.5), (axis == 1 || dir == 1) ? off_xy : (xy + 0.5), off_z]);

/*
* -----------
* Screw Holes
* -----------
*/
function mb_block_screw_hole_offset(block_obj, axis, off) =
    mb_block_pos_to_offset(block_obj, mb_axis_offset2d(axis, off, shift = [0.5, 0.5, 0.5]));

/*
* -----
* Tubes
* -----
*/

function mb_block_tube_xy_range(block_obj, axis) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        mod_size = mb_block_dim_mod_size(block_dim),
        axis = mb_axis_to_int(axis),
        hole_axis = mb_axis_inverse(axis),
        min_max_index_full = mb_block_dim_min_max_index_full(block_dim),
        min_max_index_all = mb_block_dim_min_max_index(block_dim),
        
        
        hole_xyz_edge_mode = mb_block_get_hole_xyz_edge_mode(block_obj, hole_axis),
        hole_xyz_diameter = mb_block_get_hole_xyz_diameter(block_obj, hole_axis),
        inset_thickness = mb_block_get_hole_xyz_inset_thickness(block_obj, hole_axis),
        tube_hole_grid_offset_z = mb_block_get_hole_xy_grid_offset_z(block_obj, hole_axis),
        tube_hole_grid_size_z = mb_block_get_hole_xy_grid_size_z(block_obj, hole_axis),
        tube_hole_min_top_margin = mb_block_get_hole_xy_min_top_margin(block_obj, hole_axis),
        hole_shift = mb_block_get_hole_xyz_shift(block_obj, hole_axis),

        // TODO Edge z mode
        hole_max_rows = mb_vertical_hole_count(
            rect_height = mod_size[2],
            first_hole_center_from_bottom = tube_hole_grid_offset_z,
            hole_diameter = hole_xyz_diameter + inset_thickness,
            hole_center_spacing = tube_hole_grid_size_z,
            min_top_margin = tube_hole_min_top_margin
        ),

        start_index_xy = hole_xyz_edge_mode[0] == "start" || hole_xyz_edge_mode[0] == "all" 
            ? min_max_index_all[0][hole_axis] - 1 : min_max_index_full[0][hole_axis],
        end_index_xy = hole_xyz_edge_mode[0] == "end" || hole_xyz_edge_mode[0] == "all" 
            ? min_max_index_all[1][hole_axis] + 1 : min_max_index_full[1][hole_axis],

        range_offset_start = 0,
        range_offset_end = hole_shift[0] ? 0 : -1
    )
    [
        [(start_index_xy + range_offset_start) : (end_index_xy + range_offset_end)],
        [0 : hole_max_rows - 1]
    ];

function mb_block_tube_xy_render(block_obj, axis, xy, z) =
    let(
        axis = mb_axis_to_int(axis),
        hole_axis = mb_axis_inverse(axis),
        has_holes = mb_block_has_holes(block_obj, hole_axis),
        hole_areas = mb_block_get_hole_xyz_areas(block_obj, hole_axis),
        item = get_area_selection(hole_areas, true, xy, z, has_holes)
    )
    item == true;

function mb_block_tube_xy_offset(block_obj, axis, xy, z) =
    let(
        axis = mb_axis_to_int(axis),
        hole_axis = mb_axis_inverse(axis),
        tube_hole_grid_offset_z = mb_block_get_hole_xy_grid_offset_z(block_obj, hole_axis),
        tube_hole_grid_size_z = mb_block_get_hole_xy_grid_size_z(block_obj, hole_axis),
        tube_shift = mb_block_get_hole_xyz_shift(block_obj, hole_axis),
        tube_offset_xy = tube_shift[0] ? 0.5 : 1,
    )
    mb_block_pos_to_offset(block_obj, [
        axis == 1 ? xy + tube_offset_xy : undef, 
        axis == 0 ? xy + tube_offset_xy : undef, 
        tube_hole_grid_offset_z + z * tube_hole_grid_size_z
    ]);

function mb_block_tube_xy_radius(block_obj, axis, xy, z, hole = false) =
    let(
        axis = mb_axis_to_int(axis),
        hole_axis = mb_axis_inverse(axis),
        tube_diameter = mb_block_get_tube_diameter(block_obj, axis),
        hole_xyz_diameter = mb_block_get_hole_xyz_diameter(block_obj, hole_axis)
        
    )
    0.5 * (hole ? hole_xyz_diameter : tube_diameter);

function mb_block_tube_xy_hole_inset(block_obj, axis, xy, z) =
    let(
        hole_axis = mb_axis_inverse(axis),
        inset_thickness = mb_block_get_hole_xyz_inset_thickness(block_obj, hole_axis),
        inset_depth = mb_block_get_hole_xyz_inset_depth(block_obj, hole_axis)
    )
    [inset_thickness, inset_depth];

/**
* -------
* Z-Holes
* -------
*/

function mb_block_tube_z_range(block_obj) =
    let(
        hole_axis = mb_axis_to_int("z"),
        x_axis = mb_axis_to_int("x"),
        y_axis = mb_axis_to_int("y"),
        block_dim = mb_block_get_dim(block_obj),
        mod_size = mb_block_dim_mod_size(block_dim),
        min_max_index_full = mb_block_dim_min_max_index_full(block_dim),
        min_max_index_all = mb_block_dim_min_max_index(block_dim),
        
        
        hole_xyz_edge_mode = mb_block_get_hole_xyz_edge_mode(block_obj, hole_axis),
        hole_xyz_diameter = mb_block_get_hole_xyz_diameter(block_obj, hole_axis),
        inset_thickness = mb_block_get_hole_xyz_inset_thickness(block_obj, hole_axis),
        hole_shift = mb_block_get_hole_xyz_shift(block_obj, hole_axis),

        start_index_x = hole_xyz_edge_mode[0] == "start" || hole_xyz_edge_mode[0] == "all" 
            ? min_max_index_all[0][x_axis] - 1 : min_max_index_full[0][x_axis],
        end_index_x = hole_xyz_edge_mode[0] == "end" || hole_xyz_edge_mode[0] == "all" 
            ? min_max_index_all[1][x_axis] + 1 : min_max_index_full[1][x_axis],

        start_index_y = hole_xyz_edge_mode[1] == "start" || hole_xyz_edge_mode[1] == "all" 
            ? min_max_index_all[0][y_axis] - 1 : min_max_index_full[0][y_axis],
        end_index_y = hole_xyz_edge_mode[1] == "end" || hole_xyz_edge_mode[1] == "all" 
            ? min_max_index_all[1][y_axis] + 1 : min_max_index_full[1][y_axis],

        range_x_offset_start = 0,
        range_x_offset_end = hole_shift[0] ? 0 : -1,
        range_y_offset_start = 0,
        range_y_offset_end = hole_shift[1] ? 0 : -1
    )
    [
        [(start_index_x + range_x_offset_start) : (end_index_x + range_x_offset_end)],
        [(start_index_y + range_y_offset_start) : (end_index_y + range_y_offset_end)],
    ];

function mb_block_tube_z_render(block_obj, x, y) =
    let(
        z_axis = mb_axis_to_int("z"),
        has_holes = mb_block_has_holes(block_obj, z_axis),
        hole_areas = mb_block_get_hole_xyz_areas(block_obj, z_axis),
        item = get_area_selection(hole_areas, true, x, y, has_holes)
    )
    item == true;

function mb_block_tube_z_hole_inset(block_obj, x, y) =
    let(
        z_axis = mb_axis_to_int("z"),
        inset_thickness = mb_block_get_hole_xyz_inset_thickness(block_obj, z_axis),
        inset_depth = mb_block_get_hole_xyz_inset_depth(block_obj, z_axis)
    )
    [inset_thickness, inset_depth];

function mb_block_tube_z_radius(block_obj, x, y, hole = false) =
    let(
        z_axis = mb_axis_to_int("z"),
        tube_diameter = mb_block_get_tube_diameter(block_obj, z_axis),
        hole_xyz_diameter = mb_block_get_hole_xyz_diameter(block_obj, z_axis)
        
    )
    0.5 * (hole ? hole_xyz_diameter : tube_diameter);

function mb_block_tube_z_offset(block_obj, x, y) =
    let(
        z_axis = mb_axis_to_int("z"),
        tube_shift = mb_block_get_hole_xyz_shift(block_obj, z_axis),
        _ = echo(ts=tube_shift),
        tube_offset_x = tube_shift[0] ? 0.5 : 1,
        tube_offset_y = tube_shift[1] ? 0.5 : 1
    )
    mb_block_pos_to_offset(block_obj, [
        x + tube_offset_x, 
        y + tube_offset_y, 
        undef
    ]);
/**
* -------
* Pillars
* -------
*/

function mb_block_pillar_range(block_obj) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1],
        is_pin = mb_block_pillar_is_pin(block_obj),
        range_offset_start = (is_pin[0] || is_pin[1]) && !(is_pin[0] && is_pin[1]) 
            ? [is_pin[0] ? 0 : 1, is_pin[1] ? 0 : 1] 
            : [1, 1],
        range_offset_end = [0, 0]
    )
    [
        [start_index_x + range_offset_start[0] : end_index_x + range_offset_end[0]],
        [start_index_y + range_offset_start[1] : end_index_y + range_offset_end[1]]
    ];

function mb_block_pillar_render(block_obj, x, y) =
    let(
        has_pillars = mb_block_has_pillars(block_obj),
        pillar_areas = mb_block_get_pillar_areas(block_obj),
        item = get_area_selection(pillar_areas, true, x-1, y-1, has_pillars)
    )
    item == true;

function mb_block_pillar_offset(block_obj, x, y) = //TODO
    let(
        is_pin = mb_block_pillar_is_pin(block_obj, x, y),
        tube_offset = is_pin[0] || is_pin[1] 
            ? [is_pin[0] ? 0.5 : 0, is_pin[1] ? 0.5 : 0] 
            : [0, 0]
    )
    mb_block_pos_to_offset(block_obj, [x + tube_offset[0], y + tube_offset[1], undef]);

function mb_block_pillar_is_pin(block_obj, x = undef, y = undef) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1],
        is_pin = [end_index_x - start_index_x == 0, end_index_y - start_index_y == 0],
    )
    is_pin;

function mb_block_pillar_radius(block_obj, x, y) =
    let(
        is_pin = mb_block_pillar_is_pin(block_obj, x, y),

        tube_z_diameter = mb_block_get_tube_diameter(block_obj, "z"),
        tube_z_hole_size = mb_block_get_hole_xyz_diameter(block_obj, "z"),
        pin_diameter = mb_block_get_pin_diameter(block_obj)
        
    )
    is_pin[0] || is_pin[1] 
        ? 0.5 * pin_diameter 
        : [0.5 * tube_z_hole_size, 0.5 * tube_z_diameter];

/**
* -----------
* Stabilizers
* -----------
*/

function mb_block_stabilizer_range(block_obj, axis) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        axis = mb_axis_to_int(axis),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1])
    axis == 1 ? 
    [
        [start_index_x + 1 : end_index_x],
        [start_index_y : end_index_y]
    ] :
    [
        [start_index_x : end_index_x],
        [start_index_y + 1 : end_index_y]
    ];

function mb_block_stabilizer_segment_offset(block_obj, axis, x, y) =
    let(
        axis = mb_axis_to_int(axis)
    )
    mb_block_pos_to_offset(block_obj, axis == 1 ? [x, y + 0.5, undef] : [x + 0.5, y, undef]);

function mb_block_stabilizer_segment_size(block_obj, axis, x, y) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1],
        axis = mb_axis_to_int(axis),
        top_plate_helpers_thickness = mb_block_get_top_plate_helpers_thickness(block_obj),
        top_plate_helpers_height = mb_block_get_top_plate_helpers_height(block_obj),
        tube_z_diameter = mb_block_get_tube_diameter(block_obj, "z"),
        pillar_wall_thickness = mb_block_get_pillar_wall_thickness(block_obj),
        default_segment_length = 1 - tube_z_diameter + pillar_wall_thickness,
        segment_thickness = mb_block_get_stabilizer_thickness(block_obj),
        stabilizer_expansion = mb_block_get_stabilizer_expansion(block_obj),
        base_cutout_depth = mb_block_get_base_cutout_depth(block_obj),
        segment_height_expanded = max(base_cutout_depth - mb_block_get_stabilizer_expansion_offset(block_obj), 0),
        is_pin = mb_block_pillar_is_pin(block_obj, axis),
        expanded = axis == 1 ? 
            is_pin[1] || ((x % stabilizer_expansion) == 0 && ((end_index_x - start_index_x) > 2)): 
            is_pin[0] || ((y % stabilizer_expansion) == 0 && ((end_index_y - start_index_y) > 2)),
        seg_size = [
            axis == 1 ? segment_thickness : default_segment_length, 
            axis == 1 ? default_segment_length : segment_thickness, 
            (expanded ? segment_height_expanded : mb_block_get_stabilizer_height(block_obj)) + (axis == 1 ? -mb_block_get_stabilizer_start_offset(block_obj) : 0)
        ]
    )
    [
        seg_size,
        [
            (axis == 1 ? 2 * top_plate_helpers_thickness : 0),
            (axis == 0 ? 2 * top_plate_helpers_thickness : 0),
            top_plate_helpers_height
        ]
    ];

function mb_block_stabilizer_segment_expand(block_obj, axis, x, y) =
    let(    
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        axis = mb_axis_to_int(axis),
        tube_z_diameter = mb_block_get_tube_diameter(block_obj, "z"),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1],
    )    
    [
        axis == 0 && x == start_index_x ? 0.5 * tube_z_diameter : 0, 
        axis == 0 && x == end_index_x ? 0.5 * tube_z_diameter : 0, 
        axis == 1 && y == start_index_y ? 0.5 * tube_z_diameter : 0, 
        axis == 1 && y == end_index_y ? 0.5 * tube_z_diameter : 0
    ];

function mb_block_stabilizer_segment_render(block_obj, axis, x, y) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index_bottom(block_dim),
        axis = mb_axis_to_int(axis = axis),
        start_index_x = min_max_index[0][0],
        start_index_y = min_max_index[0][1],
        end_index_x = min_max_index[1][0],
        end_index_y = min_max_index[1][1],
        stablilizer_thickness = mb_block_get_stabilizer_thickness(block_obj),
        
        x_min = x - 0.5 * stablilizer_thickness,
        x_max = x + 0.5 * stablilizer_thickness,
        y_min = y - 0.5 * stablilizer_thickness,
        y_max = y + 0.5 * stablilizer_thickness
    )
    !((axis == 0 && x == start_index_x && mb_block_in_base_wall_gap(block_obj, "x-", y_min, y_max)) ||
    (axis == 0 && x == end_index_x && mb_block_in_base_wall_gap(block_obj, "x+", y_min, y_max)) || 
    (axis == 1 && y == start_index_y && mb_block_in_base_wall_gap(block_obj, "y-", x_min, x_max)) || 
    (axis == 1 && y == end_index_y && mb_block_in_base_wall_gap(block_obj, "y+", x_min, x_max))
    );





/**
* ------
* Recess 
* ------
*/  

function mb_block_recess_wall_gap(block_obj, gap) = 
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index(block_dim),
        mod_size = mb_block_get_mod_size(block_obj),
        recess_wall_thickness = mb_block_get_recess_wall_thickness(block_obj),
        gap = mb_to_array(gap),
        faces = mb_face_split(gap[0], ["x-", "x+", "y-", "y+"])
    )
    [
        for(face = faces)
            let(
                axis = mb_face_to_axis(face),
                axis_inverse = mb_axis_inverse(axis),
                gap_start_pos = is_undef(gap[1]) ? min_max_index[0][axis_inverse] : max(min_max_index[0][axis_inverse], gap[1]),
                gap_start_wall_length = gap_start_pos - min_max_index[0][axis_inverse],
                max_gap_length = mod_size[axis_inverse] - gap_start_wall_length,
                gap_length = is_undef(gap[2]) ? max_gap_length : min(max_gap_length, gap[2]),
                rwt = recess_wall_thickness[axis == 0 ? 0 : 2],
                gap_wall_thickness = is_undef(gap[3]) || gap[3] == "auto" ? rwt : gap[3],
                gap_start_offset = max(rwt, gap_start_wall_length + gap_wall_thickness),
                gap_end_offset = max(rwt, mod_size[axis_inverse] - gap_length - gap_start_wall_length + gap_wall_thickness)
            )
            [
                face,
                gap_start_pos,
                gap_length,
                gap_start_offset,
                gap_end_offset,
                min_max_index[0][axis_inverse] + gap_start_offset,
                min_max_index[1][axis_inverse] + 1 - gap_end_offset,
            ]
    ];

function mb_block_recess_rounding_radius(block_obj, omit_face = undef) =
    let(
        recess_rr = mb_block_get_recess_rounding_radius(block_obj),
        recess_rounding_radius = recess_rr == "auto" 
        ? mb_block_get_base_rounding_radius(block_obj)
        : recess_rr
    )
    _mb_block_rounding_radius(
        recess_rounding_radius, 
        xy = true, 
        xz = false, 
        yz = false, 
        omit_face = omit_face
    );


function mb_block_recess_floor_offset(block_obj, face, off = 0, overlap = false) =
    let(
        block_dim = mb_block_get_dim(block_obj),
        face = mb_face_to_int(face),
        offs = [
            mb_block_get_base_cutout_depth(block_obj) + mb_block_get_top_plate_height(block_obj),
            mb_block_get_recess_depth(block_obj)
        ]
    )
    face == 4 || face == 5 ? (face == 4 ? -(offs[0] - off) : -(offs[1] - off)) + mb_block_dim_overlap(block_dim, overlap = overlap) : undef;


/**
* ---------
* Base Wall
* ---------
*/ 

function mb_block_slope_partial(block_obj, top_offset, f) = 
    let(
        block_dim = mb_block_get_dim(block_obj),
        slope_base_height_inner = mb_block_get_slope_base_height_inner(block_obj),
        slope_base_height_bottom = mb_block_get_slope_base_height_bottom(block_obj),
        mod_size = mb_block_dim_mod_size(block_dim),
        
        slope = mb_block_dim_slope(block_dim),
        slope_pos = mb_slope_filter(slope, 1),
        base_cutout_depth = mb_block_get_base_cutout_depth(block_obj),
    )
    slope_pos[f] == 0 ? 0 : (base_cutout_depth - top_offset - slope_base_height_inner) * (slope_pos[f] / (mod_size[2] - slope_base_height_bottom));

function mb_block_base_wall_gap(block_obj, gap) = 
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index(block_dim),
        mod_size = mb_block_get_mod_size(block_obj),
        wall_thickness = mb_block_get_base_wall_thickness(block_obj),
        faces = mb_face_split(gap[0], ["x-", "x+", "y-", "y+"])
    )
    [
        for(face = faces)
        
        let(
            axis = mb_face_to_axis(face),
            axis_inverse = mb_axis_inverse(axis),
            gap_start_pos = is_undef(gap[1]) ? min_max_index[0][axis_inverse] : max(min_max_index[0][axis_inverse], gap[1]),
            gap_start_wall_length = gap_start_pos - min_max_index[0][axis_inverse],
            max_gap_length = mod_size[axis_inverse] - gap_start_wall_length,
            gap_length = is_undef(gap[2]) ? 1 : min(max_gap_length, gap[2]),
            gap_start_offset = gap_start_wall_length + wall_thickness,
            gap_end_offset = mod_size[axis_inverse] - gap_length - gap_start_wall_length + wall_thickness
        )
        [
            face,
            gap_start_pos,
            gap_length,
            gap_start_offset,
            gap_end_offset,
            min_max_index[0][axis_inverse] + gap_start_offset,
            min_max_index[1][axis_inverse] + 1 - gap_end_offset
        ]
    ];


function mb_block_in_base_wall_gap(block_obj, face, pos_min, pos_max) = 
    let(
        face = mb_face_to_int(face),
        wall_gaps = mb_block_get_base_wall_gaps(block_obj),
        found = [
            for(wall_gap = wall_gaps)
               let(gaps = mb_block_base_wall_gap(block_obj, wall_gap))
               for(g = gaps)
                if(face == g[0] && ((pos_min > g[5] && pos_min < g[6]) || (pos_max > g[5] && pos_max < g[6]))) 1
        ]
    )
    len(found) > 0;



function mb_block_base_rounding_radius(block_obj, xy = true, xz = true, yz = true, omit_face = undef) =
    _mb_block_rounding_radius(
        mb_block_get_base_rounding_radius(block_obj), 
        xy = xy, 
        xz = xz, 
        yz = yz, 
        omit_face = omit_face
    );


/**
* ------
* Tongue
* ------
*/

function mb_block_tongue_wall_gap(block_obj, gap, clamp = false, groove = false) = 
    let(
        block_dim = mb_block_get_dim(block_obj),
        min_max_index = mb_block_dim_min_max_index(block_dim),
        mod_size = mb_block_get_mod_size(block_obj),
        gap = mb_to_array(gap),
        tongue_offset = mb_block_get_tongue_offset(block_obj),
        tongue_height = mb_block_get_tongue_height(block_obj),
        tongue_thickness = mb_block_get_tongue_thickness(block_obj),
        tongue_clamp_offset = mb_block_get_tongue_clamp_offset(block_obj),
        tongue_clamp_height = mb_block_get_tongue_clamp_height(block_obj),
        tongue_clamp_thickness = mb_block_get_tongue_clamp_thickness(block_obj),
        wall_thickness = groove
            ? tongue_offset - (clamp ? tongue_clamp_thickness : 0)
            : tongue_offset + tongue_thickness + (clamp ? tongue_clamp_thickness : 0),
        faces = mb_face_split(gap[0], ["x-", "x+", "y-", "y+"])
    )
    [
        for(face = faces)
        
        let(
            axis = mb_face_to_axis(face),
            axis_inverse = mb_axis_inverse(axis),
            gap_start_pos = is_undef(gap[1]) ? min_max_index[0][axis_inverse] : max(min_max_index[0][axis_inverse], gap[1]),
            gap_start_wall_length = gap_start_pos - min_max_index[0][axis_inverse],
            max_gap_length = mod_size[axis_inverse] - gap_start_wall_length,
            gap_length = is_undef(gap[2]) ? max_gap_length : min(max_gap_length, gap[2]),
            gap_start_offset = gap_start_wall_length + wall_thickness,
            gap_end_offset = mod_size[axis_inverse] - gap_length - gap_start_wall_length + wall_thickness
        )
        [
            face,
            gap_start_pos,
            gap_length,
            gap_start_offset,
            gap_end_offset,
            min_max_index[0][axis_inverse] + gap_start_offset,
            min_max_index[1][axis_inverse] + 1 - gap_end_offset
        ]
    ];

    

function mb_block_tongue_rounding_radius(block_obj, groove, omit_face = undef) =
    let(
        tongue_rr = mb_block_get_tongue_rounding_radius(block_obj, groove),
        tongue_rounding_radius = tongue_rr == "auto" 
        ? mb_block_get_base_rounding_radius(block_obj)
        : tongue_rr
    )
    _mb_block_rounding_radius(
        tongue_rounding_radius, 
        xy = true, 
        xz = false, 
        yz = false, 
        omit_face = omit_face
    );


/**
* ----
* Misc
* ----
*/ 


function mb_block_pos_to_offset(block_obj, pos) = 
    let(center = mb_block_get_center(block_obj))
        [is_undef(pos[0]) ? 0 : pos[0] - center[0], is_undef(pos[1]) ? 0 : pos[1] - center[1], is_undef(pos[2]) ? 0 : pos[2] - center[2]];
        
/**
* ---------------
* Private Helpers
* ---------------
*/ 

function _mb_block_base_rounding_omit(face, corner_j) =
    face == 0 ? corner_j == 0 || corner_j == 1 || corner_j == 2 || corner_j == 3 :
    face == 1 ? corner_j == 4 || corner_j == 5 || corner_j == 6 || corner_j == 7 :
    face == 2 ? corner_j == 0 || corner_j == 1 || corner_j == 6 || corner_j == 7 :
    face == 3 ? corner_j == 2 || corner_j == 3 || corner_j == 4 || corner_j == 5 :
    false;

function _mb_block_rounding_radius(rounding_radius, xy = true, xz = true, yz = true, omit_face = undef) =
    let(
        face = is_undef(omit_face) ? undef : mb_face_to_int(omit_face)
    )
    [
        for(i = [0 : len(rounding_radius) - 1])
            [
            for(j = [0 : len(rounding_radius[i]) - 1])
                is_undef(rounding_radius[i][j]) ? undef 
                : _mb_block_base_rounding_omit(face, j) ? undef 
                : [
                    xy ? rounding_radius[i][j][0] : 0, 
                    xz ? rounding_radius[i][j][1] : 0, 
                    yz ? rounding_radius[i][j][2] : 0,
                ]
            ]
    ];

 /*
* Grid
*/
function in_grid_area(a, b, p0, p1) = 
       (a >= p0[0]) 
    && (b >= p0[1])
    && (a <= p1[0]) 
    && (b <= p1[1]); //[xy-, xy+, yz-, yz+]

/*
function get_grid_item(items, defaultValue, a, b, i = 0, prev = false) = 
    (is_bool(items) 
        ? (items == false ? false : defaultValue) 
        : (
            (i >= len(items)) 
                ? prev 
                : get_grid_item(
                    items, 
                    defaultValue, 
                    a, 
                    b, 
                    i + 1, 
                    is_bool(items[i]) 
                        ? (items[i] == false ? false : defaultValue) 
                        : (
                            in_grid_area(a, b, items[i][0], items[i][1]) 
                            ? (items[i][2] == undef ? defaultValue : items[i][2]) 
                            : prev
                        )
                )
        )
    );*/

function get_area_selection(items, defaultValue, a, b, prev = false, i = 0) = 
    (i >= len(items)) 
        ? prev 
        : get_area_selection(
            items, 
            defaultValue, 
            a, 
            b, 
            in_grid_area(a, b, items[i][0], items[i][1]) 
                    ? (items[i][2] == undef ? defaultValue : items[i][2]) 
                    : prev, 
            i + 1
        );
    

function _mb_block_model_surface_shape(bevel_matrix, slope, stud_padding) =
    let(
        exp = mb_array_add(mb_slope_filter(slope, 1, -1), mb_array_mul(stud_padding, -1)),
    )
    mb_poly_expand(bevel_matrix, 0, exp);

function _mb_block_model_recess_surface_shape(bevel_matrix, slope, recess_wall_thickness, recess_stud_padding) =
    let(
        pad = mb_array_add(recess_wall_thickness, recess_stud_padding),
        exp = mb_array_add(mb_slope_filter(slope, 1, -1), mb_array_mul(pad, -1)),
    )
    mb_poly_expand(bevel_matrix, 0, exp);

function _mb_block_model_recess_inverse_shape(bevel_matrix, slope, recess_wall_thickness, stud_padding, stud_max_overhang) =
    let(
        pad = mb_array_add(mb_array_sub_simple(recess_wall_thickness, stud_padding), stud_max_overhang),
        exp = mb_array_add(mb_slope_filter(slope, 1, -1), mb_array_mul(pad, -1)),
    )
    mb_poly_expand(bevel_matrix, 0, exp);

/*
* -------------
* END BLOCK OBJ
* -------------
*/