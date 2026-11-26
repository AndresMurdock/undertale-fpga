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

/*
The ball module is essentially in charge of controlling the movement logic of the player. 

Inputs: 
- frame_clk (vsync) which updates the frame on every rising edge. .
- keycode is the HID keycodes of the keys pressed. Each HID keycode is 1 byte each for a max of 4 keys pressed at a time. 

Outputs: 
- The current center coordinates of the ball and its radius (BallS


This module handles defining the player arena boundaries, WASD movement, and keeping ball inside the arena. 

*/

module  ball 
( 
    input  logic        Reset,          
    input  logic        frame_clk,  // Every rising edge is when position is updated. 
    input logic [31:0]  keycode,
    input logic         slam_fling,
    input logic [1:0]   slam_direction,
    output logic        slam_at_wall,
    output logic [9:0]  BallX, 
    output logic [9:0]  BallY, 
    output logic [9:0]  BallS 
);
    

	 
    parameter [9:0] Ball_X_Center=320;      // Center X position of Undertale Arena    
    parameter [9:0] Ball_Y_Center=308;      // Center Y position of Undertale Arena
    
    parameter [9:0] Ball_X_Min=242;         // Arena Leftmost point
    parameter [9:0] Ball_X_Max=398;         // Arena Rightmost point 

    parameter [9:0] Ball_Y_Min=230;         // Arena Topmost point 
    parameter [9:0] Ball_Y_Max=386;         // Arena Bottommost point 
    
    parameter [9:0] Ball_X_Step=2;          // Step size of 2 on the X axis 
    parameter [9:0] Ball_Y_Step=2;          // Step size of 2 the Y axis

    //This is the requested step and in which direction.              
    logic [9:0] Ball_X_Motion_next;         
    logic [9:0] Ball_Y_Motion_next;
    
    //These are the NEXT calculated coordinates of the center of the ball on the next rising edge. 
    logic [9:0] Ball_X_next;
    logic [9:0] Ball_Y_next;

    logic w_pressed, a_pressed, s_pressed, d_pressed;  
    always_comb begin
    w_pressed =(keycode[7:0] == 8'h1A) || (keycode[15:8] == 8'h1A) ||(keycode[23:16] == 8'h1A) ||(keycode[31:24] == 8'h1A);
    a_pressed = (keycode[7:0] == 8'h04) ||(keycode[15:8] == 8'h04) ||(keycode[23:16] == 8'h04) || (keycode[31:24] == 8'h04);
    s_pressed = (keycode[7:0] == 8'h16) || (keycode[15:8] == 8'h16) || (keycode[23:16] == 8'h16) || (keycode[31:24]==8'h16);
    d_pressed = (keycode[7:0] == 8'h07) || (keycode[15:8]== 8'h07) || (keycode[23:16] == 8'h07) ||(keycode[31:24] == 8'h07);

Ball_X_Motion_next = 0;
Ball_Y_Motion_next = 0;

// Left and Right movement
if (a_pressed && !d_pressed)
    Ball_X_Motion_next = -Ball_X_Step;
else if (d_pressed && !a_pressed)
    Ball_X_Motion_next = Ball_X_Step;

// Up and down movement
if (w_pressed && !s_pressed)
    Ball_Y_Motion_next = -Ball_Y_Step;
else if (s_pressed && !w_pressed)
    Ball_Y_Motion_next = Ball_Y_Step; 
           
    // Override WASD while the wall attack moves the player.
    if (slam_fling) begin
        Ball_X_Motion_next = 10'd0;
        Ball_Y_Motion_next = 10'd0;

        case (slam_direction)
            2'd0: Ball_Y_Motion_next = 10'd12;
            2'd1: Ball_Y_Motion_next = -10'd12;
            2'd2: Ball_X_Motion_next = -10'd12;
            2'd3: Ball_X_Motion_next = 10'd12;
        endcase
    end

        // Calculate the ball coordinates for the next frame using the current coordinates + step size. 
        Ball_X_next = BallX + Ball_X_Motion_next;
        Ball_Y_next = BallY + Ball_Y_Motion_next;

        // make sure player can't leave arena and take radius size into account
        if (Ball_X_next < Ball_X_Min + BallS)
         Ball_X_next = Ball_X_Min + BallS;
        else if (Ball_X_next > Ball_X_Max - BallS)
        Ball_X_next = Ball_X_Max - BallS;

        if (Ball_Y_next < Ball_Y_Min + BallS)
        Ball_Y_next = Ball_Y_Min + BallS;
        else if (Ball_Y_next > Ball_Y_Max - BallS)
        Ball_Y_next = Ball_Y_Max - BallS;     
       end





    always_comb begin
        case (slam_direction)
            2'd0: slam_at_wall = (BallY == Ball_Y_Max - BallS);
            2'd1: slam_at_wall = (BallY == Ball_Y_Min + BallS);
            2'd2: slam_at_wall = (BallX == Ball_X_Min + BallS);
            2'd3: slam_at_wall = (BallX == Ball_X_Max - BallS);
            default: slam_at_wall = 1'b0;
        endcase
    end

    assign BallS = 6;  // default ball size to 6 
    
   
    always_ff @(posedge frame_clk or posedge Reset)    begin: Move_Ball
        if (Reset)  
        begin          
			BallY <= Ball_Y_Center;
			BallX <= Ball_X_Center;
        end
        else 
        begin 
            BallY <= Ball_Y_next;  // Update ball position on the rising edge 
            BallX <= Ball_X_next;
			
		end  
    end


    
      
endmodule
