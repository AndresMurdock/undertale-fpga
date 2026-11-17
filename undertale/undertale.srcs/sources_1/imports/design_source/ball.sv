//-------------------------------------------------------------------------
//    Ball.sv                                                            --
//    Viral Mehta                                                        --
//    Spring 2005                                                        --
//                                                                       --
//    Modified by Stephen Kempf     03-01-2006                           --
//                                  03-12-2007                           --
//    Translated by Joe Meng        07-07-2013                           --
//    Modified by Zuofu Cheng       08-19-2023                           --
//    Modified by Satvik Yellanki   12-17-2023                           --
//    Fall 2024 Distribution                                             --
//                                                                       --
//    For use with ECE 385 USB + HDMI Lab                                --
//    UIUC ECE Department                                                --
//-------------------------------------------------------------------------


module  ball 
( 
    input  logic        Reset, 
    input  logic        frame_clk,
    input logic [31:0] keycode,
    output logic [9:0]  BallX, 
    output logic [9:0]  BallY, 
    output logic [9:0]  BallS 
);
    

	 
    parameter [9:0] Ball_X_Center=320;  // Center X position of Arena    (CHANGE)
    parameter [9:0] Ball_Y_Center=308;  // Center Y position of Arena
    
    parameter [9:0] Ball_X_Min=242;         // Arena Leftmost point
    parameter [9:0] Ball_X_Max=398;         // Arena Rightmost point 
    parameter [9:0] Ball_Y_Min=230;         // Arena Topmost point 
    parameter [9:0] Ball_Y_Max=386;         // Arena Bottommost point 
    
    parameter [9:0] Ball_X_Step=2;      // Step size on the X axis (Changed to 2)
    parameter [9:0] Ball_Y_Step=2;      // Step size on the Y axis

    logic [9:0] Ball_X_Motion;
    logic [9:0] Ball_X_Motion_next;
    logic [9:0] Ball_Y_Motion;
    logic [9:0] Ball_Y_Motion_next;

    logic [9:0] Ball_X_next;
    logic [9:0] Ball_Y_next;

    logic w_pressed, a_pressed, s_pressed, d_pressed; //Added for the additional key press information 
    //(Changed Default Motion logic)
    always_comb begin
    w_pressed =(keycode[7:0] == 8'h1A) || (keycode[15:8] == 8'h1A) ||(keycode[23:16] == 8'h1A) ||(keycode[31:24] == 8'h1A);
    a_pressed = (keycode[7:0]   == 8'h04) ||(keycode[15:8]  == 8'h04) ||(keycode[23:16] == 8'h04) || (keycode[31:24] == 8'h04);
    s_pressed = (keycode[7:0]   == 8'h16) || (keycode[15:8]  == 8'h16) || (keycode[23:16] == 8'h16) || (keycode[31:24] == 8'h16);
    d_pressed = (keycode[7:0]   == 8'h07) || (keycode[15:8]  == 8'h07) || (keycode[23:16] == 8'h07) ||(keycode[31:24] == 8'h07);

Ball_X_Motion_next = 0;
Ball_Y_Motion_next = 0;

// Horizontal movement.
if (a_pressed && !d_pressed)
    Ball_X_Motion_next = -Ball_X_Step;
else if (d_pressed && !a_pressed)
    Ball_X_Motion_next = Ball_X_Step;

// Vertical movement.
if (w_pressed && !s_pressed)
    Ball_Y_Motion_next = -Ball_Y_Step;
else if (s_pressed && !w_pressed)
    Ball_Y_Motion_next = Ball_Y_Step; 
        
        
        // Use clamping which is just calculating the requested position, and correct it if its past the arena border.     
        // Calculate the requested next position.
        Ball_X_next = BallX + Ball_X_Motion_next;
        Ball_Y_next = BallY + Ball_Y_Motion_next;

        // Keep the entire player inside the arena.
        if (Ball_X_next < Ball_X_Min + BallS)
         Ball_X_next = Ball_X_Min + BallS;
        else if (Ball_X_next > Ball_X_Max - BallS)
        Ball_X_next = Ball_X_Max - BallS;

        if (Ball_Y_next < Ball_Y_Min + BallS)
        Ball_Y_next = Ball_Y_Min + BallS;
        else if (Ball_Y_next > Ball_Y_Max - BallS)
        Ball_Y_next = Ball_Y_Max - BallS;     
       end





    assign BallS = 6;  // default ball size to 6 
    
   
    always_ff @(posedge frame_clk or posedge Reset)    begin: Move_Ball
        if (Reset)  // set it to start not moving until the first input
        begin 
            Ball_Y_Motion <= 10'd0; 
			Ball_X_Motion <= 10'd0; 
            
			BallY <= Ball_Y_Center;
			BallX <= Ball_X_Center;
        end
        else 
        begin 

			Ball_Y_Motion <= Ball_Y_Motion_next; 
			Ball_X_Motion <= Ball_X_Motion_next; 

            BallY <= Ball_Y_next;  // Update ball position
            BallX <= Ball_X_next;
			
		end  
    end


    
      
endmodule
