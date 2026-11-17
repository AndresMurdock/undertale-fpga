//-------------------------------------------------------------------------
//    Color_Mapper.sv                                                    --
//    Stephen Kempf                                                      --
//    3-1-06                                                             --
//                                                                       --
//    Modified by David Kesler  07-16-2008                               --
//    Translated by Joe Meng    07-07-2013                               --
//    Modified by Zuofu Cheng   08-19-2023                               --
//                                                                       --
//    Fall 2023 Distribution                                             --
//                                                                       --
//    For use with ECE 385 USB + HDMI                                    --
//    University of Illinois ECE Department                              --
//-------------------------------------------------------------------------


module  color_mapper ( input  logic [9:0] BallX, BallY, DrawX, DrawY, Ball_size, BoneX,
                       input logic attack_started, wave_filled,
                       output logic [3:0]  Red, Green, Blue );
    
    logic ball_on;
	logic arena_on; 
	logic bone_on; 
 /* Old Ball: Generated square box by checking if the current pixel is within a square of length
    2*BallS, centered at (BallX, BallY).  Note that this requires unsigned comparisons.
	 
    if ((DrawX >= BallX - Ball_size) &&
       (DrawX <= BallX + Ball_size) &&
       (DrawY >= BallY - Ball_size) &&
       (DrawY <= BallY + Ball_size))
       )

     New Ball: Generates (pixelated) circle by using the standard circle formula.  Note that while 
     this single line is quite powerful descriptively, it causes the synthesis tool to use up three
     of the 120 available multipliers on the chip!  Since the multiplicants are required to be signed,
	  we have to first cast them from logic to int (signed by default) before they are multiplied). */
	  
    int DistX, DistY, Size;
    assign DistX = DrawX - BallX;
    assign DistY = DrawY - BallY;
    assign Size = Ball_size;
  
    always_comb
    begin:Ball_on_proc
        if ( (DistX*DistX + DistY*DistY) <= (Size * Size) )
            ball_on = 1'b1;
        else 
            ball_on = 1'b0;
     end 
  
/*  
Creates the square arena by checking if drawX and drawY are currently inside the four walls of the arena we define.  
  
Arena Square Size is roughly 165 x 165 pixels  
Outer Square Dimensions:   
  X:[238:402]
  Y:[226:390]
Inner Square Dimensions:   
  X: [242:398]
  Y: [230:386]

If the current DrawX and DrawY are inside the range of the inner and outer square then draw a white pixel 
*/     
    always_comb
    begin:arena_on_proc
    if ((DrawX >= 238 && DrawX <= 402) && (DrawY >= 226 && DrawY <= 390) && //Inside the outer square? If yes, is it outside the inner square? If so -> part of the border. 
        (DrawX < 242 || DrawX > 398 ||  DrawY < 230 || DrawY > 386))
    arena_on = 1'b1;
else
    arena_on = 1'b0;
     end 

/*
Creates the bone pair for attack #1 by checking if drawX and drawY are currently inside one of the bone pair regions
  
Bone pair size is 8 pixels wide by 54 pixels tall each
 
Upper Bone Dimensions
  X:[BoneX, BoneX+7]
  Y:[230:283]
  
Black Gap Dimensions:  
 X: [280:287]
 Y: [284:331] 
  
Lower Bone Dimensions
  X: [BoneX, BoneX+7]
  Y: [332:386]

If the current DrawX and DrawY are inside the range of the inner and outer bone (rectangle) then draw a white pixel. Also check inside the arena inner edge.  
*/    
   int pair_x, gap_y;

always_comb begin : bone_on_proc
    bone_on = 1'b0; //Defaults
    pair_x = 0;
    gap_y = 308;

    for (int i = 0; i < 8; i = i + 1) begin
        // Each pair follows the leading pair by 24 pixels.
        pair_x = int'(BoneX) - i * 24;
        
// Only recycle pairs after the initial entrance is complete.
if (wave_filled && pair_x < 234)
    pair_x = pair_x + 192;
    
        // Fixed gap heights create the wave.
        case (i)
            0: gap_y = 308;
            1: gap_y = 296;
            2: gap_y = 290;
            3: gap_y = 272;
            4: gap_y = 278;
            5: gap_y = 296;
            6: gap_y = 315;
            7: gap_y = 320;
            default: gap_y = 308;
        endcase

        // Clip to the arena and check this pair's rectangles.
        if (attack_started &&
    (DrawX >= 242 && DrawX <= 398) &&
    (DrawY >= 230 && DrawY <= 386) &&
    (int'(DrawX) >= pair_x && int'(DrawX) <= pair_x + 7) &&
    ((int'(DrawY) <= gap_y - 23) ||
     (int'(DrawY) >= gap_y + 22)))
            bone_on = 1'b1;
    end
end     
    
    
  
 // Current Drawing priority (from left to right): Arena, player, bone-wave attack1, black background   
    always_comb
    begin:RGB_Display                
         if ((arena_on == 1'b1)) begin 
            Red = 4'hf;
            Green = 4'hf;
            Blue = 4'hf;
        end 
 
       else if ((ball_on == 1'b1)) begin 
            Red = 4'hf;
            Green = 4'h7;
            Blue = 4'h0;
        end 
        
        else if ((bone_on == 1'b1)) begin 
            Red = 4'hf;
            Green = 4'hf;
            Blue = 4'hf;
        end
                           
        else begin 
            Red = 4'h0; 
            Green = 4'h0;
            Blue = 4'h0;
        end      
    end 
    
endmodule
