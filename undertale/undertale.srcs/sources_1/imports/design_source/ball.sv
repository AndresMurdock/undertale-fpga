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
//    Modified by Andres Murdock    12-4-2026                            --                
//-------------------------------------------------------------------------

                                                


/*
The ball module is essentially in charge of controlling the movement logic of the player. 

Inputs: 
- frame_clk (vsync) which updates the frame on every rising edge. .
- keycode is the HID keycodes of the keys pressed. Each HID keycode is 1 byte each for a max of 4 keys pressed at a time. 

Outputs: 
- The current center coordinates of the ball and its radius (BallS


This module handles defining the player arena boundaries, WASD/specific attack movement, and keeping ball inside the arena. 
*/

module  ball 
( 
    input  logic        Reset,          
    input  logic        frame_clk,  // Every rising edge is when position is updated. 
    input logic[31:0]  keycode,
    input logic[5:0]   arena_expand_offset,
    input logic[5:0]   arena_top_offset,
    input logic         slam_fling,
    input logic[1:0]   slam_direction,
    input logic         attack3_resizing,
    input logic         attack3_active, 
    output logic        slam_at_wall,
    output logic[9:0]  BallX, 
    output logic[9:0]  BallY, 
    output logic[9:0]  BallS 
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

    //Attack 3 signals
    logic signed [9:0] jump_height, jump_speed;
    logic signed [9:0] next_height, effective_speed;

    assign BallS = 6;  // default ball size to 6  

/*
This block handles determining which direction the player should move in the next frame. 
It decodes the current key being pressed and chooses the corresponding step value to reflect 
that change on the screen. If boss performs a wall slam attack, the wall slam takes priority, 
and overrides the player's requested step while still making sure the ball is locked inside the arena. 


Key Signals: 
- BallX & BallY: Current Player (x,y) position (Center pixel only, radius not included)
- Ball_X_Motion_next & Ball_Y_Motion_next: How far to move in the x and y direction in the next frame. 
- Ball_X_next & Ball_Y_next: Position of the player in the next frame. 


*/

    logic w_pressed, a_pressed, s_pressed, d_pressed;  
    always_comb begin
    w_pressed =(keycode[7:0] == 8'h1A) || (keycode[15:8] == 8'h1A) ||(keycode[23:16] == 8'h1A) ||(keycode[31:24] == 8'h1A);
    a_pressed = (keycode[7:0] == 8'h04) ||(keycode[15:8] == 8'h04) ||(keycode[23:16] == 8'h04) || (keycode[31:24] == 8'h04);
    s_pressed = (keycode[7:0] == 8'h16) || (keycode[15:8] == 8'h16) || (keycode[23:16] == 8'h16) || (keycode[31:24]==8'h16);
    d_pressed = (keycode[7:0] == 8'h07) || (keycode[15:8]== 8'h07) || (keycode[23:16] == 8'h07) ||(keycode[31:24] == 8'h07);
    Ball_X_Motion_next = 0;
    Ball_Y_Motion_next = 0;

// Left and Right movement
if (a_pressed && !d_pressed) begin
Ball_X_Motion_next = -Ball_X_Step;
end
else if (d_pressed && !a_pressed) begin 
Ball_X_Motion_next = Ball_X_Step;
end
// Up and down movement
if(w_pressed && !s_pressed) begin 
Ball_Y_Motion_next = -Ball_Y_Step;
end
else if (s_pressed && !w_pressed) begin 
    Ball_Y_Motion_next = Ball_Y_Step; 
end

     
    // When boss performs a wall slam, ignore any user input. Based on the wall slam direction, player is moved 12 pixels in that direction. 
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
        if (Ball_X_next < Ball_X_Min - arena_expand_offset + BallS) begin
         Ball_X_next = Ball_X_Min - arena_expand_offset + BallS;
        end
        else if (Ball_X_next > Ball_X_Max + arena_expand_offset - BallS) begin
        Ball_X_next = Ball_X_Max + arena_expand_offset - BallS;
        end
        if (Ball_Y_next < Ball_Y_Min + arena_top_offset + BallS) begin
        Ball_Y_next = Ball_Y_Min + arena_top_offset + BallS;
        end
        else if (Ball_Y_next > Ball_Y_Max - BallS) begin
        Ball_Y_next = Ball_Y_Max - BallS;     
       end
    end

    // Specifically for the boss wall slam attack, this combinational block tracks when the player has actually made contact with the wall they're being slammed into.
    // The case statement only checks the wall that corresponds to the wall slam direction. 
    always_comb begin
        case (slam_direction)
        2'd0: slam_at_wall = (BallY == Ball_Y_Max - BallS);
        2'd1:slam_at_wall = (BallY == Ball_Y_Min + BallS);
        2'd2: slam_at_wall = (BallX == Ball_X_Min + BallS);
        2'd3: slam_at_wall = (BallX == Ball_X_Max - BallS);
        default: slam_at_wall = 1'b0;
        endcase
    end

      
    



    /*
    (AI Assisted, but not generated): I originally implemented the jump logic using a 1 to 1 pixel ratio, however the gravity on the jumps was too harsh. 
    AI suggested I use quarter pixels instead and I made that change.  

    During Attack3, the player is locked in the center X position of the screen and can only press W to jump through moving obstacles.     
    Since the jumping takes more precision input jumps, used quarter pixels instead of single pixels so that scale is value 4 = 1 pixel. 

    Key signals: 
    - jump_height: The stored height of the player above the floor. 
    - jump_speed: The stored step size for the current frame, a value of 4 = 1 pixel step, 8 = 2 steps, etc. 
    - effective_spede: Most of the time this is the same step as jump_speed, but specifically when the player stops pressing w while the ball is rising it reduces what would have been the stored jump_height on the next frame by 3/4 
   
    Quarter pixels had to be used since during testing, the player kept jumping too high even for a simple tap of a key press. 

    */


//  Calculate the height step size and height position for the next frame. The sequential block Move_ball takes these values to update the player's position and speed for the next frame.    
    always_comb begin
    if(!w_pressed && (jump_speed > 10'sd0)) begin 
    effective_speed = jump_speed - 10'sd3;
    end
    else begin 
    effective_speed = jump_speed;
    next_height = jump_height + effective_speed;
    end
    end    
    





//The combinational block calculates a potential next height, but the decision of what to do with it is determined in the sequential block. 
    always_ff @(posedge frame_clk or posedge Reset) begin: Move_Ball
        if (Reset)  
        begin          
		BallY <= Ball_Y_Center;
		BallX <= Ball_X_Center;
        jump_speed <= 8'sd0; 
        jump_height <= 8'sd0; 
        end
        
        //During the resize of the arena, set the player to be in the center and clear jump speed and height. 
        else if (attack3_resizing)
        begin
        BallX <= Ball_X_Center;
        BallY <= Ball_Y_Max - BallS;
        jump_speed <= 8'sd0; 
        jump_height <= 8'sd0;
        end

        //Once the attack begins, lock the player in that spot, begin jump logic. 
        else if (attack3_active) begin
        BallX <= Ball_X_Center;      

            // If the ball is on the floor, the initial press sets a height of 5.5 pixels and a step size 5.25 pixels (which is just 5).
            if(jump_height == 8'sd0) begin 
                if(w_pressed) begin
                jump_height <= 10'sd22;     
                jump_speed <= 10'sd21;
                BallY <= Ball_Y_Max - BallS - 10'd5;
                end
            
            else //Otherwise stay at floor
            BallY <= Ball_Y_Max - BallS;
            end


            // In the case the ball is in the air and about to land, set player position to arena floor. 
            else if(next_height <= 9'sd0) begin
            jump_height <= 8'sd0;
            jump_speed <= 8'sd0;
            BallY <= Ball_Y_Max - BallS;
            end
            
            //Otherwise if airborne and user is still holding w, increase the height increasingly small increments until max point is reached. 
            else begin
            jump_height <= next_height;
            if(w_pressed && (jump_speed > 10'sd0))
            jump_speed <= effective_speed - 10'sd1;
            else
            jump_speed <= effective_speed - 10'sd2;
            BallY <= Ball_Y_Max - BallS - next_height[9:2];
            end
        end  

            else 
            begin 
            BallY <= Ball_Y_next;  // Update ball position on the rising edge 
            BallX <= Ball_X_next;	
		    end  
        
        
        
        end


endmodule
