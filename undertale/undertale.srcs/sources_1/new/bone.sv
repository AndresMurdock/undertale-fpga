/*
Created by: Andres Murdock 
Date: 11/18/2026

Key Inputs: 
- frame_clk
- [31:0] keycode

Key Outputs:
- BoneX
- attack_started
- wave_filled

This module implements the drawing, dimensions, placement, and speed 
of the first attack sequence (attack#1) by the boss at startup, creating a wave-like 
pattern of "bone" obstacles. 


*/
module bone (
    input  logic        frame_clk,
    input  logic        Reset,
    input logic         stop_bone_recycle,
    input logic         start_bone_wave,
    input  logic [31:0] keycode,

    output logic [9:0]  BoneX,
    output logic        attack_started, 
    output logic        wave_filled
);

    logic start_requested;
    logic next_step;        
    logic [9:0] BoneX_next; // The position requested before wrapping. 
    assign BoneX_next = BoneX + 10'd4 + next_step;  
              
          
    

    always_comb begin 
        start_requested = 1'b0; 

        //Loop through all four key pressed slots in the keycode gpio and check if any of them is a movement key. Each key slot  is 8 bits long. 

        for(int i =0; i< 4; i++) begin
        case(keycode[i*8+:8]) 
        //WASD 
        8'h1A: start_requested = 1'b1; 
        8'h16: start_requested = 1'b1;
        8'h04: start_requested = 1'b1;
        8'h07:start_requested = 1'b1;
        default: begin end //Do nothing
        endcase
        end


    end


    always_ff @(posedge frame_clk or posedge Reset) begin
        if(Reset)begin
        BoneX <= 10'd234;
        attack_started <= 1'b0;
        wave_filled <= 1'b0;
        next_step <= 1'b0; 
        end
        else if (!attack_started) begin
        if(start_requested)
        attack_started <= 1'b1;
        end


    // Once the attack is started... 
       else if (start_bone_wave && BoneX < 10'd567) begin

            // Check whether to recycle the current bone and handle wrapping a bone that exits, back to the start. 
            if(!stop_bone_recycle && BoneX_next >= 10'd426)begin
            BoneX <= BoneX_next - 10'd192; 
            wave_filled <= 1'b1;
            end

            else begin
            BoneX <= BoneX_next; //Alter wave speed by one pixel every frame.                 
            end
            if(next_step==0)begin 
            next_step<= 1'b1; 
            end
            else begin 
            next_step <= 1'b0;                
            end
        end
    end

endmodule