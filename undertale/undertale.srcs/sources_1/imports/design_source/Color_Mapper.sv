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
                       input  logic attack_started, wave_filled, frame_clk, Reset, 
                       output logic [3:0]  Red, Green, Blue );
    //Display ball, arena, bone, health object flags. 
    logic ball_on, arena_on, bone_on, health_on, health_fill, attack1_active; 
    
    //Collision Detection signal + flashing register signals + HP signals
	logic player_hit, flash_phase; 
	logic [4:0] flash_timer;
	logic [3:0] flash_count; 

	logic [6:0] player_hp; 
	logic player_hit_coolDown, game_over; 
    
    logic [9:0] attack1_frames; 
    

    assign attack1_active = (attack_started && attack1_frames<300); 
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

//Handle displaying the HP bar on the HUD underneath the arena. 
    always_comb
    begin: health_on_proc
    health_on = 1'b0; 
    if ((DrawX >= 274 && DrawX <= 365) && (DrawY >= 402 && DrawY <= 411))   
    health_on = 1'b1; 
    health_fill = health_on && ((DrawX - 10'd274) < player_hp);   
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
   int boneRight, boneLeft, distX, distY, closestX, closestY; //Signed variables for collision detection math. 
    
always_comb begin : bone_on_proc
    bone_on = 1'b0; //Defaults
    player_hit = 1'b0; 
    pair_x = 0;
    gap_y = 308;
    boneRight =0; 
    boneLeft = 0; 
    distX = 0; 
    distY = 0; 
    closestX =0; 
    closestY = 0;   
  
    for (int i = 0; i < 8; i = i + 1) begin
        // Each pair follows the leading pair by 24 pixels.
        pair_x = int'(BoneX) - i * 24;
        
// Only recycle pairs after the initial entrance is complete.
if (wave_filled && pair_x < 234)
    pair_x = pair_x + 192;
    
        // Fixed gap heights create the wave.
        case (i)
    0: gap_y = 309;
    1: gap_y = 296;
    2: gap_y = 283;
    3: gap_y = 270;
    4: gap_y = 283;
    5: gap_y = 296;
    6: gap_y = 309;
    7: gap_y = 322;
    default: gap_y = 296;
endcase     

        // Clip to the arena and check this pair's rectangles.
        if (attack1_active && (DrawX >= 242 && DrawX <= 398) && (DrawY >= 230 && DrawY <= 386) && (int'(DrawX) >= pair_x && int'(DrawX) <= pair_x + 7) && ((int'(DrawY) <= gap_y - 23) || (int'(DrawY) >= gap_y + 22)))
        begin     
            bone_on = 1'b1;
        end 
        // Collision Detection Math, using circular hit box and clamping with temporary closest position updates.     
        if (attack1_active && (pair_x <= 398) && (pair_x + 7 >= 242)) begin

    // Clip the bone's horizontal edges to the arena.
    boneLeft = pair_x;
    if (boneLeft < 242)
        boneLeft = 242;

    boneRight = pair_x + 7;
    if (boneRight > 398)
        boneRight = 398;

    // Closest X is shared by the upper and lower bones.
    closestX = int'(BallX);
    if (closestX < boneLeft)
        closestX = boneLeft;
    else if (closestX > boneRight)
        closestX = boneRight;

    distX = int'(BallX) - closestX;

    // Upper bone: Y = 230 through gap_y - 23.
    closestY = int'(BallY);
    if (closestY < 230)
        closestY = 230;
    else if (closestY > gap_y - 23)
        closestY = gap_y - 23;

    distY = int'(BallY) - closestY;

    if ((distX * distX + distY * distY) <= (Size * Size))
        player_hit = 1'b1;

    // Lower bone: Y = gap_y + 22 through 386.
    closestY = int'(BallY);
    if (closestY < gap_y + 22)
        closestY = gap_y + 22;
    else if (closestY > 386)
        closestY = 386;

    distY = int'(BallY) - closestY;

    if ((distX * distX + distY * distY) <= (Size * Size))
        player_hit = 1'b1;
end
    end //Loop end 
end   
  
//Flashing Collision Detection register logic
// Flash during contact and for 12 frames after contact ends.
always_ff @(posedge frame_clk or posedge Reset) begin
    if (Reset) begin
        flash_timer <= 4'd0;
        flash_count <= 4'd0;
        flash_phase <= 1'b0;
    end
    else begin
        // Contact reloads the timer and lowers hp; otherwise count down.
        if (player_hit)
            flash_timer <= 5'd30;
        else if (flash_timer != 4'd0)
            flash_timer <= flash_timer - 4'd1;

        // Switch color every 7 frames while feedback is active.
        if (player_hit || (flash_timer != 4'd0)) begin
            if (flash_count == 4'd11) begin
                flash_count <= 4'd0;
                flash_phase <= ~flash_phase;
            end
            else begin
                flash_count <= flash_count + 4'd1;
            end
        end
        else begin
            flash_count <= 4'd0;
            flash_phase <= 1'b0;
        end
    end
end  

//Handle updating player health 
always_ff @(posedge frame_clk or posedge Reset) begin
if (Reset) begin
    player_hp  <= 7'd92;
    player_hit_coolDown <= 0; 
    game_over <= 1'b0; 
end
else if (player_hit && player_hp>0 && player_hit_coolDown==0) begin
    player_hp <= player_hp -1; 
    player_hit_coolDown <= 1'b1;
end
else if(player_hit && player_hp>0 && player_hit_coolDown ==1) begin
    player_hit_coolDown <= 1'b0; 
end
else if(player_hp ==0)begin 
game_over <= 1'b1; 
end
else begin
    player_hit_coolDown <= 1'b0; 
end

end

//Counter to time how long the first attack pattern should last. 
always_ff @(posedge frame_clk or posedge Reset) begin
if (Reset) begin
    attack1_frames <= 10'b0; 
end

else if(attack1_active)begin
attack1_frames <= attack1_frames + 1; 
end
end

  
 // Current Drawing priority (from left to right): Arena, player, bone-wave attack1, health bar, black background   
    always_comb
    begin:RGB_Display                
         
         
     if(game_over ==1 )begin    
         Red = 4'h0;
         Green = 4'h0;
         Blue = 4'h0;
     end
         
         
         
    else if ((arena_on == 1'b1)) begin 
            Red = 4'hf;
            Green = 4'hf;
            Blue = 4'hf;
        end 
 
    else if (ball_on == 1'b1) begin
    if ((player_hit || (flash_timer != 4'd0)) && flash_phase) begin
        Red   = 4'he;
        Green = 4'h0;
        Blue  = 4'h0;
    end
    
    else begin
        Red   = 4'h0;
        Green = 4'h2;
        Blue  = 4'hb;
        end
    end 
        
        else if ((bone_on == 1'b1)) begin 
            Red = 4'hf;
            Green = 4'hf;
            Blue = 4'hf;
        end

        else if(health_on) begin
        Red   = 4'hf;
        if(health_fill)begin 
        Green = 4'hf; 
            end
        else begin
        Green = 4'h0; 
             end
        Blue  = 4'h0;
        end 

        else begin 
            Red = 4'h0; 
            Green = 4'h0;
            Blue = 4'h0;
        end      
    end 
    
endmodule
