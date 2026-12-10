`timescale 1ns / 1ps

/*
 Engineer: Andres Murdock 
 Create Date: 12/01/2026 03:14:29 PM

Description:  
Undertale attack obstacle course involving jumping through horizontal moving obstacles. 
Since this attack logic is resused throughout the boss fight with 
changes to obstacle position and speed, this module will be configurable. 
This module only handles positioning, speed, and gap width of one moving column. 
Collision detection and player movement are handled in other modules. 

- There is one obstacle variation called a blue bone that doesn't affect the logic too much in this module but does affect collision detection and RGB in color_mapper.sv (I ran out of time to implement a blue bone attack though)
*/



module Bone_Cross_Jump(
input logic frame_clk, Reset, start, from_left,
input logic top_ena, bottom_ena, top_blue, bottom_blue,
input logic [3:0] speed,
input logic [9:0] top_y, bottom_y,

output logic busy, done, top_on, bottom_on, top_blue_on, bottom_blue_on,
output logic [9:0] bone_x, top_y_on, bottom_y_on
    );




// Column position info
logic dir;
logic [3:0] speed_setting;   // step size of the column. 
logic [7:0] travel_distance; // Distance traveled so far since beginning. 
logic [8:0] next_travel;    // The next calculated position of the column on the next frame.
assign next_travel = travel_distance + speed_setting;

// Handle updating position tracking. If dir = 1 then bone starts at x = 200 and moves RIGHT, else dir =0: bone starts at x = 440 and moves LEFT. 
always_comb begin
    if(dir)
    bone_x = 10'd200 + travel_distance;
    else
    bone_x = 10'd440 - travel_distance;
    end


always_ff @(posedge frame_clk or posedge Reset)begin
    if(Reset)begin 
    busy <= 1'b0; 
    done <= 1'b0; 
    travel_distance <= 8'd0;
    dir <= 1'b0;
    speed_setting <= 4'd0;
    top_on <= 1'b0;
    bottom_on <= 1'b0;
    top_blue_on <= 1'b0;
    bottom_blue_on <= 1'b0;
    top_y_on <= 10'd0;
    bottom_y_on <= 10'd0;
    end

    else begin
    done <= 1'b0; 

    
    //Launch 
    if(start && busy == 1'b0 && speed > 1'b0 )begin 
    busy<=1'b1;  
    travel_distance <= 8'd0; 
    speed_setting <= speed;
    dir <= from_left;
    top_on <= top_ena;
    bottom_on <= bottom_ena;
    top_blue_on <= top_blue;
    bottom_blue_on <= bottom_blue;
    top_y_on <= top_y;
    bottom_y_on <= bottom_y; 
    end

    // Moving 
    else if(busy==1'b1 )begin 
         
    //Check if still inside arena bounds
    if(next_travel>=9'd243)begin 
    busy<=1'b0; 
    done<=1'b1; 
    end


    // Make sure the travel distance is clamped inside the arena. 
    else if(travel_distance<120 && next_travel >= 120)begin  
    travel_distance <= 120; 
    end

    //Update the travel distance. 
    else begin 
    travel_distance <= next_travel[7:0]; 
    end 
    end
        
end
end



endmodule
