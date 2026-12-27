/**
 * MachineBlocks.com Block File
 *
 * Name: MartianMicro AnyClosure Corner
 * Filename: Corner.scad
 * FQN: com.martianmicro.anyclosure.Corner
 *
 * Copyright (c) 2022 - 2025 Jan Philipp Knoeller <pk@pksoftware.de>
 *
 * Visit martianmicro.com for more information.
 */

/*
* Imports
*/
use <../../../../../lib/block.scad>;
use <../config/DefaultConfigSet.scad>;

/*
* Customization
*/

// Config Profile
configProfile = "preview"; // [preview:Preview, print:Print]

//Size (Bounding Box)
size = [4, 4, 9];

//Direction
direction = "west"; // [west:West, north:North, east:East, south:South]

//Corner Rounding
cornerRounding = 0.5; // .25

//Wall Thickness
wallThickness = 1; // [1:1:4]

//Top Height
topHeight = 1; // [1:1:4]

// Color
baseColor = "#303D4E"; // [#58B99D:Turquoise, #4A9E86:Green Sea, #65C97A:Emerald, #55AB68:Nephritis, #5296D5:Peter River, #437EB4:Belize Hole, #925CB1:Amethyst, #8548A8:Wisteria, #38485C:Wet Asphalt, #303D4E:Midnight Blue, #EAC645:Sun Flower, #E7A03C:Orange, #D4813A:Carrot, #C05A23:Pumpkin, #D65745:Alizarin, #B14434:Pomegranate, #EDF0F1:Clouds, #BEC3C6:Silver, #98A4A6:Concrete, #98A4A6:Asbestos]

//Assembly
assembly = "merged"; // [unassembled:Unassembled, assembled:Assembled, merged:Merged]

// Render Groups
renderGroups = "all"; // [all:All, bottom:Bottom, top:Top]

/* [Hidden] */
mb_config = mb__com__machineblocks__scad__config__DefaultConfigSet__func__config(configProfile);


/*
* Main Module Call
*/
mb__com__martianmicro__anyclosure__Corner(
    config = mb_config,
    settings = [
        ["size", size],
        ["cornerRounding", cornerRounding],
        ["wallThickness", wallThickness],
        ["baseColor", baseColor],
        ["direction", direction],
        ["assembly", assembly],
        ["renderGroups", renderGroups]
    ]
);

/*
* Main Module Definition
*/
module mb__com__martianmicro__anyclosure__Corner(config = undef, settings = undef){
    // Native Parameters (provided by "mb_block()")
    blockId = mb_param_id(config, settings, "mm.anyclosure.corner");
    size = mb_param_size(config, settings, [4,4,9]);
    offset = mb_param_offset(config, settings);
    direction = mb_param_direction(config, settings);
    align = mb_param_align(config, settings);
    baseColor = mb_param_baseColor(config, settings);
    
    // Custom Parameters
    cornerRounding = mb_param(config, settings, "cornerRounding", 0.5);
    wallThickness = mb_param(config, settings, "wallThickness", 1);

    // Resolve Base Side Adjustments
    baseSideAdjustment = mb_param_baseAdjustment(config, settings);
    
    // Resolve assembly
    assembly = mb_assembly(config, settings, size, direction);
    renderGroups = mb_param_renderGroups(config, settings);

    // Wrapper Block
    mb_block(
        config = config,
        settings = [
            ["id", blockId],
            ["base", false],
            ["studs", false],
            ["size", size],
            ["align", align],
            ["offset", offset],
            ["direction", direction]
        ]
    ){
        // Render Groups
        group_top = "top";
        group_bottom = "bottom";

        //START Panel X
        part_pbx = "pbx";
        ns_pbx = part_pbx;

        mb_block(
            config = config,
            settings = [
                ["id", mb_block_id(blockId, part_pbx)],
                ["render", mb_group_render(renderGroups, group_bottom)],
                ["size", [size[0], wallThickness, size[2] - topHeight]],
                ["baseWallGaps", [["y+", 0, wallThickness]]],
                ["offset", [0, 0, 0]],
                ["recess", true],
                ["tongue", mb_assembly_tongue(assembly, renderGroups, group_bottom)],
                //["recessWallGaps", "y+"],
                ["tongueClampThickness", 0.1],
                ["baseAdjustment", mb_params_filter(baseSideAdjustment, ns_pbx)],
                ["baseRoundingRadius", [[2.5*cornerRounding, 0, 0, 0], [2.5*cornerRounding, 0, 0, 0], [cornerRounding, 0, 0, 0]]],
                ["baseColor", baseColor]
            ]
        );

        part_ptx = "ptx";
        ns_ptx = part_ptx;
            
        mb_block(
            config = config,
            settings = [
                ["id", mb_block_id(blockId, part_ptx)],
                ["render", mb_group_render(renderGroups, group_top)],
                ["size", [size[0], wallThickness, topHeight]],
                ["baseWallGaps", [["y+", 0, wallThickness]]],
                ["offset", mb_assembly_offset([0, 0, size[2] - topHeight], assembly, renderGroups, group_top)],
                //["recessWallGaps", "y+"],
                ["tongueClampThickness", 0.1],
                ["baseCutoutType", mb_assembly_groove(assembly, renderGroups, group_top)],
                ["baseAdjustment", mb_params_filter(baseSideAdjustment, ns_ptx)],
                ["baseRoundingRadius", [[0, 2.5*cornerRounding, 0, 0], [0, 2.5*cornerRounding, 0, 0], [cornerRounding, 0, 0, 0]]],
                ["baseColor", baseColor]
            ]
        );
        //END Panel X

        //START Panel Y
        part_pby = "pby";
        ns_pby = part_pby;

        mb_block(
            config = config,
            settings = [
                ["id", mb_block_id(blockId, part_pby)],
                ["render", mb_group_render(renderGroups, group_bottom)],
                ["size", [wallThickness, size[1], size[2] - topHeight]],
                ["baseWallGaps", [["x+", 0, wallThickness]]],
                ["offset", [0, 0, 0]],
                ["recess", true],
                ["tongue", mb_assembly_tongue(assembly, renderGroups, group_bottom)],
                //["recessWallGaps", "x+"],
                ["tongueClampThickness", 0.1],
                ["baseAdjustment", mb_params_filter(baseSideAdjustment, ns_pby)],
                ["baseRoundingRadius", [[2.5*cornerRounding, 0, 0, 0], [2.5*cornerRounding, 0, 0, 0], [cornerRounding, 0, 0, 0]]],
                ["baseColor", baseColor]
            ]
        );
        
        part_pty = "pty";
        ns_pty = part_pty;

        mb_block(
            config = config,
            settings = [
                ["id", mb_block_id(blockId, part_pty)],
                ["render", mb_group_render(renderGroups, group_top)],
                ["size", [wallThickness, size[1], topHeight]],
                ["baseWallGaps", [["x+", 0, wallThickness]]],
                ["offset", mb_assembly_offset([0, 0, size[2] - topHeight], assembly, renderGroups, group_top)],
                //["recessWallGaps", "x+"],
                ["tongueClampThickness", 0.1],
                ["baseCutoutType", mb_assembly_groove(assembly, renderGroups, group_top)],
                ["baseAdjustment", mb_params_filter(baseSideAdjustment, ns_pty)],
                ["baseRoundingRadius", [[0, 2.5*cornerRounding, 0, 0], [0, 2.5*cornerRounding, 0, 0], [cornerRounding, 0, 0, 0]]],
                ["baseColor", baseColor]
            ]
        ); 

        //END Panel Y
    }
    
}